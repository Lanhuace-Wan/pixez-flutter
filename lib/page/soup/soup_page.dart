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

import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/external_url_launcher.dart';
import 'package:pixez/er/pixivision_uri.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/amwork.dart';
import 'package:pixez/models/spotlight_response.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/soup/soup_store.dart';

class SoupPage extends StatefulWidget {
  final String url;
  final SpotlightArticle? spotlight;
  final String? heroTag;
  final SoupStore? store;

  SoupPage({
    Key? key,
    required this.url,
    required this.spotlight,
    this.heroTag,
    this.store,
  }) : super(key: key);

  @override
  _SoupPageState createState() => _SoupPageState();
}

class _SoupPageState extends State<SoupPage> {
  late final SoupStore _soupStore;

  @override
  void initState() {
    super.initState();
    _soupStore = widget.store ?? SoupStore();
    _soupStore.fetch(widget.url);
  }

  int? _parseTrailingId(String? link) {
    if (link == null || link.isEmpty) return null;
    final segments = Uri.tryParse(link)?.pathSegments;
    if (segments == null || segments.isEmpty) return null;
    for (var i = segments.length - 1; i >= 0; i--) {
      final parsed = int.tryParse(segments[i]);
      if (parsed != null) return parsed;
    }
    return null;
  }

  Future<void> _openExternalArticle() async {
    final rawTarget = widget.spotlight?.articleUrl ?? widget.url;
    final normalizedTarget = normalizePixivisionUrl(rawTarget) ?? rawTarget;
    await launchExternalUrl(normalizedTarget);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = I18n.of(context);
    return Scaffold(
      body: Observer(builder: (context) {
        return NestedScrollView(
          body: buildBlocProvider(),
          headerSliverBuilder: (BuildContext context, bool innerBoxIsScrolled) {
            return [
              if (widget.spotlight != null)
                SliverAppBar(
                  pinned: true,
                  expandedHeight: 200.0,
                  flexibleSpace: FlexibleSpaceBar(
                    centerTitle: true,
                    title: Text(
                      widget.spotlight!.pureTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        NullHero(
                          tag: widget.heroTag,
                          child: PixivImage(
                            widget.spotlight!.thumbnail,
                            fit: BoxFit.cover,
                            height: 200,
                          ),
                        ),
                        Positioned.fill(
                          child: IgnorePointer(
                            child: DecoratedBox(
                              key: const Key('soup_header_scrim'),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: [
                                    colorScheme.scrim.withValues(alpha: 0.72),
                                    colorScheme.scrim.withValues(alpha: 0.28),
                                    Colors.transparent,
                                  ],
                                  stops: const [0.0, 0.45, 1.0],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  actions: <Widget>[
                    PixEzIconButton(
                      icon: const Icon(Icons.open_in_new),
                      semanticLabel: l10n.link,
                      onPressed: _openExternalArticle,
                    ),
                  ],
                )
              else
                SliverAppBar(
                  pinned: true,
                  title: Text(
                    l10n.spotlight,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  actions: <Widget>[
                    PixEzIconButton(
                      icon: const Icon(Icons.open_in_new),
                      semanticLabel: l10n.link,
                      onPressed: _openExternalArticle,
                    ),
                  ],
                ),
            ];
          },
        );
      }),
    );
  }

  Widget buildBlocProvider() {
    if (_soupStore.amWorks.isEmpty) {
      if (_soupStore.isLoading) {
        return const AppLoadingView();
      }
      if (_soupStore.error != null) {
        return AppErrorView(
          rawError: _soupStore.error,
          onRetry: () => _soupStore.fetch(widget.url),
        );
      }
      return AppEmptyView(
        title: I18n.of(context).state_empty_title,
        message: I18n.of(context).state_empty_message,
        actionLabel: I18n.of(context).retry,
        onAction: () => _soupStore.fetch(widget.url),
      );
    }
    return ListView.builder(
      itemBuilder: (BuildContext context, int index) {
        return Builder(builder: (context) {
          if (index == 0) {
            if (_soupStore.description == null ||
                _soupStore.description!.isEmpty) {
              return const SizedBox(height: 1);
            }
            return Card(
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(_soupStore.description ?? ''),
              ),
            );
          }
          AmWork amWork = _soupStore.amWorks[index - 1];
          final userId = _parseTrailingId(amWork.userLink);
          return Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () {
                final id = _parseTrailingId(amWork.arworkLink);
                if (id == null) return;
                Navigator.of(context, rootNavigator: true)
                    .push(MaterialPageRoute(builder: (BuildContext context) {
                  return IllustLightingPage(
                    id: id,
                    store: IllustStore(id, null),
                  );
                }));
              },
              child: Column(
                children: <Widget>[
                  ListTile(
                    leading: userId != null && amWork.userImage != null
                        ? PainterAvatar(
                            url: amWork.userImage!,
                            id: userId,
                            size: const Size(40, 40),
                          )
                        : const CircleAvatar(
                            child: Icon(Icons.person_outline),
                          ),
                    title: Text(amWork.title ?? ''),
                    subtitle: Text(amWork.user ?? ''),
                  ),
                  if (amWork.showImage != null) PixivImage(amWork.showImage!),
                ],
              ),
            ),
          );
        });
      },
      itemCount: _soupStore.amWorks.length + 1,
    );
  }
}
