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
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/selectable_html.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/comment/comment_page.dart';
import 'package:pixez/page/picture/illust_detail_store.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/utils/haptic_util.dart';

class GestureMe extends GestureRecognizer {
  @override
  void acceptGesture(int pointer) {}

  @override
  String get debugDescription => throw UnimplementedError();

  @override
  void rejectGesture(int pointer) {}
}

class IllustDetailBody extends StatelessWidget {
  final Illusts illust;

  IllustDetailBody({Key? key, required this.illust}) : super(key: key);

  Widget colorText(String text, BuildContext context) => Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      );

  Widget _buildNameAvatar(
      BuildContext context, Illusts illust, IllustDetailStore _store) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: GestureDetector(
            onLongPress: () {
              _store.followUser();
            },
            child: SizedBox(
              height: 64,
              width: 64,
              child: Stack(
                children: <Widget>[
                  Center(
                    child: Container(
                      height: 64,
                      width: 64,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _store.isFollow
                              ? colorScheme.primary
                              : colorScheme.outlineVariant,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
                  Center(
                    child: Builder(
                      builder: (avatarContext) {
                        final String avatarTag =
                            'user_avatar_${illust.user.id}_body_${identityHashCode(this)}';
                        return Md3SharedElement(
                          tag: avatarTag,
                          closedRadius: 30.0,
                          openRadius: 40.0,
                          child: PainterAvatar(
                            url: illust.user.profileImageUrls.medium,
                            id: illust.user.id,
                            onTap: () {
                              Leader.pushSharedElement(
                                avatarContext,
                                UsersPage(
                                  id: illust.user.id,
                                  heroTag: avatarTag,
                                ),
                              );
                            },
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.start,
              children: <Widget>[
                Text(
                  illust.title,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4.0),
                Text(
                  illust.user.name,
                  style: textTheme.bodyMedium,
                ),
                Text(
                  toShortTime(illust.createDate),
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String toShortTime(String dateString) {
    try {
      var formatter = DateFormat('yyyy-MM-dd HH:mm:ss');
      return formatter.format(DateTime.parse(dateString));
    } catch (e) {
      return dateString;
    }
  }

  @override
  Widget build(BuildContext context) {
    final IllustDetailStore _store = IllustDetailStore(illust);
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Observer(builder: (context) {
      return Column(
        mainAxisAlignment: MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildNameAvatar(context, illust, _store),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: tokens.spacingLg,
              vertical: tokens.spacingSm,
            ),
            child: Column(
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      I18n.of(context).illust_id,
                      style: textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(width: tokens.spacingSm),
                    colorText(illust.id.toString(), context),
                    SizedBox(width: tokens.spacingLg),
                    Text(
                      I18n.of(context).pixel,
                      style: textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(width: tokens.spacingSm),
                    colorText("${illust.width}x${illust.height}", context),
                  ],
                ),
                SizedBox(height: tokens.spacingXs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      I18n.of(context).total_view,
                      style: textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(width: tokens.spacingSm),
                    colorText(illust.totalView.toString(), context),
                    SizedBox(width: tokens.spacingLg),
                    Text(
                      I18n.of(context).total_bookmark,
                      style: textTheme.labelMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    SizedBox(width: tokens.spacingSm),
                    colorText("${illust.totalBookmarks}", context),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: tokens.spacingLg,
              vertical: tokens.spacingSm,
            ),
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: tokens.spacingSm,
              runSpacing: tokens.spacingXs,
              children: [
                if (illust.illustAIType == 2)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: userSetting.isEInkMode
                        ? colorScheme.surfaceContainerLow
                        : tokens.aiBadge.withValues(alpha: 0.16),
                    side: userSetting.isEInkMode
                        ? BorderSide(color: colorScheme.outline, width: 1)
                        : BorderSide.none,
                    label: Text(
                      I18n.of(context).ai_generated,
                      style: textTheme.labelSmall?.copyWith(
                        color: userSetting.isEInkMode
                            ? colorScheme.onSurface
                            : tokens.aiBadge,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                for (var f in illust.tags) buildRow(context, f),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: tokens.spacingLg,
              vertical: tokens.spacingXs,
            ),
            child: Card(
              elevation: 0,
              color: colorScheme.surfaceContainerLow,
              margin: EdgeInsets.zero,
              child: Padding(
                padding: EdgeInsets.all(tokens.spacingMd),
                child: SelectableHtml(
                  data: illust.caption.isEmpty ? "~" : illust.caption,
                ),
              ),
            ),
          ),
          SizedBox(height: tokens.spacingSm),
          Divider(height: 1, color: colorScheme.outlineVariant),
          Padding(
            padding: EdgeInsets.all(tokens.spacingMd),
            child: TextButton.icon(
              icon: const Icon(Icons.comment_outlined, size: 18),
              label: Text(I18n.of(context).view_comment),
              onPressed: () {
                Leader.push(
                  context,
                  CommentPage(id: illust.id),
                );
              },
            ),
          ),
        ],
      );
    });
  }

  Widget buildRow(BuildContext context, Tags f) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final bool isEInk = userSetting.isEInkMode;
    final bool hasTranslation =
        f.translatedName != null && f.translatedName!.isNotEmpty;
    return GestureDetector(
      onLongPress: () async {
        HapticUtil.heavy();
        await _longPressTag(context, f);
      },
      child: ActionChip(
        visualDensity: VisualDensity.compact,
        shape: const StadiumBorder(),
        backgroundColor: isEInk
            ? colorScheme.surfaceContainerLow
            : (hasTranslation
                  ? colorScheme.secondaryContainer.withValues(alpha: 0.65)
                  : colorScheme.surfaceContainerLow),
        side: isEInk
            ? BorderSide(color: colorScheme.outline, width: 1)
            : BorderSide(
                color: hasTranslation
                    ? colorScheme.secondary.withValues(alpha: 0.18)
                    : colorScheme.outlineVariant.withValues(alpha: 0.6),
                width: 1,
              ),
        label: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '#${f.name}',
                style: textTheme.labelMedium?.copyWith(
                  color: isEInk
                      ? colorScheme.onSurface
                      : (hasTranslation
                            ? colorScheme.onSecondaryContainer
                            : colorScheme.onSurface),
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (hasTranslation)
                TextSpan(
                  text: '  ${f.translatedName}',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w400,
                  ),
                ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        onPressed: () {
          Leader.push(
            context,
            ResultPage(
              word: f.name,
              translatedName: f.translatedName ?? "",
            ),
          );
        },
      ),
    );
  }

  Future _longPressTag(BuildContext context, Tags f) async {
    final choice = await showAppChoiceDialog<int>(
      context: context,
      title: f.name,
      options: [
        AppChoiceOption<int>(
          value: 0,
          label: I18n.of(context).ban,
          icon: Icons.block_outlined,
          isDestructive: true,
        ),
        AppChoiceOption<int>(
          value: 1,
          label: I18n.of(context).bookmark,
          icon: Icons.bookmark_add_outlined,
        ),
      ],
      cancelLabel: I18n.of(context).cancel,
    );
    switch (choice) {
      case 0:
        muteStore.insertBanTag(
          BanTagPersist(
            name: f.name,
            translateName: f.translatedName ?? "",
          ),
        );
        break;
      case 1:
        bookTagStore.bookTag(f.name);
        break;
    }
  }
}
