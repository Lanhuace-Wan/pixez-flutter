import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:pixez/clipboard_plugin.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

class PhotoZoomPage extends StatefulWidget {
  final int index;
  final Illusts illusts;
  final IllustStore illustStore;

  const PhotoZoomPage({
    Key? key,
    required this.index,
    required this.illusts,
    required this.illustStore,
  }) : super(key: key);

  @override
  _PhotoZoomPageState createState() => _PhotoZoomPageState();
}

class _PhotoZoomPageState extends State<PhotoZoomPage> {
  late Illusts _illusts;
  late PageController _pageController;
  int _index = 0;

  String nowUrl = "";
  bool show = false;
  bool shareShow = false;
  bool _loadSource = false;
  bool _fullScreen = false;

  @override
  void initState() {
    _loadSource = userSetting.zoomQuality == 1;
    _illusts = widget.illusts;
    _index = widget.index;
    _pageController = PageController(initialPage: _index);
    nowUrl = _resolveUrl(_index);
    super.initState();
    initCache();
  }

  String _resolveUrl(int index) {
    if (_illusts.pageCount == 1) {
      return _loadSource
          ? _illusts.metaSinglePage!.originalImageUrl!
          : _illusts.imageUrls.large;
    }
    return _loadSource
        ? _illusts.metaPages[index].imageUrls!.original
        : _illusts.metaPages[index].imageUrls!.large;
  }

  @override
  void dispose() {
    _pageController.dispose();
    if (_fullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  Future<void> initCache() async {
    var fileInfo = await pixivCacheManager!.getFileFromCache(nowUrl);
    if (mounted) {
      setState(() {
        shareShow = fileInfo != null;
      });
    }
  }

  void _enterFullscreen() {
    setState(() {
      _fullScreen = true;
    });
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _exitFullscreen() {
    setState(() {
      _fullScreen = false;
    });
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  }

  @override
  Widget build(BuildContext context) {
    final Widget viewer;
    if (_illusts.pageCount == 1) {
      final url = _resolveUrl(0);
      viewer = PhotoView(
        filterQuality: FilterQuality.high,
        initialScale: PhotoViewComputedScale.contained,
        heroAttributes: PhotoViewHeroAttributes(tag: url),
        imageProvider: PixivProvider.url(url),
        loadingBuilder: (context, event) => _buildLoading(event),
      );
    } else {
      viewer = ScrollConfiguration(
        // Flutter excludes mouse from dragDevices by default (#1308).
        behavior: ScrollConfiguration.of(context).copyWith(
          dragDevices: {
            PointerDeviceKind.touch,
            PointerDeviceKind.stylus,
            PointerDeviceKind.invertedStylus,
            PointerDeviceKind.trackpad,
            PointerDeviceKind.mouse,
          },
        ),
        child: PhotoViewGallery.builder(
          scrollPhysics: const BouncingScrollPhysics(),
          pageController: _pageController,
          builder: (BuildContext context, int index) {
            final url = _resolveUrl(index);
            return PhotoViewGalleryPageOptions(
              imageProvider: PixivProvider.url(url),
              initialScale: PhotoViewComputedScale.contained,
              heroAttributes: PhotoViewHeroAttributes(tag: url),
              filterQuality: FilterQuality.high,
            );
          },
          itemCount: _illusts.metaPages.length,
          onPageChanged: (index) async {
            nowUrl = _resolveUrl(index);
            setState(() {
              _index = index;
              shareShow = false;
            });
            var file = await pixivCacheManager!.getFileFromCache(nowUrl);
            if (file != null && mounted) {
              setState(() {
                shareShow = true;
              });
            }
          },
          loadingBuilder: (context, event) => _buildLoading(event),
        ),
      );
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        extendBody: true,
        extendBodyBehindAppBar: true,
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            viewer,
            if (!_fullScreen)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: _buildTopOverlay(context),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: _buildBottomOverlay(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopOverlay(BuildContext context) {
    final tokens = AppTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.72),
            Colors.transparent,
          ],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: tokens.spacingSm,
            vertical: tokens.spacingXs,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: tokens.spacingMd,
                  vertical: tokens.spacingXs,
                ),
                decoration: BoxDecoration(
                  color: tokens.badgeContainer,
                  borderRadius: BorderRadius.circular(tokens.radiusFull),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.photo_library_outlined,
                      size: 16,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      "${_index + 1}/${widget.illusts.pageCount}",
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomOverlay(BuildContext context) {
    final tokens = AppTokens.of(context);
    if (_fullScreen) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.all(tokens.spacingMd),
          child: Align(
            alignment: Alignment.bottomLeft,
            child: Material(
              color: Colors.black.withValues(alpha: 0.45),
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: IconButton(
                onPressed: _exitFullscreen,
                icon: Icon(
                  Icons.fullscreen_exit,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [
            Colors.black.withValues(alpha: 0.78),
            Colors.transparent,
          ],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: tokens.spacingSm,
            vertical: tokens.spacingSm,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                icon: const Icon(Icons.fullscreen, color: Colors.white),
                onPressed: _enterFullscreen,
              ),
              if (ClipboardPlugin.supported)
                IconButton(
                  icon: const Icon(Icons.copy, color: Colors.white),
                  onPressed: () =>
                      ClipboardPlugin.copy(context, _illusts, _index),
                ),
              GestureDetector(
                onLongPress: () async {
                  HapticUtil.heavy();
                  if (_illusts.metaPages.isNotEmpty) {
                    saveStore.saveImage(widget.illusts, index: _index);
                  } else {
                    saveStore.saveImage(widget.illusts);
                  }
                },
                child: IconButton(
                  icon: const Icon(Icons.save_alt, color: Colors.white),
                  onPressed: () {
                    if (_illusts.metaPages.isNotEmpty) {
                      saveStore.saveImage(widget.illusts, index: _index);
                    } else {
                      saveStore.saveImage(widget.illusts);
                    }
                    if (userSetting.starAfterSave &&
                        (widget.illustStore.state == 0)) {
                      widget.illustStore.star(
                        restrict: userSetting.defaultPrivateLike
                            ? "private"
                            : "public",
                      );
                    }
                  },
                ),
              ),
              AnimatedOpacity(
                opacity: shareShow ? 1 : 0.5,
                duration: const Duration(milliseconds: 300),
                child: Builder(
                  builder: (buttonContext) {
                    return IconButton(
                      icon: const Icon(Icons.share, color: Colors.white),
                      onPressed: () async {
                        var file = await pixivCacheManager!.getFileFromCache(
                          nowUrl,
                        );
                        if (file != null) {
                          String targetPath = join(
                            (await getTemporaryDirectory()).path,
                            "share_cache",
                            basenameWithoutExtension(file.file.path) +
                                (nowUrl.endsWith(".png") ? ".png" : ".jpg"),
                          );
                          File targetFile = File(targetPath);
                          if (!targetFile.existsSync()) {
                            targetFile.createSync(recursive: true);
                          }
                          file.file.copySync(targetPath);
                          final box =
                              buttonContext.findRenderObject() as RenderBox?;
                          SharePlus.instance.share(
                            ShareParams(
                              files: [XFile(targetPath)],
                              sharePositionOrigin: box != null
                                  ? box.localToGlobal(Offset.zero) & box.size
                                  : null,
                            ),
                          );
                        } else {
                          AppFeedback.showError(
                            "can not find image cache",
                            context: mounted ? context : null,
                          );
                        }
                      },
                    );
                  },
                ),
              ),
              IconButton(
                icon: Icon(
                  !_loadSource ? Icons.hd_outlined : Icons.hd,
                  color: Colors.white,
                ),
                onPressed: () {
                  setState(() {
                    _loadSource = !_loadSource;
                    nowUrl = _resolveUrl(_index);
                  });
                  initCache();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Center _buildLoading(ImageChunkEvent? event) {
    double value = event == null || event.expectedTotalBytes == null
        ? 0
        : event.cumulativeBytesLoaded / event.expectedTotalBytes!;
    if (value == 1.0) {
      Future.delayed(const Duration(milliseconds: 500), () {
        if (mounted) {
          setState(() {
            shareShow = true;
          });
        }
      });
    }
    return Center(
      child: SizedBox(
        width: 24.0,
        height: 24.0,
        child: CircularProgressIndicator(
          value: value > 0 ? value : null,
          color: Colors.white,
          strokeWidth: 2.5,
        ),
      ),
    );
  }
}
