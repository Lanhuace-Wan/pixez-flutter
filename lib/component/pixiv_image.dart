/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful, but WITHOUT ANY
 * WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 * FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License along with
 * this program. If not, see <http://www.gnu.org/licenses/>.
 *
 */

import 'dart:async';
import 'dart:math';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:dio_compatibility_layer/dio_compatibility_layer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';

import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/illust_cacher.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/main.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/network/pixez_network_settings.dart';
import 'package:rhttp/rhttp.dart' as r;

const ImageHost = "i.pximg.net";
const ImageCatHost = "i.pixiv.re";
const ImageSHost = "s.pximg.net";

int? computePhysicalDecodeDimension(
  double? logicalSize,
  double devicePixelRatio,
) {
  if (logicalSize == null ||
      !logicalSize.isFinite ||
      logicalSize <= 0 ||
      !devicePixelRatio.isFinite ||
      devicePixelRatio <= 0) {
    return null;
  }
  final scaled = logicalSize * devicePixelRatio;
  if (!scaled.isFinite || scaled <= 0) {
    return null;
  }
  return scaled.ceil();
}

int? sanitizeDecodeDimension(int? dimension) {
  if (dimension == null || dimension <= 0) {
    return null;
  }
  return dimension;
}

// 注意，stable的http_interceptor这里是无效的，因为实现send是todo
// 实现CacheManager和混入ImageCacheManager缺一不可
// 如果你恰好看到这个实现方法实例，且对你有些帮助或者启发：
// 听一首Mili-Salt, Pepper, Birds, And the Thought Police吧 🎵

CacheManager? pixivCacheManager = PixivCacheManager.instance;

class PixEzCacheHeaderData {
  final String key;
  final IllustQuality quality;

  PixEzCacheHeaderData({required this.key, required this.quality});
}

class PixivImage extends StatefulWidget {
  final String url;
  final Widget? placeWidget;
  final bool fade;
  final BoxFit? fit;
  final bool? enableMemoryCache;
  final double? height;
  final double? width;
  final String? host;
  final PixEzCacheHeaderData? cacheHeaderData;
  final int? memCacheWidth;
  final int? memCacheHeight;
  final bool disableResize;
  final String? semanticLabel;
  final bool excludeFromSemantics;

  PixivImage(
    this.url, {
    super.key,
    this.placeWidget,
    this.fade = true,
    this.fit,
    this.enableMemoryCache,
    this.height,
    this.host,
    this.width,
    this.cacheHeaderData,
    this.memCacheWidth,
    this.memCacheHeight,
    this.disableResize = false,
    this.semanticLabel,
    this.excludeFromSemantics = false,
  });

  @override
  _PixivImageState createState() => _PixivImageState();

  static Dio? _cacheDio;
  static final _networkRevision = ValueNotifier<int>(0);

  static Future<void> generatePixivCache() async {
    final client = await r.RhttpCompatibleClient.createSync(
      settings: PixezNetworkSettings.forImages(
        userSetting.pictureSource,
        userSetting.networkMode,
        proxyUrl: userSetting.proxyUrl,
      ),
    );
    final existing = _cacheDio;
    if (existing != null) {
      existing.httpClientAdapter = ConversionLayerAdapter(client);
      _networkRevision.value++;
      return;
    }
    final dio = Dio();
    dio.interceptors.add(
      PixivImageSourceInterceptor(
        networkMode: () => userSetting.networkMode,
        pictureSource: () => userSetting.pictureSource,
      ),
    );
    dio.httpClientAdapter = ConversionLayerAdapter(client);
    _cacheDio = dio;
    PixivCacheManager.initialize(dio);
    _networkRevision.value++;
  }
}

class PixivImageInterceptor extends Interceptor {
  static String cacheKey = 'cache_key';
  static String cacheQualityKey = 'cache_quality';
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    super.onRequest(options, handler);
    if (options.headers.containsKey(cacheKey)) {
      final key = options.headers[cacheKey] as String?;
      final quality = options.headers[cacheQualityKey] as String?;
      options.headers.remove(cacheKey);
      if (key != null && quality != null) {
        options.extra[cacheKey] = key;
        options.extra[cacheQualityKey] = quality;
      }
    }
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    super.onResponse(response, handler);
    final extra = response.extra;
    if (extra.containsKey(cacheKey)) {
      final key = extra[cacheKey] as String?;
      final quality = int.tryParse(extra[cacheQualityKey] as String? ?? '');
      if (key != null && quality != null) {
        IllustCacher.saveCacheIllustQuality(
          key,
          IllustQualityExtension.fromValue(quality),
          response.realUri.toString(),
        );
      }
    }
    handler.next(response);
  }
}

class _PixivImageState extends State<PixivImage> {
  int _attempt = 0;
  bool _failed = false;
  bool _retrying = false;
  int _loadRevision = 0;

  void _networkChanged() {
    if (_failed) _retry();
  }

  Future<void> _retry() async {
    if (_retrying || !mounted) return;
    _retrying = true;
    final failedUrl = url;
    try {
      await CachedNetworkImage.evictFromCache(
        failedUrl,
        cacheManager: pixivCacheManager,
      );
    } catch (_) {
      // Recreate the image stream even if removing a stale cache entry fails.
    } finally {
      _retrying = false;
      if (mounted && url == failedUrl) {
        setState(() {
          _failed = false;
          _loadRevision = PixivImage._networkRevision.value;
          _attempt++;
        });
      }
    }
  }

  @override
  void dispose() {
    if (!(enableMemoryCache ?? true)) {
      _evictTrackedImage();
    } else {
      _clearTrackedEvictKey();
    }
    PixivImage._networkRevision.removeListener(_networkChanged);
    super.dispose();
  }

  late String url;
  bool already = false;
  bool? enableMemoryCache;
  double? width;
  double? height;
  BoxFit? fit;
  bool fade = true;
  Widget? placeWidget;

  ImageProvider? _trackedEvictProvider;
  String? _trackedEvictUrl;
  int? _trackedEvictWidth;
  int? _trackedEvictHeight;

  void _evictTrackedImage() {
    final provider = _trackedEvictProvider;
    _clearTrackedEvictKey();
    if (provider != null) {
      unawaited(provider.evict(cache: PaintingBinding.instance.imageCache));
    }
  }

  void _clearTrackedEvictKey() {
    _trackedEvictProvider = null;
    _trackedEvictUrl = null;
    _trackedEvictWidth = null;
    _trackedEvictHeight = null;
  }

  void _trackEvictKey(
    String targetUrl,
    int? targetWidth,
    int? targetHeight,
  ) {
    if (_trackedEvictUrl == targetUrl &&
        _trackedEvictWidth == targetWidth &&
        _trackedEvictHeight == targetHeight &&
        _trackedEvictProvider != null) {
      return;
    }
    _evictTrackedImage();
    final baseProvider = CachedNetworkImageProvider(
      targetUrl,
      cacheManager: pixivCacheManager,
    );
    _trackedEvictProvider = ResizeImage.resizeIfNeeded(
      targetWidth,
      targetHeight,
      baseProvider,
    );
    _trackedEvictUrl = targetUrl;
    _trackedEvictWidth = targetWidth;
    _trackedEvictHeight = targetHeight;
  }

  @override
  void initState() {
    url = widget.url;
    enableMemoryCache = widget.enableMemoryCache ?? true;
    width = widget.width;
    height = widget.height;
    fit = widget.fit;
    fade = widget.fade;
    placeWidget = widget.placeWidget;
    super.initState();
    _loadRevision = PixivImage._networkRevision.value;
    PixivImage._networkRevision.addListener(_networkChanged);
  }

  @override
  void didUpdateWidget(covariant PixivImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    final urlChanged = oldWidget.url != widget.url;
    if (urlChanged && !(enableMemoryCache ?? true)) {
      _evictTrackedImage();
    }
    enableMemoryCache = widget.enableMemoryCache ?? true;
    width = widget.width;
    height = widget.height;
    fit = widget.fit;
    fade = widget.fade;
    placeWidget = widget.placeWidget;
    if (urlChanged) {
      setState(() {
        url = widget.url;
        _failed = false;
        _loadRevision = PixivImage._networkRevision.value;
      });
    }
  }

  Widget _buildCachedNetworkImage({
    required BuildContext context,
    required int? memCacheWidth,
    required int? memCacheHeight,
  }) {
    if (!(enableMemoryCache ?? true)) {
      _trackEvictKey(url, memCacheWidth, memCacheHeight);
    } else {
      _clearTrackedEvictKey();
    }
    final size = min(min(width ?? 60, height ?? 60), 60.0);
    Widget image = CachedNetworkImage(
      key: ValueKey('$url:$_attempt'),
      errorListener: (error) {
        _failed = true;
        if (_loadRevision != PixivImage._networkRevision.value) {
          Future.microtask(_retry);
        }
      },
      placeholder: (context, url) =>
          widget.placeWidget ??
          Container(
            height: height,
            child: Center(
              child: SizedBox(
                width: size,
                height: size,
                child: const Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: const CircularProgressIndicator(),
                ),
              ),
            ),
          ),
      errorWidget: (context, url, error) => Container(
        height: height,
        child: Center(
          child: Tooltip(
            message:
                '${I18n.of(context).load_image_failed_click_to_reload}${error is DioException && error.response?.statusCode != null ? ' (HTTP ${error.response!.statusCode})' : ''}',
            child: TextButton.icon(
              onPressed: _retry,
              icon: const Icon(Icons.refresh, size: 18),
              label: Text(I18n.of(context).retry),
            ),
          ),
        ),
      ),
      fadeOutDuration: widget.fade
          ? const Duration(milliseconds: 1000)
          : Duration.zero,
      fadeInDuration: widget.fade
          ? const Duration(milliseconds: 500)
          : Duration.zero,
      memCacheWidth: memCacheWidth,
      memCacheHeight: memCacheHeight,
      imageUrl: url,
      cacheManager: pixivCacheManager,
      height: height,
      width: width,
      fit: fit ?? BoxFit.fitWidth,
      httpHeaders: {...Hoster.header(url: url)},
    );
    if (widget.excludeFromSemantics) {
      return ExcludeSemantics(child: image);
    }
    final label = widget.semanticLabel?.trim();
    if (label != null && label.isNotEmpty) {
      return Semantics(image: true, label: label, child: image);
    }
    return image;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.disableResize) {
      return _buildCachedNetworkImage(
        context: context,
        memCacheWidth: null,
        memCacheHeight: null,
      );
    }

    final explicitMemCacheWidth = sanitizeDecodeDimension(widget.memCacheWidth);
    final explicitMemCacheHeight = sanitizeDecodeDimension(
      widget.memCacheHeight,
    );
    if (explicitMemCacheWidth != null || explicitMemCacheHeight != null) {
      return _buildCachedNetworkImage(
        context: context,
        memCacheWidth: explicitMemCacheWidth,
        memCacheHeight: explicitMemCacheHeight,
      );
    }

    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final derivedWidth = computePhysicalDecodeDimension(
      width,
      devicePixelRatio,
    );
    if (derivedWidth != null) {
      return _buildCachedNetworkImage(
        context: context,
        memCacheWidth: derivedWidth,
        memCacheHeight: null,
      );
    }

    final derivedHeight = computePhysicalDecodeDimension(
      height,
      devicePixelRatio,
    );
    if (derivedHeight != null) {
      return _buildCachedNetworkImage(
        context: context,
        memCacheWidth: null,
        memCacheHeight: derivedHeight,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final constraintWidth = computePhysicalDecodeDimension(
          constraints.maxWidth,
          devicePixelRatio,
        );
        final constraintHeight = constraintWidth == null
            ? computePhysicalDecodeDimension(
                constraints.maxHeight,
                devicePixelRatio,
              )
            : null;
        return _buildCachedNetworkImage(
          context: context,
          memCacheWidth: constraintWidth,
          memCacheHeight: constraintHeight,
        );
      },
    );
  }
}

class PixivProvider {
  static ImageProvider url(
    String url, {
    String? preUrl,
    int? maxWidth,
    int? maxHeight,
  }) {
    final provider = CachedNetworkImageProvider(
      url,
      headers: Hoster.header(url: preUrl),
      cacheManager: pixivCacheManager,
    );
    return ResizeImage.resizeIfNeeded(
      sanitizeDecodeDimension(maxWidth),
      sanitizeDecodeDimension(maxHeight),
      provider,
    );
  }
}

// class RubyProvider extends ImageProvider{
//   @override
//   ImageStreamCompleter load(Object key, Future<Codec> Function(Uint8List bytes, {bool allowUpscaling, int cacheHeight, int cacheWidth}) decode) {
//     // TODO: implement load
//     throw UnimplementedError();
//   }
//
//   @override
//   Future<Object> obtainKey(ImageConfiguration configuration) {
//     // TODO: implement obtainKey
//     throw UnimplementedError();
//   }
// }
