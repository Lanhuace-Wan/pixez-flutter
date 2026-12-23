import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/selectable_html.dart';
import 'package:pixez/component/selection_horizontal_scroll.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_tag.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/comment/comment_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/tag_for_illust_page.dart';
import 'package:pixez/page/picture/user_follow_button.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/series/illust_series_page.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:pixez_text_processing/pixez_text_processing.dart';
import 'package:share_plus/share_plus.dart';

class IllustDetailContent extends StatefulWidget {
  final Illusts illusts;
  final UserStore? userStore;
  final IllustStore? illustStore;
  final VoidCallback loadAbout;
  final VoidCallback? onSaveTap;
  final VoidCallback? onSaveLongPress;
  final VoidCallback? onBookmarkTagTap;

  const IllustDetailContent({
    super.key,
    required this.illusts,
    this.userStore,
    this.illustStore,
    required this.loadAbout,
    this.onSaveTap,
    this.onSaveLongPress,
    this.onBookmarkTagTap,
  });

  @override
  State<IllustDetailContent> createState() => _IllustDetailContentState();
}

class _IllustDetailContentState extends State<IllustDetailContent> {
  late Illusts _illusts;

  late UserStore? userStore;
  late FocusNode _focusNode;
  late IllustStore? _illustStore;
  String _selectedText = "";

  @override
  void initState() {
    _focusNode = FocusNode();
    _illusts = widget.illusts;
    _illustStore = widget.illustStore;
    userStore = widget.userStore;
    super.initState();
    supportTranslateCheck();
    widget.loadAbout();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant IllustDetailContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.illusts.id != oldWidget.illusts.id ||
        (widget.illusts.caption.isNotEmpty &&
            widget.illusts.caption != oldWidget.illusts.caption)) {
      setState(() {
        _illusts = widget.illusts;
        _illustStore = widget.illustStore;
        userStore = widget.userStore;
      });
    }
  }

  String _authorAvatarHeroTag(int userId) =>
      'user_avatar_${userId}_detail_${identityHashCode(this)}';

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Observer(builder: (_) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildInfoArea(context, _illusts),
          _buildNameAvatar(context, _illusts),
          _buildQuickActionStrip(context, _illusts),
          _buildTagArea(context, _illusts),
          _buildCaptionArea(_illusts),
          Divider(height: 1, color: colorScheme.outlineVariant),
          _buildCommentTextArea(context, _illusts),
          Divider(height: 1, color: colorScheme.outlineVariant),
          AppSectionHeader(
            title: I18n.of(context).about_picture,
          ),
        ],
      );
    });
  }

  Widget _buildInfoArea(BuildContext context, Illusts data) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final bool isEInk = userSetting.isEInkMode;
    final metaStyle = textTheme.labelMedium?.copyWith(
      color: colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    Widget statPill(IconData icon, String label, {Color? accentColor}) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: accentColor ?? colorScheme.onSurfaceVariant,
            size: 15,
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: accentColor != null
                ? metaStyle?.copyWith(
                    color: accentColor,
                    fontWeight: FontWeight.w600,
                  )
                : metaStyle,
          ),
        ],
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg,
        tokens.spacingMd,
        tokens.spacingLg,
        tokens.spacingSm,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          border: isEInk
              ? Border.all(color: colorScheme.outlineVariant, width: 1)
              : null,
        ),
        child: Padding(
          padding: EdgeInsets.all(tokens.spacingMd),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (data.series != null &&
                  (data.series?.title?.isNotEmpty ?? false)) ...[
                Material(
                  color: isEInk
                      ? colorScheme.surfaceContainer
                      : colorScheme.secondaryContainer.withValues(alpha: 0.72),
                  shape: StadiumBorder(
                    side: isEInk
                        ? BorderSide(color: colorScheme.outline, width: 1)
                        : BorderSide.none,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      HapticUtil.selectionClick();
                      Leader.push(
                        context,
                        IllustSeriesPage(id: data.series!.id),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.collections_bookmark_outlined,
                            size: 14,
                            color: isEInk
                                ? colorScheme.onSurface
                                : colorScheme.onSecondaryContainer,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              data.series?.title ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: isEInk
                                    ? colorScheme.onSurface
                                    : colorScheme.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.chevron_right,
                            size: 15,
                            color: isEInk
                                ? colorScheme.onSurface
                                : colorScheme.onSecondaryContainer,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(height: tokens.spacingSm),
              ],
              SelectionArea(
                child: Text(
                  data.title,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.28,
                  ),
                ),
              ),
              SizedBox(height: tokens.spacingSm),
              Wrap(
                spacing: tokens.spacingMd,
                runSpacing: tokens.spacingXs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  statPill(Icons.visibility_outlined, '${data.totalView}'),
                  statPill(Icons.favorite_outline, '${data.totalBookmarks}'),
                  if (data.pageCount > 1)
                    statPill(
                      Icons.photo_library_outlined,
                      '${data.pageCount}P',
                      accentColor: colorScheme.primary,
                    ),
                  statPill(
                    Icons.schedule_outlined,
                    data.createDate.toShortTime(),
                  ),
                ],
              ),
              SizedBox(height: tokens.spacingXs),
              Wrap(
                spacing: tokens.spacingMd,
                runSpacing: tokens.spacingXs,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.tag,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 3),
                      Text(I18n.of(context).illust_id, style: metaStyle),
                      const SizedBox(width: 4),
                      colorText(data.id.toString(), context),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.aspect_ratio_outlined,
                        size: 14,
                        color: colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(I18n.of(context).pixel, style: metaStyle),
                      const SizedBox(width: 4),
                      colorText('${data.width}×${data.height}', context),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickActionStrip(BuildContext context, Illusts data) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final l10n = I18n.of(context);
    final bool isEInk = userSetting.isEInkMode;

    Widget buildActionPill({
      required IconData icon,
      required String label,
      required VoidCallback onTap,
      VoidCallback? onLongPress,
      bool emphasized = false,
    }) {
      final Color bg = isEInk
          ? (emphasized
                ? colorScheme.secondaryContainer
                : colorScheme.surfaceContainerLow)
          : (emphasized
                ? colorScheme.secondaryContainer
                : colorScheme.surfaceContainerLow);
      final Color fg = emphasized
          ? colorScheme.onSecondaryContainer
          : colorScheme.onSurface;
      return Material(
        color: bg,
        shape: StadiumBorder(
          side: BorderSide(
            color: isEInk
                ? colorScheme.outline
                : (emphasized
                      ? Colors.transparent
                      : colorScheme.outlineVariant.withValues(alpha: 0.65)),
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 18, color: fg),
                  const SizedBox(width: 6),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge?.copyWith(
                      color: fg,
                      fontWeight: emphasized
                          ? FontWeight.w600
                          : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final String saveLabel = data.pageCount > 1
        ? '${l10n.save} (${data.pageCount})'
        : l10n.save;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg,
        tokens.spacingXs,
        tokens.spacingLg,
        tokens.spacingXs,
      ),
      child: Wrap(
        spacing: tokens.spacingSm,
        runSpacing: tokens.spacingSm,
        children: [
          if (data.type != 'ugoira')
            buildActionPill(
              icon: Icons.file_download_outlined,
              label: saveLabel,
              emphasized: true,
              onTap: () {
                HapticUtil.light();
                if (widget.onSaveTap != null) {
                  widget.onSaveTap!();
                } else {
                  saveStore.saveImage(data);
                }
              },
              onLongPress: widget.onSaveLongPress,
            ),
          buildActionPill(
            icon: Icons.bookmark_add_outlined,
            label: l10n.bookmark_tag,
            onTap: () {
              if (widget.onBookmarkTagTap != null) {
                widget.onBookmarkTagTap!();
              } else {
                _openStandaloneBookmarkTags(context, data);
              }
            },
          ),
          Builder(
            builder: (shareBtnContext) {
              return buildActionPill(
                icon: Icons.share_outlined,
                label: l10n.share,
                onTap: () {
                  HapticUtil.selectionClick();
                  final box = shareBtnContext.findRenderObject() as RenderBox?;
                  final shareOrigin = box != null
                      ? box.localToGlobal(Offset.zero) & box.size
                      : null;
                  SharePlus.instance.share(
                    ShareParams(
                      text: 'https://www.pixiv.net/artworks/${data.id}',
                      sharePositionOrigin: shareOrigin,
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _openStandaloneBookmarkTags(
    BuildContext context,
    Illusts data,
  ) async {
    HapticUtil.heavy();
    final result = await Leader.pushWithScaffold(
      context,
      TagForIllustPage(id: data.id),
    );
    if (result is Map && _illustStore != null) {
      final String restrict = (result['restrict'] as String?) ?? 'public';
      final List<String>? tags = result['tags'] as List<String>?;
      await _illustStore!.star(restrict: restrict, tags: tags, force: true);
    }
  }

  Widget colorText(String text, BuildContext context) {
    return SelectionArea(
      child: Text(
        text,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: Theme.of(context).colorScheme.primary,
        ),
      ),
    );
  }

  Padding _buildTagArea(BuildContext context, Illusts data) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg,
        tokens.spacingSm,
        tokens.spacingLg,
        tokens.spacingSm,
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: tokens.spacingSm,
        runSpacing: tokens.spacingXs,
        children: [
          if (data.illustAIType == 2)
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
          for (var f in data.tags) buildRow(context, f),
        ],
      ),
    );
  }

  Widget _buildCaptionArea(Illusts data) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final caption = data.caption.isEmpty
        ? _illustStore?.illusts?.caption ?? ""
        : data.caption;
    if (caption.isEmpty && _illustStore?.captionFetchError == true) {
      return Center(
        child: IconButton(
          onPressed: () {
            _illustStore?.fetch();
          },
          icon: const Icon(Icons.refresh),
        ),
      );
    }
    if (caption.isEmpty && _illustStore?.captionFetching == true) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(16.0),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (caption.isEmpty) {
      return SizedBox(height: tokens.spacingXs);
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg,
        tokens.spacingXs,
        tokens.spacingLg,
        tokens.spacingMd,
      ),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(tokens.radiusMd),
        ),
        padding: EdgeInsets.all(tokens.spacingMd),
        child: SelectionArea(
          focusNode: _focusNode,
          onSelectionChanged: (value) {
            _selectedText = value?.plainText ?? "";
          },
          contextMenuBuilder: (context, selectableRegionState) {
            return _buildSelectionMenu(selectableRegionState, context);
          },
          child: SelectionHorizontalScroll(
            child: SelectableHtml(
              data: caption.isEmpty ? "~" : caption,
            ),
          ),
        ),
      ),
    );
  }

  bool supportTranslate = false;

  AdaptiveTextSelectionToolbar _buildSelectionMenu(
      SelectableRegionState editableTextState, BuildContext context) {
    final List<ContextMenuButtonItem> buttonItems =
        editableTextState.contextMenuButtonItems;
    if (supportTranslate) {
      buttonItems.insert(
        buttonItems.length,
        ContextMenuButtonItem(
          label: I18n.of(context).translate,
          onPressed: () async {
            final selectionText = _selectedText;
            if (Platform.isIOS) {
              final box = context.findRenderObject() as RenderBox?;
              final pos = box != null
                  ? box.localToGlobal(Offset.zero) & box.size
                  : null;
              SharePlus.instance.share(
                  ShareParams(text: selectionText, sharePositionOrigin: pos));
              return;
            }
            await SupportorPlugin.start(selectionText);
            ContextMenuController.removeAny();
          },
        ),
      );
    }
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: editableTextState.contextMenuAnchors,
      buttonItems: buttonItems,
    );
  }

  Widget _buildCommentTextArea(BuildContext context, Illusts data) {
    final colorScheme = Theme.of(context).colorScheme;
    return ListTile(
      leading: Icon(
        Icons.comment_outlined,
        color: colorScheme.primary,
      ),
      title: Text(
        '${I18n.of(context).view_comment}${data.commentCountText}',
        style: Theme.of(context).textTheme.titleSmall,
      ),
      trailing: Icon(
        Icons.chevron_right,
        color: colorScheme.onSurfaceVariant,
      ),
      onTap: () {
        Leader.push(context, CommentPage(id: data.id));
      },
    );
  }

  Future _longPressTag(BuildContext context, Tags f) async {
    final String titleText =
        (f.translatedName != null && f.translatedName!.isNotEmpty)
            ? '${f.name}\n${f.translatedName}'
            : f.name;
    final choice = await showAppChoiceDialog<int>(
      context: context,
      title: titleText,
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
        AppChoiceOption<int>(
          value: 2,
          label: I18n.of(context).copy,
          icon: Icons.copy_outlined,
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
      case 2:
        HapticUtil.light();
        await Clipboard.setData(ClipboardData(text: f.name));
        if (context.mounted) {
          AppFeedback.showMessage(
            I18n.of(context).copied_to_clipboard,
            context: context,
          );
        }
        break;
    }
  }

  Widget buildRow(BuildContext context, Tags f) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final bool isEInk = userSetting.isEInkMode;
    final bool hasTranslation =
        f.translatedName != null && f.translatedName!.isNotEmpty;

    final Color bg = isEInk
        ? colorScheme.surfaceContainerLow
        : (hasTranslation
              ? colorScheme.secondaryContainer.withValues(alpha: 0.65)
              : colorScheme.surfaceContainerLow);
    final Color primaryLabelColor = isEInk
        ? colorScheme.onSurface
        : (hasTranslation
              ? colorScheme.onSecondaryContainer
              : colorScheme.onSurface);
    final Color translatedColor = isEInk
        ? colorScheme.onSurfaceVariant
        : colorScheme.onSurfaceVariant;

    return GestureDetector(
      onLongPress: () async {
        HapticUtil.heavy();
        await _longPressTag(context, f);
      },
      child: ActionChip(
        visualDensity: VisualDensity.compact,
        shape: const StadiumBorder(),
        backgroundColor: bg,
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
                  color: primaryLabelColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (hasTranslation)
                TextSpan(
                  text: '  ${f.translatedName}',
                  style: textTheme.labelSmall?.copyWith(
                    color: translatedColor,
                    fontWeight: FontWeight.w400,
                  ),
                ),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        onPressed: () {
          HapticUtil.selectionClick();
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

  Future<void> _push2UserPage(BuildContext context, Illusts illust) async {
    final String heroTag = _authorAvatarHeroTag(illust.user.id);
    await Leader.pushSharedElement(
      context,
      UsersPage(
        id: illust.user.id,
        userStore: userStore,
        heroTag: heroTag,
      ),
    );
    if (userStore != null) {
      widget.illustStore?.illusts?.user.isFollowed = userStore!.isFollow;
    }
  }

  Widget _buildNameAvatar(BuildContext context, Illusts illust) {
    userStore ??= UserStore(illust.user.id, null, illust.user);
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final String avatarTag = _authorAvatarHeroTag(illust.user.id);
    return Observer(builder: (_) {
      return Padding(
        padding: EdgeInsets.symmetric(
          horizontal: tokens.spacingMd,
          vertical: tokens.spacingXs,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(tokens.radiusLg),
          onTap: () async {
            await _push2UserPage(context, illust);
          },
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: tokens.spacingXs,
              vertical: tokens.spacingXs,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                Md3SharedElement(
                  tag: avatarTag,
                  closedRadius: 20.0,
                  openRadius: 40.0,
                  child: PainterAvatar(
                    url: illust.user.profileImageUrls.medium,
                    id: illust.user.id,
                    size: const Size(40, 40),
                    onTap: () async {
                      await _push2UserPage(context, illust);
                    },
                  ),
                ),
                SizedBox(width: tokens.spacingMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SelectionArea(
                        child: GestureDetector(
                          onTap: () {
                            _push2UserPage(context, illust);
                          },
                          child: Text(
                            illust.user.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                      if (illust.user.account.isNotEmpty)
                        Text(
                          '@${illust.user.account}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.labelSmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(width: tokens.spacingSm),
                UserFollowButton(
                  id: illust.user.id,
                  followed:
                      userStore?.isFollow ?? illust.user.isFollowed ?? false,
                  onPressed: () async {
                    await userStore?.follow();
                    if (userStore?.isFollow != null) {
                      widget.illustStore?.illusts?.user.isFollowed =
                          userStore?.isFollow;
                    }
                  },
                  onConfirm: (follow, restrict) {
                    userStore?.followWithRestrict(follow, restrict);
                    if (userStore?.isFollow != null) {
                      widget.illustStore?.illusts?.user.isFollowed =
                          userStore?.isFollow;
                    }
                  },
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Future<void> supportTranslateCheck() async {
    if (!Platform.isAndroid) return;
    bool results = await SupportorPlugin.processText();
    if (mounted) {
      setState(() {
        supportTranslate = results;
      });
    }
  }
}
