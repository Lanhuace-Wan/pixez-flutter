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
import 'package:pixez/component/null_hero.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/models/amwork.dart';
import 'package:pixez/models/spotlight_response.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/soup/soup_store.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:waterfall_flow/waterfall_flow.dart';

class SoupPage extends StatefulWidget {
  final String url;
  final SpotlightArticle? spotlight;
  final String? heroTag;

  SoupPage({Key? key, required this.url, required this.spotlight, this.heroTag})
      : super(key: key);

  @override
  _SoupPageState createState() => _SoupPageState();
}

class _SoupPageState extends State<SoupPage> {
  final SoupStore _soupStore = SoupStore();

  @override
  void initState() {
    _soupStore.fetch(widget.url);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final double viewportHeight = MediaQuery.maybeSizeOf(context)?.height ?? 800;
    final double bannerHeight = (viewportHeight * 0.32).clamp(150.0, 220.0);

    return Scaffold(
      body: Observer(builder: (context) {
        return NestedScrollView(
          body: buildBlocProvider(context),
          headerSliverBuilder: (BuildContext context, bool innerBoxIsScrolled) {
            return [
              if (widget.spotlight != null)
                SliverAppBar(
                  pinned: true,
                  expandedHeight: bannerHeight,
                  flexibleSpace: FlexibleSpaceBar(
                    centerTitle: true,
                    title: Text(
                      widget.spotlight!.pureTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    background: NullHero(
                      tag: widget.heroTag,
                      child: PixivImage(
                        widget.spotlight!.thumbnail,
                        fit: BoxFit.cover,
                        width: double.infinity,
                        height: bannerHeight,
                      ),
                    ),
                  ),
                  actions: <Widget>[
                    IconButton(
                      icon: const Icon(Icons.share),
                      onPressed: () async {
                        var url = widget.spotlight!.articleUrl;
                        await launchUrlString(url);
                      },
                    )
                  ],
                )
              else
                SliverAppBar()
            ];
          },
        );
      }),
    );
  }

  Widget buildBlocProvider(BuildContext context) {
    if (_soupStore.amWorks.isEmpty) return Container();
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final hasDescription =
        _soupStore.description != null && _soupStore.description!.isNotEmpty;

    return LayoutBuilder(
      builder: (context, constraints) {
        final int crossAxisCount = constraints.maxWidth < 600.0
            ? 1
            : AppFoldableSpec.waterfallCrossAxisCount(
                constraints.maxWidth,
                adapt: true,
                adaptWidth: 300,
                minColumns: 2,
                maxColumns: 4,
              );
        return CustomScrollView(
          slivers: [
            if (hasDescription)
              SliverToBoxAdapter(
                child: AppReadableContainer(
                  maxWidth: 720,
                  padding: EdgeInsets.fromLTRB(
                    tokens.spacingMd,
                    tokens.spacingMd,
                    tokens.spacingMd,
                    tokens.spacingXs,
                  ),
                  child: Card(
                    elevation: 0,
                    margin: EdgeInsets.zero,
                    color: colorScheme.surfaceContainerLow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(tokens.radiusMd),
                      side: userSetting.isEInkMode
                          ? BorderSide(
                              color: colorScheme.outlineVariant,
                              width: 1,
                            )
                          : BorderSide.none,
                    ),
                    child: Padding(
                      padding: EdgeInsets.all(tokens.spacingMd),
                      child: Text(_soupStore.description ?? ''),
                    ),
                  ),
                ),
              ),
            SliverPadding(
              padding: EdgeInsets.all(tokens.spacingMd),
              sliver: SliverWaterfallFlow(
                gridDelegate:
                    SliverWaterfallFlowDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: tokens.spacingMd,
                  crossAxisSpacing: tokens.spacingMd,
                ),
                delegate: SliverChildBuilderDelegate(
                  (BuildContext context, int index) {
                    final AmWork amWork = _soupStore.amWorks[index];
                    return Card(
                      elevation: 0,
                      margin: EdgeInsets.zero,
                      color: colorScheme.surfaceContainerLow,
                      clipBehavior: Clip.antiAlias,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(tokens.radiusMd),
                        side: userSetting.isEInkMode
                            ? BorderSide(
                                color: colorScheme.outlineVariant,
                                width: 1,
                              )
                            : BorderSide.none,
                      ),
                      child: InkWell(
                        onTap: () {
                          final segments = Uri.parse(amWork.arworkLink!)
                              .pathSegments;
                          final int id = int.parse(segments[segments.length - 1]);
                          Navigator.of(context, rootNavigator: true).push(
                            MaterialPageRoute(
                              builder: (BuildContext context) {
                                return IllustLightingPage(
                                  id: id,
                                  store: IllustStore(id, null),
                                );
                              },
                            ),
                          );
                        },
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            ListTile(
                              leading: PainterAvatar(
                                url: amWork.userImage!,
                                id: int.parse(
                                  Uri.parse(amWork.userLink!).pathSegments[
                                      Uri.parse(amWork.userLink!)
                                              .pathSegments
                                              .length -
                                          1],
                                ),
                              ),
                              title: Text(
                                amWork.title!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                amWork.user!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            PixivImage(
                              amWork.showImage!,
                              fit: BoxFit.cover,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                  childCount: _soupStore.amWorks.length,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
