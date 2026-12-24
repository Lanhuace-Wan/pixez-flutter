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
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/theme/md3_transitions.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

Tween<Rect?> _zoomArcRectTween(Rect? begin, Rect? end) =>
    MaterialRectArcTween(begin: begin, end: end);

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
  bool _systemImmersiveApplied = false;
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

  String _resolvePreviewUrl(int index) {
    if (_illusts.pageCount == 1 || _illusts.metaPages.isEmpty) {
      return _illusts.imageUrls.medium;
    }
    if (index >= 0 && index < _illusts.metaPages.length) {
      return _illusts.metaPages[index].imageUrls?.medium ??
          _illusts.imageUrls.medium;
    }
    return _illusts.imageUrls.medium;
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

  bool _allowImmersiveSystemUi(BuildContext context) {
    if (_isEInk) return true;
    final foldable = AppFoldableSpec.of(context);
    return foldable.posture == AppFoldablePosture.compact &&
        foldable.viewportSize.width < 600.0;
  }

  void _restoreEdgeToEdge() {
    if (_systemImmersiveApplied) {
      _systemImmersiveApplied = false;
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
    if (_allowImmersiveSystemUi(this.context)) {
      _systemImmersiveApplied = true;
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  void _exitFullscreen() {
    setState(() {
      _fullScreen = false;
    });
    _restoreEdgeToEdge();
  }

  bool get _isEInk => userSetting.isEInkMode;

  bool _disableAnimations(BuildContext context) {
    return Md3MotionPolicy.isInstant(context) ||
        Md3MotionPolicy.isReduced(context);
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
            : PhotoViewHeroAttributes(
                tag: _heroTagForIndex(0, url),
                createRectTween: _zoomArcRectTween,
              ),
        imageProvider: PixivProvider.url(url),
        loadingBuilder: (context, event) =>
            _buildLoading(context, event, explicitIndex: 0),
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
                    createRectTween: _zoomArcRectTween,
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
    final Duration chromeDuration = _resolveMotion(context, AppMotion.short4);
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
            bottom: 88,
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
            bottom: 88,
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
                child: Md3SharedElementContentReveal(
                  begin: 0.25,
                  offsetY: -8.0,
                  child: _buildTopOverlay(context),
                ),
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
                child: Md3SharedElementContentReveal(
                  begin: 0.25,
                  offsetY: 12.0,
                  child: _buildBottomBar(context),
                ),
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

  Widget _buildPageBadge(BuildContext context, {bool embeddedInDock = false}) {
    final tokens = AppTokens.of(context);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fg = _isEInk ? colorScheme.onSurface : Colors.white;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: embeddedInDock ? tokens.spacingSm : tokens.spacingMd,
        vertical: tokens.spacingXs,
      ),
      decoration: BoxDecoration(
        color: embeddedInDock
            ? (_isEInk
                  ? colorScheme.surfaceContainerLow
                  : Colors.white.withValues(alpha: 0.10))
            : (_isEInk ? colorScheme.surfaceContainer : tokens.badgeContainer),
        border: _isEInk
            ? Border.all(color: colorScheme.outlineVariant, width: 1)
            : null,
        borderRadius: BorderRadius.circular(tokens.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.photo_library_outlined, size: 15, color: fg),
          const SizedBox(width: 6),
          Text(
            "${_index + 1}/${widget.illusts.pageCount}",
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTopOverlay(BuildContext context) {
    final tokens = AppTokens.of(context);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fg = _overlayForeground(context);
    return SafeArea(
      bottom: false,
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: Padding(
          padding: EdgeInsets.all(tokens.spacingSm),
          child: Material(
            color: _isEInk
                ? colorScheme.surface
                : Colors.black.withValues(alpha: 0.50),
            shape: CircleBorder(
              side: BorderSide(
                color: _isEInk
                    ? colorScheme.outline
                    : Colors.white.withValues(alpha: 0.16),
                width: 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: IconButton(
              tooltip: MaterialLocalizations.of(context).backButtonTooltip,
              icon: Icon(Icons.arrow_back, color: fg),
              onPressed: () {
                _restoreEdgeToEdge();
                Navigator.of(context).pop();
              },
            ),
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
              : Colors.black.withValues(alpha: 0.52),
          shape: CircleBorder(
            side: BorderSide(
              color: _isEInk
                  ? colorScheme.outline
                  : Colors.white.withValues(alpha: 0.16),
              width: 1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: IconButton(
            onPressed: _exitFullscreen,
            icon: Icon(
              Icons.fullscreen_exit,
              color: _isEInk
                  ? colorScheme.onSurface
                  : Colors.white.withValues(alpha: 0.90),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final tokens = AppTokens.of(context);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          tokens.spacingMd,
          tokens.spacingXs,
          tokens.spacingMd,
          tokens.spacingMd,
        ),
        child: Center(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Material(
              color: _isEInk ? colorScheme.surface : const Color(0xE618181E),
              elevation: _isEInk ? 0 : 6,
              shadowColor: Colors.black.withValues(alpha: 0.55),
              shape: StadiumBorder(
                side: BorderSide(
                  color: _isEInk
                      ? colorScheme.outline
                      : Colors.white.withValues(alpha: 0.15),
                  width: 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: tokens.spacingSm,
                  vertical: 4.0,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildPageBadge(context, embeddedInDock: true),
                    Container(
                      width: 1,
                      height: 22,
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      color: _isEInk
                          ? colorScheme.outlineVariant
                          : Colors.white.withValues(alpha: 0.18),
                    ),
                    ..._buildActionButtons(context, includeFullscreen: true),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildActionButtons(
    BuildContext context, {
    required bool includeFullscreen,
  }) {
    final Duration shareDuration = _resolveMotion(context, AppMotion.short4);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fg = _overlayForeground(context);
    return [
      DecoratedBox(
        decoration: BoxDecoration(
          color: _loadSource
              ? (_isEInk
                    ? colorScheme.secondaryContainer
                    : Colors.white.withValues(alpha: 0.16))
              : Colors.transparent,
          shape: BoxShape.circle,
        ),
        child: IconButton(
          icon: Icon(!_loadSource ? Icons.hd_outlined : Icons.hd, color: fg),
          onPressed: () {
            HapticUtil.selectionClick();
            setState(() {
              _loadSource = !_loadSource;
              nowUrl = _resolveUrl(_index);
            });
            initCache();
          },
        ),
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
            HapticUtil.light();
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
      if (ClipboardPlugin.supported)
        IconButton(
          icon: Icon(Icons.copy, color: fg),
          onPressed: () => ClipboardPlugin.copy(context, _illusts, _index),
        ),
      if (includeFullscreen)
        IconButton(
          icon: Icon(Icons.fullscreen, color: fg),
          onPressed: _enterFullscreen,
        ),
    ];
  }

  Widget _buildLoading(
    BuildContext context,
    ImageChunkEvent? event, {
    int? explicitIndex,
  }) {
    final double value = event == null || event.expectedTotalBytes == null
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

    final Widget spinner = Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: _isEInk
            ? Theme.of(context).colorScheme.surface
            : Colors.black.withValues(alpha: 0.48),
        shape: BoxShape.circle,
      ),
      child: SizedBox(
        width: 22.0,
        height: 22.0,
        child: CircularProgressIndicator(
          value: value > 0 ? value : null,
          color: _overlayForeground(context),
          strokeWidth: 2.4,
        ),
      ),
    );

    if (_disableAnimations(context)) {
      return Center(child: spinner);
    }

    int? resolvedIndex = explicitIndex;
    if (resolvedIndex == null) {
      final Key? pvKey = context.findAncestorWidgetOfExactType<PhotoView>()?.key;
      if (pvKey is ObjectKey && pvKey.value is int) {
        resolvedIndex = pvKey.value as int;
      }
    }
    if (resolvedIndex == null) {
      return Center(child: spinner);
    }

    final String fullUrl = _resolveUrl(resolvedIndex);
    final String previewUrl = _resolvePreviewUrl(resolvedIndex);
    final String heroTag = _heroTagForIndex(resolvedIndex, fullUrl);

    return LayoutBuilder(
      builder: (layoutContext, constraints) {
        final Size viewport = MediaQuery.sizeOf(layoutContext);
        final double maxW = constraints.maxWidth.isFinite &&
                constraints.maxWidth > 0
            ? constraints.maxWidth
            : viewport.width;
        final double maxH = constraints.maxHeight.isFinite &&
                constraints.maxHeight > 0
            ? constraints.maxHeight
            : viewport.height;
        final double aspect =
            (_illusts.width > 0 && _illusts.height > 0)
                ? _illusts.width.toDouble() / _illusts.height.toDouble()
                : 1.0;
        double targetW = maxW;
        double targetH = aspect > 0 ? targetW / aspect : maxH;
        if (targetH > maxH && maxH > 0) {
          targetH = maxH;
          targetW = targetH * aspect;
        }
        return Center(
          child: SizedBox(
            width: targetW,
            height: targetH,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Md3SharedElement(
                  tag: heroTag,
                  closedRadius: 0.0,
                  openRadius: 0.0,
                  fit: BoxFit.contain,
                  child: PixivImage(
                    previewUrl,
                    width: targetW,
                    height: targetH,
                    fit: BoxFit.contain,
                    fade: false,
                  ),
                ),
                // The preview is already on screen: show only a slim progress
                // line at the image's bottom edge instead of a centre blob.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: LinearProgressIndicator(
                      minHeight: 2.5,
                      value: value > 0 ? value : null,
                      color: _isEInk
                          ? Theme.of(layoutContext).colorScheme.onSurface
                          : Colors.white,
                      backgroundColor: Colors.white.withValues(alpha: 0.12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
