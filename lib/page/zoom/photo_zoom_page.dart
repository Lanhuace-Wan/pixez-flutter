import 'dart:io';

import 'package:pixez/er/toaster.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:pixez/clipboard_plugin.dart';
import 'package:pixez/component/fullscreen_motion.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/viewer_control_bar.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:pixez/utils/motion_util.dart';
import 'package:pixez/utils/system_ui_helper.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path/path.dart';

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
  late final PhotoZoomPageController _viewerController;
  int _index = 0;
  Brightness? _lastBrightness;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lastBrightness = Theme.of(this.context).brightness;
  }

  String nowUrl = "";
  bool shareShow = false;
  bool _loadSource = false;
  bool _fullScreen = false;

  @override
  void initState() {
    _loadSource = userSetting.zoomQuality == 1;
    _illusts = widget.illusts;
    _index = widget.index;
    _viewerController = PhotoZoomPageController(
      initialPage: widget.index,
      pageCount: _illusts.pageCount,
    );
    nowUrl = _currentImageUrl();

    super.initState();
    initCache();
  }

  @override
  void dispose() {
    _viewerController.dispose();
    if (_fullScreen) {
      SystemUiHelper.restoreEdgeToEdge(
        brightness: _lastBrightness,
        force: true,
      );
    }
    super.dispose();
  }

  String _currentImageUrl([int? pageIndex]) {
    final idx = pageIndex ?? _index;
    if (_illusts.pageCount == 1) {
      return _loadSource
          ? _illusts.metaSinglePage!.originalImageUrl!
          : _illusts.imageUrls.large;
    }
    return _loadSource
        ? _illusts.metaPages[idx].imageUrls!.original
        : _illusts.metaPages[idx].imageUrls!.large;
  }

  Future<void> initCache() async {
    final targetUrl = nowUrl;
    final fileInfo = await pixivCacheManager?.getFileFromCache(targetUrl);
    if (mounted && nowUrl == targetUrl) {
      setState(() {
        shareShow = fileInfo != null;
      });
    }
  }

  void _setFullScreen(bool fullScreen) {
    if (_fullScreen == fullScreen) return;
    setState(() {
      _fullScreen = fullScreen;
    });
    if (fullScreen) {
      SystemUiHelper.enterFullscreen();
    } else {
      SystemUiHelper.restoreEdgeToEdge(
        brightness: Theme.of(this.context).brightness,
        force: true,
      );
    }
  }

  void _toggleFullScreen() {
    _setFullScreen(!_fullScreen);
  }

  void _toggleLoadSource() {
    setState(() {
      _loadSource = !_loadSource;
      nowUrl = _currentImageUrl();
      shareShow = false;
    });
    initCache();
  }

  @override
  Widget build(BuildContext context) {
    return ViewerKeyboardScope(
      controller: _viewerController,
      child: Scaffold(
        extendBody: true,
        extendBodyBehindAppBar: true,
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: _illusts.pageCount == 1
                  ? _buildSinglePhoto(context)
                  : _buildGallery(context),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: _buildTopBar(context),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: _buildBottomBar(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSinglePhoto(BuildContext context) {
    final url = _currentImageUrl();
    return Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          _viewerController.applyScrollZoom(event.scrollDelta.dy);
        }
      },
      child: PhotoView(
        controller: _viewerController.controllerForPage(0),
        filterQuality: FilterQuality.high,
        initialScale: PhotoViewComputedScale.contained,
        heroAttributes: PhotoViewHeroAttributes(tag: url),
        imageProvider: PixivProvider.url(url),
        onTapUp: (context, details, controllerValue) => _toggleFullScreen(),
        loadingBuilder: (context, event) => _buildLoading(event),
      ),
    );
  }

  Widget _buildGallery(BuildContext context) {
    return Listener(
      onPointerSignal: (event) {
        if (event is PointerScrollEvent) {
          _viewerController.applyScrollZoom(event.scrollDelta.dy);
        }
      },
      child: ScrollConfiguration(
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
          pageController: _viewerController.pageController,
          builder: (BuildContext context, int index) {
            final url = _currentImageUrl(index);
            return PhotoViewGalleryPageOptions(
              controller: _viewerController.controllerForPage(index),
              imageProvider: PixivProvider.url(url),
              initialScale: PhotoViewComputedScale.contained,
              heroAttributes: PhotoViewHeroAttributes(tag: url),
              filterQuality: FilterQuality.high,
              onTapUp: (context, details, controllerValue) =>
                  _toggleFullScreen(),
            );
          },
          itemCount: _illusts.metaPages.length,
          onPageChanged: (index) {
            _viewerController.syncPage(index);
            setState(() {
              _index = index;
              nowUrl = _currentImageUrl(index);
              shareShow = false;
            });
            initCache();
          },
          loadingBuilder: (context, event) => _buildLoading(event),
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final l10n = I18n.of(context);
    return AnimatedOpacity(
      opacity: _fullScreen ? 0.0 : 1.0,
      duration: MotionUtil.resolveDuration(
        context,
        const Duration(milliseconds: 200),
      ),
      child: ChromeVisibilityGate(
        hidden: _fullScreen,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.72),
                        Colors.black.withValues(alpha: 0.36),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.7, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    PixEzIconButton(
                      icon: const Icon(Icons.arrow_back),
                      color: Colors.white,
                      semanticLabel: l10n.back,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    IgnorePointer(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const ExcludeSemantics(
                              child: Icon(
                                Icons.photo_library_outlined,
                                size: 18,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              "${_index + 1}/${widget.illusts.pageCount}",
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyLarge
                                  ?.copyWith(color: Colors.white),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final l10n = I18n.of(context);
    return AnimatedOpacity(
      opacity: _fullScreen ? 0.0 : 1.0,
      duration: MotionUtil.resolveDuration(
        context,
        const Duration(milliseconds: 200),
      ),
      child: ChromeVisibilityGate(
        hidden: _fullScreen,
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.72),
                        Colors.black.withValues(alpha: 0.36),
                        Colors.transparent,
                      ],
                      stops: const [0.0, 0.7, 1.0],
                    ),
                  ),
                ),
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ViewerControlBar(
                      controller: _viewerController,
                      foregroundColor: Colors.white,
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                    if (ClipboardPlugin.supported)
                      PixEzIconButton(
                        icon: const Icon(Icons.copy),
                        color: Colors.white,
                        semanticLabel: l10n.copy,
                        onPressed: () =>
                            ClipboardPlugin.copy(context, _illusts, _index),
                      ),
                    Tooltip(
                      message: l10n.save,
                      triggerMode: TooltipTriggerMode.manual,
                      child: GestureDetector(
                        child: PixEzIconButton(
                          icon: const Icon(Icons.save_alt),
                          color: Colors.white,
                          semanticLabel: l10n.save,
                          showTooltip: false,
                          onPressed: () {
                            if (_illusts.metaPages.isNotEmpty) {
                              saveStore.saveImage(
                                widget.illusts,
                                index: _index,
                              );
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
                        onLongPress: () async {
                          HapticUtil.heavy();
                          if (_illusts.metaPages.isNotEmpty) {
                            saveStore.saveImage(widget.illusts, index: _index);
                          } else {
                            saveStore.saveImage(widget.illusts);
                          }
                        },
                      ),
                    ),
                    AnimatedOpacity(
                      opacity: shareShow ? 1 : 0.5,
                      duration: MotionUtil.resolveDuration(
                        context,
                        const Duration(milliseconds: 500),
                      ),
                      child: Builder(
                        builder: (context) {
                          return PixEzIconButton(
                            icon: const Icon(Icons.share),
                            color: Colors.white,
                            semanticLabel: l10n.share,
                            onPressed: () async {
                              var file = await pixivCacheManager
                                  ?.getFileFromCache(nowUrl);
                              if (file != null) {
                                String targetPath = join(
                                  (await getTemporaryDirectory()).path,
                                  "share_cache",
                                  basenameWithoutExtension(file.file.path) +
                                      (nowUrl.endsWith(".png")
                                          ? ".png"
                                          : ".jpg"),
                                );
                                File targetFile = File(targetPath);
                                if (!await targetFile.exists()) {
                                  await targetFile.create(recursive: true);
                                }
                                await file.file.copy(targetPath);
                                if (!context.mounted) return;
                                final box =
                                    context.findRenderObject() as RenderBox?;
                                if (box == null) return;
                                SharePlus.instance.share(
                                  ShareParams(
                                    files: [XFile(targetPath)],
                                    sharePositionOrigin:
                                        box.localToGlobal(Offset.zero) &
                                            box.size,
                                  ),
                                );
                              } else {
                                Toaster.showText("can not find image cache");
                              }
                            },
                          );
                        },
                      ),
                    ),
                    _loadSource
                        ? PixEzIconButton.filledTonal(
                            isSelected: true,
                            toggled: true,
                            icon: const Icon(Icons.hd),
                            semanticLabel: l10n.hd_quality,
                            tooltip: l10n.source,
                            onPressed: _toggleLoadSource,
                          )
                        : PixEzIconButton(
                            isSelected: false,
                            toggled: false,
                            icon: const Icon(Icons.hd_outlined),
                            color: Colors.white,
                            semanticLabel: l10n.hd_quality,
                            tooltip: l10n.source,
                            onPressed: _toggleLoadSource,
                          ),
                    PixEzIconButton(
                      icon: const Icon(Icons.fullscreen),
                      color: Colors.white,
                      semanticLabel: l10n.fullscreen,
                      onPressed: () => _setFullScreen(true),
                    ),
                  ],
                ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoading(ImageChunkEvent? event) {
    final double? value = event == null ||
            event.expectedTotalBytes == null ||
            event.expectedTotalBytes == 0
        ? null
        : event.cumulativeBytesLoaded / event.expectedTotalBytes!;
    if (value != null && value >= 1.0) {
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
        width: 40.0,
        height: 40.0,
        child: CircularProgressIndicator(
          value: value,
          color: Colors.white,
          strokeWidth: 3.0,
        ),
      ),
    );
  }
}
