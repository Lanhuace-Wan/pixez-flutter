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
import 'package:pixez/theme/app_theme.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

class PhotoZoomPage extends StatefulWidget {
  final int index;
  final Illusts illusts;
  final IllustStore illustStore;
  final String? heroTag;
  final String Function(int index)? heroTagBuilder;

  const PhotoZoomPage({
    Key? key,
    required this.index,
    required this.illusts,
    required this.illustStore,
    this.heroTag,
    this.heroTagBuilder,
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
  bool _isZoomed = false;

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
    final String? builtTag = widget.heroTagBuilder?.call(index);
    if (builtTag != null) {
      return builtTag;
    }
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

  bool get _isEInk => userSetting.isEInkMode;

  bool _disableAnimations(BuildContext context) {
    return userSetting.disableAnimations ||
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
  }

  bool _useInstantPaging(BuildContext context) {
    return _isEInk || _disableAnimations(context);
  }

  Duration _resolveMotion(BuildContext context, Duration base) {
    if (_disableAnimations(context)) {
      return Duration.zero;
    }
    return AppMotion.resolve(context, base);
  }

  Color _canvasBackground(BuildContext context) {
    return _isEInk ? Theme.of(context).colorScheme.surface : Colors.black;
  }

  Color _overlayForeground(BuildContext context) {
    return _isEInk ? Theme.of(context).colorScheme.onSurface : Colors.white;
  }

  void _goToPage(BuildContext context, int targetIndex) {
    if (_illusts.pageCount <= 1 || !_pageController.hasClients) return;
    final int maxIndex = _illusts.metaPages.length - 1;
    if (targetIndex < 0 || targetIndex > maxIndex || targetIndex == _index) {
      return;
    }
    final Duration pageMotion = _useInstantPaging(context)
        ? Duration.zero
        : AppMotion.resolve(context, AppMotion.short4);
    if (pageMotion == Duration.zero) {
      _pageController.jumpToPage(targetIndex);
    } else if (targetIndex < _index) {
      _pageController.previousPage(
        duration: pageMotion,
        curve: AppMotion.emphasizedDecelerate,
      );
    } else {
      _pageController.nextPage(
        duration: pageMotion,
        curve: AppMotion.emphasizedDecelerate,
      );
    }
  }

  Widget _buildViewer(BuildContext context) {
    final bool disableHero = _disableAnimations(context);
    final BoxDecoration backgroundDecoration = BoxDecoration(
      color: _canvasBackground(context),
    );
    if (_illusts.pageCount == 1) {
      final url = _resolveUrl(0);
      return PhotoView(
        filterQuality: FilterQuality.high,
        initialScale: PhotoViewComputedScale.contained,
        backgroundDecoration: backgroundDecoration,
        heroAttributes: disableHero
            ? null
            : PhotoViewHeroAttributes(tag: _heroTagForIndex(0, url)),
        imageProvider: PixivProvider.url(url),
        loadingBuilder: (context, event) => _buildLoading(context, event),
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
        scrollPhysics: _isEInk
            ? const ClampingScrollPhysics()
            : const BouncingScrollPhysics(),
        backgroundDecoration: backgroundDecoration,
        pageController: _pageController,
        builder: (BuildContext context, int index) {
          final url = _resolveUrl(index);
          return PhotoViewGalleryPageOptions(
            imageProvider: PixivProvider.url(url),
            initialScale: PhotoViewComputedScale.contained,
            heroAttributes: disableHero
                ? null
                : PhotoViewHeroAttributes(
                    tag: _heroTagForIndex(index, url),
                  ),
            filterQuality: FilterQuality.high,
          );
        },
        itemCount: _illusts.metaPages.length,
        scaleStateChangedCallback: (PhotoViewScaleState scaleState) {
          final bool zoomed = scaleState != PhotoViewScaleState.initial;
          if (_isZoomed != zoomed && mounted) {
            setState(() {
              _isZoomed = zoomed;
            });
          }
        },
        onPageChanged: (index) async {
          nowUrl = _resolveUrl(index);
          setState(() {
            _index = index;
            _isZoomed = false;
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
        loadingBuilder: (context, event) => _buildLoading(context, event),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppFoldableSpec spec = AppFoldableSpec.of(context);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Widget viewer = _buildViewer(context);
    final SystemUiOverlayStyle overlayStyle = _isEInk
        ? AppThemeBuilder.systemOverlayStyle(colorScheme)
        : SystemUiOverlayStyle.light;

    return PopScope(
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (didPop) {
          _restoreEdgeToEdge();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: overlayStyle,
        child: Scaffold(
          extendBody: true,
          extendBodyBehindAppBar: true,
          backgroundColor: _canvasBackground(context),
          body: spec.isTabletop
              ? _buildTabletopBody(context, spec, viewer)
              : _buildOverlayBody(context, viewer),
        ),
      ),
    );
  }

  Widget _buildEInkEdgeTapZone(
    BuildContext context, {
    required Key key,
    required bool isPrevious,
    required bool enabled,
  }) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final IconData icon = isPrevious ? Icons.chevron_left : Icons.chevron_right;
    return IgnorePointer(
      ignoring: !enabled,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: isPrevious ? 'Previous page' : 'Next page',
        child: GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          onTap: enabled
              ? () => _goToPage(context, isPrevious ? _index - 1 : _index + 1)
              : null,
          child: (!_fullScreen && enabled)
              ? Center(
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: colorScheme.surface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: colorScheme.outlineVariant,
                        width: 1,
                      ),
                    ),
                    child: Icon(icon, size: 22, color: colorScheme.onSurface),
                  ),
                )
              : const SizedBox.expand(),
        ),
      ),
    );
  }

  Widget _buildOverlayBody(BuildContext context, Widget viewer) {
    final Duration chromeDuration = _resolveMotion(context, AppMotion.medium1);
    final Curve chromeCurve = _fullScreen
        ? AppMotion.emphasizedAccelerate
        : AppMotion.emphasizedDecelerate;
    final Curve exitButtonCurve = _fullScreen
        ? AppMotion.emphasizedDecelerate
        : AppMotion.emphasizedAccelerate;
    final bool showEInkTapZones =
        _isEInk && _illusts.pageCount > 1 && _illusts.metaPages.length > 1;
    final EdgeInsets mediaPadding =
        MediaQuery.maybePaddingOf(context) ?? EdgeInsets.zero;

    return Stack(
      fit: StackFit.expand,
      children: [
        viewer,
        if (showEInkTapZones) ...[
          Positioned(
            left: mediaPadding.left,
            top: 80,
            bottom: 80,
            width: 56,
            child: _buildEInkEdgeTapZone(
              context,
              key: const Key('photo_zoom_eink_prev_zone'),
              isPrevious: true,
              enabled: !_isZoomed && _index > 0,
            ),
          ),
          Positioned(
            right: mediaPadding.right,
            top: 80,
            bottom: 80,
            width: 56,
            child: _buildEInkEdgeTapZone(
              context,
              key: const Key('photo_zoom_eink_next_zone'),
              isPrevious: false,
              enabled: !_isZoomed && _index < _illusts.metaPages.length - 1,
            ),
          ),
        ],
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
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fg = _overlayForeground(context);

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
                  color: _isEInk
                      ? colorScheme.outlineVariant
                      : Colors.white.withValues(alpha: 0.16),
                  child: const SizedBox(width: double.infinity, height: 1.0),
                ),
              ),
            ),
            SizedBox(
              key: const Key('photo_zoom_tabletop_bottom_pane'),
              height: bottomPaneHeight,
              child: Material(
                color: _isEInk ? colorScheme.surface : const Color(0xFF141218),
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
                              icon: Icon(Icons.arrow_back, color: fg),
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
                                    ?.copyWith(color: fg),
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
                                icon: Icon(
                                  Icons.chevron_left,
                                  color: _index > 0
                                      ? fg
                                      : fg.withValues(alpha: 0.38),
                                ),
                                onPressed: _index > 0
                                    ? () => _goToPage(layoutContext, _index - 1)
                                    : null,
                              ),
                              SizedBox(width: tokens.spacingLg),
                              IconButton(
                                icon: Icon(
                                  Icons.chevron_right,
                                  color: _index < _illusts.metaPages.length - 1
                                      ? fg
                                      : fg.withValues(alpha: 0.38),
                                ),
                                onPressed: _index < _illusts.metaPages.length - 1
                                    ? () => _goToPage(layoutContext, _index + 1)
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
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fg = _isEInk ? colorScheme.onSurface : Colors.white;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.spacingMd,
        vertical: tokens.spacingXs,
      ),
      decoration: BoxDecoration(
        color: _isEInk ? colorScheme.surfaceContainer : tokens.badgeContainer,
        border: _isEInk
            ? Border.all(color: colorScheme.outlineVariant, width: 1)
            : null,
        borderRadius: BorderRadius.circular(tokens.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.photo_library_outlined, size: 16, color: fg),
          const SizedBox(width: 6),
          Text(
            "${_index + 1}/${widget.illusts.pageCount}",
            style: Theme.of(
              context,
            ).textTheme.labelLarge?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }

  Widget _buildTopOverlay(BuildContext context) {
    final tokens = AppTokens.of(context);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fg = _overlayForeground(context);
    return DecoratedBox(
      decoration: _isEInk
          ? BoxDecoration(
              color: colorScheme.surface,
              border: Border(
                bottom: BorderSide(color: colorScheme.outlineVariant, width: 1),
              ),
            )
          : BoxDecoration(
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
                icon: Icon(Icons.arrow_back, color: fg),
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
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.all(tokens.spacingMd),
        child: Material(
          color: _isEInk
              ? colorScheme.surface
              : Colors.black.withValues(alpha: 0.45),
          shape: _isEInk
              ? CircleBorder(side: BorderSide(color: colorScheme.outline))
              : const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: IconButton(
            onPressed: _exitFullscreen,
            icon: Icon(
              Icons.fullscreen_exit,
              color: _isEInk
                  ? colorScheme.onSurface
                  : Colors.white.withValues(alpha: 0.85),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final tokens = AppTokens.of(context);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: _isEInk
          ? BoxDecoration(
              color: colorScheme.surface,
              border: Border(
                top: BorderSide(color: colorScheme.outlineVariant, width: 1),
              ),
            )
          : BoxDecoration(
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
    final Duration shareDuration = _resolveMotion(context, AppMotion.medium2);
    final Color fg = _overlayForeground(context);
    return [
      if (includeFullscreen)
        IconButton(
          icon: Icon(Icons.fullscreen, color: fg),
          onPressed: _enterFullscreen,
        ),
      if (ClipboardPlugin.supported)
        IconButton(
          icon: Icon(Icons.copy, color: fg),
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
          icon: Icon(Icons.save_alt, color: fg),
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
              icon: Icon(Icons.share, color: fg),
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
        icon: Icon(!_loadSource ? Icons.hd_outlined : Icons.hd, color: fg),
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

  Center _buildLoading(BuildContext context, ImageChunkEvent? event) {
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
          color: _overlayForeground(context),
          strokeWidth: 2.5,
        ),
      ),
    );
  }
}
