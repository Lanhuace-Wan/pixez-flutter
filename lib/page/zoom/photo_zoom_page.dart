import 'dart:io';
import 'dart:math' as math;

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
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

class PhotoZoomPage extends StatefulWidget {
  final int index;
  final Illusts illusts;
  final IllustStore illustStore;
  final String? heroTag;

  const PhotoZoomPage({
    Key? key,
    required this.index,
    required this.illusts,
    required this.illustStore,
    this.heroTag,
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
          ? (_illusts.metaSinglePage?.originalImageUrl ??
                _illusts.imageUrls.large)
          : _illusts.imageUrls.large;
    }
    return _loadSource
        ? _illusts.metaPages[index].imageUrls!.original
        : _illusts.metaPages[index].imageUrls!.large;
  }

  String _heroTagForIndex(int index, String url) {
    if (widget.heroTag != null && index == widget.index) {
      return widget.heroTag!;
    }
    return url;
  }

  void _restoreEdgeToEdge() {
    if (_fullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _restoreEdgeToEdge();
    super.dispose();
  }

  Future<void> initCache() async {
    try {
      final fileInfo = await pixivCacheManager?.getFileFromCache(nowUrl);
      if (mounted) {
        setState(() {
          shareShow = fileInfo != null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          shareShow = false;
        });
      }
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

  Widget _buildViewer(BuildContext context) {
    if (_illusts.pageCount == 1) {
      final url = _resolveUrl(0);
      return PhotoView(
        filterQuality: FilterQuality.high,
        initialScale: PhotoViewComputedScale.contained,
        heroAttributes: PhotoViewHeroAttributes(tag: _heroTagForIndex(0, url)),
        imageProvider: PixivProvider.url(url),
        loadingBuilder: (context, event) => _buildLoading(event),
      );
    }
    return ScrollConfiguration(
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
            heroAttributes: PhotoViewHeroAttributes(
              tag: _heroTagForIndex(index, url),
            ),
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
          try {
            final file = await pixivCacheManager?.getFileFromCache(nowUrl);
            if (file != null && mounted) {
              setState(() {
                shareShow = true;
              });
            }
          } catch (_) {}
        },
        loadingBuilder: (context, event) => _buildLoading(event),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppFoldableSpec spec = AppFoldableSpec.of(context);
    final Widget viewer = _buildViewer(context);

    return PopScope(
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (didPop) {
          _restoreEdgeToEdge();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          extendBody: true,
          extendBodyBehindAppBar: true,
          backgroundColor: Colors.black,
          body: spec.isTabletop
              ? _buildTabletopBody(context, spec, viewer)
              : _buildOverlayBody(context, viewer),
        ),
      ),
    );
  }

  Widget _buildOverlayBody(BuildContext context, Widget viewer) {
    final Duration chromeDuration = AppMotion.resolve(
      context,
      AppMotion.medium1,
    );
    final Curve chromeCurve = _fullScreen
        ? AppMotion.emphasizedAccelerate
        : AppMotion.emphasizedDecelerate;
    final Curve exitButtonCurve = _fullScreen
        ? AppMotion.emphasizedDecelerate
        : AppMotion.emphasizedAccelerate;

    return Stack(
      fit: StackFit.expand,
      children: [
        viewer,
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: IgnorePointer(
            ignoring: _fullScreen,
            child: AnimatedSlide(
              offset: _fullScreen ? const Offset(0, -1) : Offset.zero,
              duration: chromeDuration,
              curve: chromeCurve,
              child: AnimatedOpacity(
                opacity: _fullScreen ? 0.0 : 1.0,
                duration: chromeDuration,
                curve: chromeCurve,
                child: _buildTopOverlay(context),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: IgnorePointer(
            ignoring: _fullScreen,
            child: AnimatedSlide(
              offset: _fullScreen ? const Offset(0, 1) : Offset.zero,
              duration: chromeDuration,
              curve: chromeCurve,
              child: AnimatedOpacity(
                opacity: _fullScreen ? 0.0 : 1.0,
                duration: chromeDuration,
                curve: chromeCurve,
                child: _buildBottomBar(context),
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          bottom: 0,
          child: IgnorePointer(
            ignoring: !_fullScreen,
            child: AnimatedSlide(
              offset: _fullScreen ? Offset.zero : const Offset(0, 0.5),
              duration: chromeDuration,
              curve: exitButtonCurve,
              child: AnimatedOpacity(
                opacity: _fullScreen ? 1.0 : 0.0,
                duration: chromeDuration,
                curve: exitButtonCurve,
                child: _buildFullscreenExitButton(context),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTabletopBody(
    BuildContext context,
    AppFoldableSpec spec,
    Widget viewer,
  ) {
    final tokens = AppTokens.of(context);
    final Duration pageMotion = AppMotion.resolve(context, AppMotion.short4);

    return LayoutBuilder(
      builder: (BuildContext layoutContext, BoxConstraints constraints) {
        final double totalHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : spec.viewportSize.height;
        final double scale = spec.viewportSize.height > 0
            ? (totalHeight / spec.viewportSize.height).clamp(0.0, 1.0)
            : 1.0;
        final double gapHeight = (spec.hingeGapWidth * scale).clamp(
          1.0,
          totalHeight * 0.25,
        );
        final double maxTop = math.max(0.0, totalHeight - gapHeight);
        final double topPaneHeight = (spec.topPaneHeight * scale).clamp(
          0.0,
          maxTop,
        );
        final double bottomPaneHeight = math.max(
          0.0,
          totalHeight - topPaneHeight - gapHeight,
        );

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              key: const Key('photo_zoom_tabletop_top_pane'),
              height: topPaneHeight,
              child: ClipRect(child: viewer),
            ),
            SizedBox(
              key: const Key('photo_zoom_tabletop_hinge_gutter'),
              height: gapHeight,
              child: Center(
                child: ColoredBox(
                  color: Colors.white.withValues(alpha: 0.16),
                  child: const SizedBox(width: double.infinity, height: 1.0),
                ),
              ),
            ),
            SizedBox(
              key: const Key('photo_zoom_tabletop_bottom_pane'),
              height: bottomPaneHeight,
              child: ColoredBox(
                color: const Color(0xFF141218),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: tokens.spacingLg,
                      vertical: tokens.spacingMd,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.arrow_back,
                                color: Colors.white,
                              ),
                              onPressed: () {
                                _restoreEdgeToEdge();
                                Navigator.of(layoutContext).pop();
                              },
                            ),
                            SizedBox(width: tokens.spacingXs),
                            Expanded(
                              child: Text(
                                _illusts.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(layoutContext)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(color: Colors.white),
                              ),
                            ),
                            SizedBox(width: tokens.spacingSm),
                            _buildPageBadge(layoutContext),
                          ],
                        ),
                        if (_illusts.pageCount > 1) ...[
                          SizedBox(height: tokens.spacingSm),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                icon: const Icon(
                                  Icons.chevron_left,
                                  color: Colors.white,
                                ),
                                onPressed: _index > 0
                                    ? () {
                                        if (!_pageController.hasClients) return;
                                        if (pageMotion == Duration.zero) {
                                          _pageController.jumpToPage(
                                            _index - 1,
                                          );
                                        } else {
                                          _pageController.previousPage(
                                            duration: pageMotion,
                                            curve:
                                                AppMotion.emphasizedDecelerate,
                                          );
                                        }
                                      }
                                    : null,
                              ),
                              SizedBox(width: tokens.spacingLg),
                              IconButton(
                                icon: const Icon(
                                  Icons.chevron_right,
                                  color: Colors.white,
                                ),
                                onPressed: _index < _illusts.metaPages.length - 1
                                    ? () {
                                        if (!_pageController.hasClients) return;
                                        if (pageMotion == Duration.zero) {
                                          _pageController.jumpToPage(
                                            _index + 1,
                                          );
                                        } else {
                                          _pageController.nextPage(
                                            duration: pageMotion,
                                            curve:
                                                AppMotion.emphasizedDecelerate,
                                          );
                                        }
                                      }
                                    : null,
                              ),
                            ],
                          ),
                        ],
                        SizedBox(height: tokens.spacingMd),
                        Center(
                          child: Wrap(
                            spacing: tokens.spacingSm,
                            runSpacing: tokens.spacingSm,
                            alignment: WrapAlignment.center,
                            children: _buildActionButtons(
                              layoutContext,
                              includeFullscreen: false,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPageBadge(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Container(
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
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: Colors.white),
          ),
        ],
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
          colors: [Colors.black.withValues(alpha: 0.72), Colors.transparent],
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
                  _restoreEdgeToEdge();
                  Navigator.of(context).pop();
                },
              ),
              _buildPageBadge(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFullscreenExitButton(BuildContext context) {
    final tokens = AppTokens.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.all(tokens.spacingMd),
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
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final tokens = AppTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: [Colors.black.withValues(alpha: 0.78), Colors.transparent],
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
            children: _buildActionButtons(context, includeFullscreen: true),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildActionButtons(
    BuildContext context, {
    required bool includeFullscreen,
  }) {
    final Duration shareDuration = AppMotion.resolve(
      context,
      AppMotion.medium2,
    );
    return [
      if (includeFullscreen)
        IconButton(
          icon: const Icon(Icons.fullscreen, color: Colors.white),
          onPressed: _enterFullscreen,
        ),
      if (ClipboardPlugin.supported)
        IconButton(
          icon: const Icon(Icons.copy, color: Colors.white),
          onPressed: () => ClipboardPlugin.copy(context, _illusts, _index),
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
            if (userSetting.starAfterSave && (widget.illustStore.state == 0)) {
              widget.illustStore.star(
                restrict: userSetting.defaultPrivateLike ? "private" : "public",
              );
            }
          },
        ),
      ),
      AnimatedOpacity(
        opacity: shareShow ? 1 : 0.5,
        duration: shareDuration,
        child: Builder(
          builder: (buttonContext) {
            return IconButton(
              icon: const Icon(Icons.share, color: Colors.white),
              onPressed: () async {
                final box = buttonContext.findRenderObject() as RenderBox?;
                final shareOrigin = box != null
                    ? box.localToGlobal(Offset.zero) & box.size
                    : null;
                final file = await pixivCacheManager?.getFileFromCache(nowUrl);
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
                  SharePlus.instance.share(
                    ShareParams(
                      files: [XFile(targetPath)],
                      sharePositionOrigin: shareOrigin,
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
    ];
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
