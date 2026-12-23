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

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/theme/foldable_layout.dart';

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
  late int _initialPosition;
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
    final int initialIndex = _iStores.indexOf(_store);
    _initialPosition = initialIndex >= 0 ? initialIndex : 0;
    nowPosition = _initialPosition;
    _pageController = PageController(initialPage: nowPosition);
    super.initState();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    screenWidth = MediaQuery.of(context).size.width / 2;
    return Observer(builder: (_) {
      return MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(gestureSettings: DeviceGestureSettings(touchSlop: 50)),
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
          child: PageView.builder(
            controller: _pageController,
            physics: userSetting.swipeChangeArtwork
                ? null
                : NeverScrollableScrollPhysics(),
            onPageChanged: (int page) {
              if (nowPosition != page) {
                setState(() {
                  nowPosition = page;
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
              // The hero tag stays constant per index (stable subtree, no
              // image remount on swipe). HeroMode disables the opened illust's
              // page once the user swipes elsewhere (it may be kept alive
              // offscreen), so the return flight only lands on the card when
              // the user is still on the illust they opened; otherwise the
              // pop degrades to the route's plain fade. Other pages keep their
              // own (zoom/avatar) heroes.
              final String? tag =
                  index == _initialPosition ? widget.heroString : null;
              return HeroMode(
                enabled: index != _initialPosition ||
                    nowPosition == _initialPosition,
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                      gestureSettings:
                          DeviceGestureSettings(touchSlop: kTouchSlop)),
                  child: IllustLightingPage(
                    id: f.id,
                    heroString: tag,
                    store: f,
                    onHorizontalDragEnd: (details) {
                      _onDrag(details);
                    },
                  ),
                ),
              );
            },
            itemCount:
                _lightingStore != null ? _iStores.length + 1 : _iStores.length,
          ),
        ),
      );
    });
  }

  _onDrag(DragEndDetails details) {
    if (!userSetting.swipeChangeArtwork) return;
    final pixelsPerSecond = details.velocity.pixelsPerSecond;
    if (pixelsPerSecond.dy.abs() > pixelsPerSecond.dx.abs()) return;
    if (pixelsPerSecond.dx.abs() > screenWidth) {
      int result = nowPosition;
      if (pixelsPerSecond.dx < 0)
        result++;
      else
        result--;
      if (result >= _iStores.length) result = _iStores.length - 1;
      if (result < 0) result = 0;
      final Duration pageDuration = AppMotion.resolve(
        context,
        AppMotion.short4,
      );
      if (pageDuration == Duration.zero) {
        _pageController.jumpToPage(result);
      } else {
        _pageController.animateToPage(
          result,
          duration: pageDuration,
          curve: AppMotion.emphasizedDecelerate,
        );
      }
      setState(() {
        nowPosition = result;
      });
    }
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
    if (_lightingStore.nextUrl == null || _lightingStore.nextUrl!.isEmpty) {
      return;
    }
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
    if (_lightingStore.nextUrl == null || _lightingStore.nextUrl!.isEmpty) {
      return Scaffold(
        appBar: AppBar(),
        body: AppEmptyState(
          icon: Icons.collections_outlined,
          title: I18n.of(context).no_more,
        ),
      );
    }
    if (loadResult == false) {
      return Scaffold(
        appBar: AppBar(),
        body: AppErrorState(
          title: I18n.of(context).loading_failed_retry_message,
          retryLabel: I18n.of(context).retry,
          onRetry: () {
            _maybeFetch(false);
          },
        ),
      );
    }
    return const Scaffold(
      body: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }
}
