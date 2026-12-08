import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/null_hero.dart';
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
import 'package:pixez/page/picture/user_follow_button.dart';
import 'package:pixez/page/search/result_page.dart';
import 'package:pixez/page/series/illust_series_page.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:pixez_text_processing/pixez_text_processing.dart';
import 'package:share_plus/share_plus.dart';

class IllustDetailContent extends StatefulWidget {
  final Illusts illusts;
  final UserStore? userStore;
  final IllustStore? illustStore;
  final VoidCallback loadAbout;
  const IllustDetailContent({
    super.key,
    required this.illusts,
    this.userStore,
    this.illustStore,
    required this.loadAbout,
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
    if (widget.illusts.caption.isNotEmpty &&
        widget.illusts.caption != oldWidget.illusts.caption) {
      setState(() {
        _illusts = widget.illusts;
      });
    }
  }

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
    final metaStyle = textTheme.labelMedium?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(
        tokens.spacingLg,
        tokens.spacingMd,
        tokens.spacingLg,
        tokens.spacingSm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SelectionArea(
            child: Text(
              data.title,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (data.series != null) ...[
            SizedBox(height: tokens.spacingXs),
            InkWell(
              borderRadius: BorderRadius.circular(tokens.radiusSm),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => IllustSeriesPage(id: data.series!.id),
                  ),
                );
              },
              child: Text(
                data.series?.title ?? '',
                style: textTheme.labelLarge?.copyWith(
                  color: colorScheme.primary,
                ),
              ),
            ),
          ],
          SizedBox(height: tokens.spacingSm),
          Wrap(
            spacing: tokens.spacingMd,
            runSpacing: tokens.spacingXs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.visibility_outlined,
                    color: colorScheme.onSurfaceVariant,
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(data.totalView.toString(), style: metaStyle),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.favorite_outline,
                    color: colorScheme.onSurfaceVariant,
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text("${data.totalBookmarks}", style: metaStyle),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.schedule_outlined,
                    color: colorScheme.onSurfaceVariant,
                    size: 14,
                  ),
                  const SizedBox(width: 4),
                  Text(data.createDate.toShortTime(), style: metaStyle),
                ],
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
                  Text(I18n.of(context).illust_id, style: metaStyle),
                  const SizedBox(width: 4),
                  colorText(data.id.toString(), context),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(I18n.of(context).pixel, style: metaStyle),
                  const SizedBox(width: 4),
                  colorText("${data.width}x${data.height}", context),
                ],
              ),
            ],
          ),
        ],
      ),
    );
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
    final hasTranslation =
        f.translatedName != null && f.translatedName!.isNotEmpty;

    return GestureDetector(
      onLongPress: () async {
        HapticUtil.heavy();
        await _longPressTag(context, f);
      },
      child: ActionChip(
        visualDensity: VisualDensity.compact,
        backgroundColor: hasTranslation
            ? colorScheme.secondaryContainer
            : colorScheme.surfaceContainerHigh,
        side: BorderSide.none,
        label: Text(
          hasTranslation ? '#${f.name} ${f.translatedName}' : '#${f.name}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: textTheme.labelMedium?.copyWith(
            color: hasTranslation
                ? colorScheme.onSecondaryContainer
                : colorScheme.onSurface,
          ),
        ),
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) {
                return ResultPage(
                  word: f.name,
                  translatedName: f.translatedName ?? "",
                );
              },
            ),
          );
        },
      ),
    );
  }

  Future<void> _push2UserPage(BuildContext context, Illusts illust) async {
    await Leader.push(
        context,
        UsersPage(
          id: illust.user.id,
          userStore: userStore,
          heroTag: this.hashCode.toString(),
        ));
    widget.illustStore?.illusts!.user.isFollowed = userStore!.isFollow;
  }

  Widget _buildNameAvatar(BuildContext context, Illusts illust) {
    if (userStore == null)
      userStore = UserStore(illust.user.id, null, illust.user);
    return Observer(builder: (_) {
      return InkWell(
        onTap: () async {
          await _push2UserPage(context, illust);
        },
        child: Row(
          mainAxisAlignment: MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Padding(
                child: NullHero(
                  tag: illust.user.profileImageUrls.medium +
                      this.hashCode.toString(),
                  child: PainterAvatar(
                    url: illust.user.profileImageUrls.medium,
                    id: illust.user.id,
                    size: Size(32, 32),
                    onTap: () async {
                      await Leader.push(
                          context,
                          UsersPage(
                            id: illust.user.id,
                            userStore: userStore,
                            heroTag: this.hashCode.toString(),
                          ));
                      widget.illustStore?.illusts!.user.isFollowed =
                          userStore!.isFollow;
                    },
                  ),
                ),
                padding: EdgeInsets.only(left: 16.0)),
            Expanded(
              child: Padding(
                padding: EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: <Widget>[
                    NullHero(
                      tag: illust.user.name + this.hashCode.toString(),
                      child: SelectionArea(
                        child: GestureDetector(
                          onTap: () {
                            _push2UserPage(context, illust);
                          },
                          child: Text(
                            illust.user.name,
                            style: TextStyle(
                                fontSize: 14,
                                color: Theme.of(context)
                                    .textTheme
                                    .bodySmall!
                                    .color),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            UserFollowButton(
              id: illust.user.id,
              followed: userStore?.isFollow ?? illust.user.isFollowed ?? false,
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
            SizedBox(
              width: 12,
            )
          ],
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
