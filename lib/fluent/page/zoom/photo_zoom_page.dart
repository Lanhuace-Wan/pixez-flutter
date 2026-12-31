import 'dart:io';

import 'package:pixez/er/toaster.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';
import 'package:pixez/clipboard_plugin.dart';
import 'package:pixez/component/viewer_control_bar.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:share_plus/share_plus.dart';

class PhotoZoomPage extends StatefulWidget {
  final int index;
  final Illusts illusts;

  const PhotoZoomPage({Key? key, required this.index, required this.illusts})
    : super(key: key);

  @override
  _PhotoZoomPageState createState() => _PhotoZoomPageState();
}

class _PhotoZoomPageState extends State<PhotoZoomPage> {
  late Illusts _illusts;
  late final PhotoZoomPageController _viewerController;
  int _index = 0;

  @override
  void initState() {
    _loadSource = userSetting.zoomQuality == 1;
    _illusts = widget.illusts;
    _index = widget.index;
    _viewerController = PhotoZoomPageController(
      initialPage: widget.index,
      pageCount: _illusts.pageCount,
    );
    nowUrl = _illusts.pageCount == 1
        ? (_loadSource
              ? _illusts.metaSinglePage!.originalImageUrl!
              : _illusts.imageUrls.large)
        : (_loadSource
              ? _illusts.metaPages[_index].imageUrls!.original
              : _illusts.metaPages[_index].imageUrls!.large);

    super.initState();
    initCache();
  }

  initCache() async {
    var fileInfo = await pixivCacheManager?.getFileFromCache(
      nowUrl,
    );
    if (mounted)
      setState(() {
        shareShow = fileInfo != null;
      });
  }

  @override
  void dispose() {
    _viewerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ViewerKeyboardScope(
      controller: _viewerController,
      child: ScaffoldPage(
        padding: const EdgeInsets.all(0),
        header: _buildCommandBar(context),
        content: Builder(
          builder: (context) {
            if (_illusts.pageCount == 1) {
              final url = _loadSource
                  ? _illusts.metaSinglePage!.originalImageUrl!
                  : _illusts.imageUrls.large;
              return Listener(
                onPointerSignal: (event) {
                  if (event is PointerScrollEvent) {
                    _viewerController.applyScrollZoom(event.scrollDelta.dy);
                  }
                },
                // PhotoView does not clip a zoomed image (the gallery does),
                // so keep it from painting over the command bar.
                child: ClipRect(
                  child: PhotoView(
                    filterQuality: FilterQuality.high,
                    initialScale: PhotoViewComputedScale.contained,
                    heroAttributes: PhotoViewHeroAttributes(tag: url),
                    imageProvider: PixivProvider.url(url),
                    loadingBuilder: (context, event) => _buildLoading(event),
                    controller: _viewerController.controllerForPage(0),
                  ),
                ),
              );
            } else {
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
                      final url = _loadSource
                          ? _illusts.metaPages[index].imageUrls!.original
                          : _illusts.metaPages[index].imageUrls!.large;
                      return PhotoViewGalleryPageOptions(
                        controller: _viewerController.controllerForPage(index),
                        imageProvider: PixivProvider.url(url),
                        initialScale: PhotoViewComputedScale.contained,
                        heroAttributes: PhotoViewHeroAttributes(tag: url),
                        filterQuality: FilterQuality.high,
                      );
                    },
                    itemCount: _illusts.metaPages.length,
                    onPageChanged: (index) async {
                      _viewerController.syncPage(index);
                      nowUrl = _loadSource
                          ? _illusts.metaPages[index].imageUrls!.original
                          : _illusts.metaPages[index].imageUrls!.large;
                      setState(() {
                        _index = index;
                        shareShow = false;
                      });
                      var file = await pixivCacheManager?.getFileFromCache(
                        nowUrl,
                      );
                      if (file != null && mounted)
                        setState(() {
                          shareShow = true;
                        });
                    },
                    loadingBuilder: (context, event) => _buildLoading(event),
                  ),
                ),
              );
            }
          },
        ),
      ),
    );
  }

  String nowUrl = "";

  bool show = false;
  bool shareShow = false;
  bool _loadSource = false;

  Widget _buildCommandBar(BuildContext context) {
    final l10n = I18n.of(context);
    return ListenableBuilder(
      listenable: _viewerController,
      builder: (context, _) {
        return CommandBar(
          mainAxisAlignment: MainAxisAlignment.end,
          primaryItems: [
            if (_illusts.pageCount > 1)
              CommandBarButton(
                icon: const Icon(FluentIcons.previous),
                label: Text(l10n.pre),
                onPressed: _index > 0
                    ? () => _viewerController.previousPage(context)
                    : null,
              ),
            CommandBarButton(
              icon: const Icon(FluentIcons.picture_library),
              label: Text("${_index + 1}/${widget.illusts.pageCount}"),
              onPressed: null,
            ),
            if (_illusts.pageCount > 1)
              CommandBarButton(
                icon: const Icon(FluentIcons.next),
                label: Text(l10n.next),
                onPressed: _index + 1 < widget.illusts.pageCount
                    ? () => _viewerController.nextPage(context)
                    : null,
              ),
            const CommandBarSeparator(),
            CommandBarButton(
              icon: const Icon(WindowsIcons.zoom_out),
              label: const Text('Zoom out'),
              onPressed: _viewerController.zoomOut,
            ),
            CommandBarButton(
              icon: const Icon(FluentIcons.refresh),
              label: const Text('Reset zoom'),
              onPressed: _viewerController.resetZoom,
            ),
            CommandBarButton(
              icon: const Icon(WindowsIcons.zoom_in),
              label: const Text('Zoom in'),
              onPressed: _viewerController.zoomIn,
            ),
            const CommandBarSeparator(),
            CommandBarButton(
              icon: const Icon(FluentIcons.copy),
              label: Text(l10n.copy),
              onPressed: () => ClipboardPlugin.copy(context, _illusts, _index),
            ),
            CommandBarButton(
              icon: const Icon(FluentIcons.save),
              label: Text(l10n.save),
              onPressed: () {
                if (_illusts.metaPages.isNotEmpty)
                  saveStore.saveImage(widget.illusts, index: _index);
                else
                  saveStore.saveImage(widget.illusts);
              },
            ),
            CommandBarButton(
              icon: const Icon(FluentIcons.share),
              label: Text(l10n.share),
              onPressed: () async {
                var file = await pixivCacheManager?.getFileFromCache(
                  nowUrl,
                );
                if (file != null) {
                  String targetPath = join(
                    (await getTemporaryDirectory()).path,
                    "share_cache",
                    basenameWithoutExtension(file.file.path) +
                        (nowUrl.endsWith(".png") ? ".png" : ".jpg"),
                  );
                  File targetFile = new File(targetPath);
                  if (!await targetFile.exists()) {
                    await targetFile.create(recursive: true);
                  }
                  await file.file.copy(targetPath);
                  SharePlus.instance.share(
                    ShareParams(files: [XFile(targetPath)]),
                  );
                } else {
                  Toaster.showText(
                    "can not find image cache",
                    severity: ToastSeverity.error,
                  );
                }
              },
            ),
            CommandBarButton(
              icon: Icon(
                _loadSource ? FluentIcons.picture : FluentIcons.picture_fill,
              ),
              label: Text(
                _loadSource ? l10n.source : l10n.large,
              ),
              onPressed: () {
                setState(() {
                  _loadSource = !_loadSource;
                });
              },
            ),
          ],
        );
      },
    );
  }

  Center _buildLoading(ImageChunkEvent? event) {
    double value = event == null || event.expectedTotalBytes == null
        ? 0
        : event.cumulativeBytesLoaded / event.expectedTotalBytes!;
    if (value == 1.0) {
      Future.delayed(Duration(milliseconds: 500), () {
        if (mounted) {
          setState(() {
            shareShow = true;
          });
        }
      });
    }
    return Center(
      child: Container(width: 60.0, height: 60.0, child: ProgressRing()),
    );
  }
}
