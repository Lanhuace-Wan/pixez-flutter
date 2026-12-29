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
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:pixez/component/pixiv_image.dart' as shared;
import 'package:pixez/i18n.dart';
import 'package:pixez/network/pixiv_cache_manager.dart';
import 'package:pixez/er/hoster.dart';

const ImageHost = "i.pximg.net";
const ImageCatHost = "i.pixiv.re";
const ImageSHost = "s.pximg.net";

// 注意，stable的http_interceptor这里是无效的，因为实现send是todo
// 实现CacheManager和混入ImageCacheManager缺一不可
// 如果你恰好看到这个实现方法实例，且对你有些帮助或者启发：
// 听一首Mili-Salt, Pepper, Birds, And the Thought Police吧 🎵
// Shares the cache manager initialized by the Material PixivImage, which is
// the one UserSetting configures on every platform.
CacheManager? pixivCacheManager = PixivCacheManager.instance;

class PixivImage extends StatefulWidget {
  final String url;
  final Widget? placeWidget;
  final bool fade;
  final BoxFit? fit;
  final bool? enableMemoryCache;
  final double? height;
  final double? width;
  final String? host;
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
    this.memCacheWidth,
    this.memCacheHeight,
    this.disableResize = false,
    this.semanticLabel,
    this.excludeFromSemantics = false,
  });

  @override
  _PixivImageState createState() => _PixivImageState();

  static Future<void> generatePixivCache() =>
      shared.PixivImage.generatePixivCache();
}

class _PixivImageState extends State<PixivImage> {
  int _attempt = 0;
  bool _retrying = false;
  late String url;
  bool already = false;
  bool? enableMemoryCache;
  double? width;
  double? height;
  BoxFit? fit;
  bool fade = true;
  Widget? placeWidget;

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
          _attempt++;
        });
      }
    }
  }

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
      });
    }
  }

  @override
  void dispose() {
    if (!(enableMemoryCache ?? true)) {
      _evictTrackedImage();
    } else {
      _clearTrackedEvictKey();
    }
    super.dispose();
  }

  Widget _buildCachedNetworkImage({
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
      placeholder: widget.placeWidget == null
          ? null
          : (context, url) =>
                widget.placeWidget ??
                Container(
                  height: height,
                  child: Center(
                    child: SizedBox(
                      width: size,
                      height: size,
                      child: const Padding(
                        padding: const EdgeInsets.all(8.0),
                        child: const ProgressRing(),
                      ),
                    ),
                  ),
                ),
      progressIndicatorBuilder: widget.placeWidget == null
          ? (context, url, progress) => Container(
              height: height,
              child: Center(
                child: SizedBox(
                  width: size,
                  height: size,
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: ProgressRing(value: progress.progress),
                  ),
                ),
              ),
            )
          : null,
      errorWidget: (context, url, error) => Container(
        height: height,
        child: Center(
          child: Tooltip(
            message:
                '${I18n.of(context).load_image_failed_click_to_reload}${error is DioException && error.response?.statusCode != null ? ' (HTTP ${error.response!.statusCode})' : ''}',
            child: HyperlinkButton(
              onPressed: _retry,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(FluentIcons.refresh, size: 16),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      I18n.of(context).retry,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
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
      httpHeaders: Hoster.header(url: url),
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
        memCacheWidth: null,
        memCacheHeight: null,
      );
    }

    final explicitMemCacheWidth = shared.sanitizeDecodeDimension(
      widget.memCacheWidth,
    );
    final explicitMemCacheHeight = shared.sanitizeDecodeDimension(
      widget.memCacheHeight,
    );
    if (explicitMemCacheWidth != null || explicitMemCacheHeight != null) {
      return _buildCachedNetworkImage(
        memCacheWidth: explicitMemCacheWidth,
        memCacheHeight: explicitMemCacheHeight,
      );
    }

    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final derivedWidth = shared.computePhysicalDecodeDimension(
      width,
      devicePixelRatio,
    );
    if (derivedWidth != null) {
      return _buildCachedNetworkImage(
        memCacheWidth: derivedWidth,
        memCacheHeight: null,
      );
    }

    final derivedHeight = shared.computePhysicalDecodeDimension(
      height,
      devicePixelRatio,
    );
    if (derivedHeight != null) {
      return _buildCachedNetworkImage(
        memCacheWidth: null,
        memCacheHeight: derivedHeight,
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final constraintWidth = shared.computePhysicalDecodeDimension(
          constraints.maxWidth,
          devicePixelRatio,
        );
        final constraintHeight = constraintWidth == null
            ? shared.computePhysicalDecodeDimension(
                constraints.maxHeight,
                devicePixelRatio,
              )
            : null;
        return _buildCachedNetworkImage(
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
      shared.sanitizeDecodeDimension(maxWidth),
      shared.sanitizeDecodeDimension(maxHeight),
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
