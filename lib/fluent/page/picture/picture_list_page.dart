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

import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/artwork_navigation_scope.dart';
import 'package:pixez/fluent/component/pixez_icon_button.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/fluent/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/utils/motion_util.dart';

class PictureListPage extends StatefulWidget {
  final IllustStore store;
  final List<IllustStore> iStores;
  final String? heroString;
  final LightingStore? lightingStore;

  const PictureListPage(
      {Key? key,
      required this.lightingStore,
      required this.store,
      required this.iStores,
      this.heroString})
      : super(key: key);

  @override
  _PictureListPageState createState() => _PictureListPageState();
}

class _PictureListPageState extends State<PictureListPage> {
  late PageController _pageController;
  late int nowPosition;
  late LightingStore? _lightingStore;
  late List<IllustStore> _iStores;
  late IllustStore _store;
  double screenWidth = 0;

  @override
  void initState() {
    _store = widget.store;
    _iStores = widget.iStores;
    _lightingStore = widget.lightingStore;
    nowPosition = _iStores.indexOf(_store);
    _pageController = PageController(initialPage: nowPosition);
    super.initState();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  int get _maxPageIndex =>
      _lightingStore != null ? _iStores.length : _iStores.length - 1;

  void _goToArtwork(int targetIndex) {
    if (_iStores.isEmpty) return;
    final clamped = targetIndex.clamp(0, _maxPageIndex);
    if (clamped == nowPosition) return;
    final duration = MotionUtil.resolveDuration(
      context,
      const Duration(milliseconds: 200),
    );
    if (_pageController.hasClients) {
      if (duration == Duration.zero) {
        _pageController.jumpToPage(clamped);
      } else {
        _pageController.animateToPage(
          clamped,
          duration: duration,
          curve: Curves.easeInOut,
        );
      }
    }
    setState(() {
      nowPosition = clamped;
    });
  }

  Widget _buildFluentNavButton(
    BuildContext context, {
    required bool isPrevious,
    required bool enabled,
    required String semanticLabel,
    required VoidCallback? onPressed,
  }) {
    final theme = FluentTheme.of(context);
    return Acrylic(
      elevation: enabled ? 4 : 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: theme.resources.cardStrokeColorDefault),
      ),
      child: SizedBox(
        width: 48,
        height: 48,
        child: PixEzFluentIconButton(
          icon: Icon(
            isPrevious ? FluentIcons.chevron_left : FluentIcons.chevron_right,
          ),
          semanticLabel: semanticLabel,
          onPressed: onPressed,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        screenWidth = constraints.maxWidth / 2;
        return Observer(builder: (_) {
          final maxIndex = _maxPageIndex;
          return ArtworkNavigationScope(
            canGoPrevious: nowPosition > 0,
            canGoNext: nowPosition < maxIndex,
            onPrevious: () => _goToArtwork(nowPosition - 1),
            onNext: () => _goToArtwork(nowPosition + 1),
            buttonBuilder: _buildFluentNavButton,
            child: Stack(
              children: [
                PageView.builder(
                  controller: _pageController,
                  physics: NeverScrollableScrollPhysics(),
                  onPageChanged: (index) {
                    if (nowPosition != index) {
                      setState(() {
                        nowPosition = index;
                      });
                    }
                  },
                  itemBuilder: (BuildContext context, int index) {
                    if (index == _iStores.length && _lightingStore != null) {
                      return PictureListNextPage(
                        lightingStore: _lightingStore!,
                      );
                    }
                    final f = _iStores[index];
                    String? tag =
                        nowPosition == index ? widget.heroString : null;
                    return IllustLightingPage(
                      id: f.id,
                      heroString: tag,
                      store: f,
                    );
                  },
                  itemCount: _lightingStore != null
                      ? _iStores.length + 1
                      : _iStores.length,
                ),
                Container(
                  margin: EdgeInsets.all(24),
                  child: GestureDetector(
                    onHorizontalDragEnd: (DragEndDetails detail) {
                      final pixelsPerSecond = detail.velocity.pixelsPerSecond;
                      if (pixelsPerSecond.dy.abs() > pixelsPerSecond.dx.abs())
                        return;
                      if (pixelsPerSecond.dx.abs() > screenWidth) {
                        int result = nowPosition;
                        if (pixelsPerSecond.dx < 0)
                          result++;
                        else
                          result--;
                        _goToArtwork(result);
                      }
                    },
                  ),
                ),
              ],
            ),
          );
        });
      },
    );
  }
}

class PictureListNextPage extends StatefulWidget {
  final LightingStore lightingStore;
  const PictureListNextPage({super.key, required this.lightingStore});

  @override
  State<PictureListNextPage> createState() => _PictureListNextPageState();
}

class _PictureListNextPageState extends State<PictureListNextPage> {
  late LightingStore _lightingStore;
  bool? loadResult;
  @override
  void initState() {
    _lightingStore = widget.lightingStore;
    super.initState();
    _maybeFetch(true);
  }

  _maybeFetch(bool firstIn) async {
    if (_lightingStore.nextUrl == null) return;
    try {
      if (!firstIn) {
        setState(() {
          loadResult = null;
        });
      }
      final result = await _lightingStore.fetchNext();
      if (mounted) {
        setState(() {
          loadResult = result;
        });
      }
    } catch (e) {}
  }

  @override
  Widget build(BuildContext context) {
    if (_lightingStore.nextUrl == null) {
      return ScaffoldPage(
        header: PageHeader(),
        content: Center(child: Text("No More")),
      );
    }
    if (loadResult == false) {
      return ScaffoldPage(
        header: PageHeader(),
        content: Container(
            child: Center(
          child: Column(children: [
            Text("Load Failed"),
            HyperlinkButton(
                onPressed: () {
                  _maybeFetch(false);
                },
                child: Text("Retry"))
          ]),
        )),
      );
    }
    return ScaffoldPage(
      content: Center(
        child: ProgressRing(),
      ),
    );
  }
}
