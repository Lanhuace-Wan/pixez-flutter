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

import 'dart:io';
import 'dart:math' as math;

import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/comment_emoji_text.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/comment_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/comment/comment_store.dart';
import 'package:pixez/page/report/report_items_page.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez_text_processing/pixez_text_processing.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

enum CommentArtWorkType { ILLUST, NOVEL }

class CommentPage extends StatefulWidget {
  final int id;
  final bool isReplay;
  final int? pId;
  final String? name;
  final CommentArtWorkType type;

  const CommentPage(
      {Key? key,
      required this.id,
      this.isReplay = false,
      this.pId,
      this.name,
      this.type = CommentArtWorkType.ILLUST})
      : super(key: key);

  @override
  _CommentPageState createState() => _CommentPageState();
}

class _CommentPageState extends State<CommentPage> {
  late TextEditingController _editController;
  int? parentCommentId;
  String? parentCommentName;
  late EasyRefreshController easyRefreshController;
  late CommentStore _store;

  List<String> banList = [
    "bb8.news",
    "77k.live",
    "7mm.live",
    "p26w.com",
    "33h.live"
  ];

  late FocusNode _selectionFocusNode;
  late FocusNode _inputFocusNode;
  bool _hasInputText = false;
  bool _isPosting = false;

  @override
  void initState() {
    supportTranslate = SupportorPlugin.supportTranslate;
    _selectionFocusNode = FocusNode();
    _inputFocusNode = FocusNode();
    parentCommentId = widget.isReplay ? widget.pId : null;
    parentCommentName = widget.isReplay ? widget.name : null;
    _editController = TextEditingController();
    _editController.addListener(_handleInputChanged);
    easyRefreshController = EasyRefreshController(
      controlFinishLoad: true,
      controlFinishRefresh: true,
    );
    _store = CommentStore(
      easyRefreshController,
      widget.id,
      widget.pId,
      widget.isReplay,
      widget.type,
    )..fetch();
    super.initState();
    supportTranslateCheck();
  }

  void _handleInputChanged() {
    final bool hasText = _editController.text.trim().isNotEmpty;
    if (hasText != _hasInputText && mounted) {
      setState(() {
        _hasInputText = hasText;
      });
    }
  }

  @override
  void dispose() {
    _editController.removeListener(_handleInputChanged);
    _editController.dispose();
    easyRefreshController.dispose();
    _selectionFocusNode.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  bool _emojiPanelShow = false;

  Widget _buildEmojiPanel(BuildContext context) {
    return SizedBox(
      height: 200,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final double width = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 360.0;
          final int columns = math.max(5, (width / 56.0).floor());
          return GridView.count(
            crossAxisCount: columns,
            children: [
              for (var i in emojisMap.keys)
                Padding(
                  padding: const EdgeInsets.all(4.0),
                  child: InkWell(
                    onTap: () {
                      String key = i;
                      String text = _editController.text;
                      TextSelection textSelection = _editController.selection;
                      if (!textSelection.isValid) {
                        _editController.text = "${_editController.text}${key}";
                        return;
                      }
                      String newText = text.replaceRange(
                          textSelection.start, textSelection.end, key);
                      final emojiLength = key.length;
                      _editController.text = newText;
                      _editController.selection = textSelection.copyWith(
                        baseOffset: textSelection.start + emojiLength,
                        extentOffset: textSelection.start + emojiLength,
                      );
                    },
                    child: Image.asset(
                      'assets/emojis/${emojisMap[i]}',
                      width: 32,
                      height: 32,
                    ),
                  ),
                )
            ],
          );
        },
      ),
    );
  }

  bool commentHateByUser(Comment comment) {
    for (var i in muteStore.banComments) {
      if (i.commentId == comment.id.toString()) {
        return true;
      }
    }
    for (var i in muteStore.banUserIds) {
      if (i.userId == comment.user?.id?.toString()) {
        return true;
      }
    }
    return false;
  }

  bool _isSpamComment(Comment comment) {
    final String raw = comment.comment ?? '';
    return banList.any((spam) => raw.contains(spam));
  }

  String _commentAvatarHeroTag(int userId, int index) =>
      'user_avatar_${userId}_comment_${index}_${identityHashCode(this)}';

  Future<void> _submitComment() async {
    if (_isPosting) return;
    final String txt = _editController.text.trim();
    if (txt.isEmpty) return;

    setState(() {
      _isPosting = true;
    });
    final cancelLoading = AppFeedback.showLoading();
    try {
      if (banList.where((element) => txt.contains(element)).isEmpty) {
        if (widget.type == CommentArtWorkType.ILLUST) {
          await apiClient.postIllustComment(
            widget.id,
            txt,
            parent_comment_id: parentCommentId,
          );
        } else if (widget.type == CommentArtWorkType.NOVEL) {
          await apiClient.postNovelComment(
            widget.id,
            txt,
            parent_comment_id: parentCommentId,
          );
        }
      }
      _editController.clear();
      if (!widget.isReplay && mounted) {
        setState(() {
          parentCommentId = null;
          parentCommentName = null;
          _emojiPanelShow = false;
        });
      }
      _inputFocusNode.unfocus();
      HapticUtil.medium();
      await _store.fetch();
    } catch (e) {
      debugPrint('$e');
    } finally {
      cancelLoading();
      if (mounted) {
        setState(() {
          _isPosting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (_selectionFocusNode.hasFocus) _selectionFocusNode.unfocus();
      },
      child: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final tokens = AppTokens.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final bool isEInk = userSetting.isEInkMode;
    final Duration motionDuration = AppMotion.resolve(
      context,
      AppMotion.short4,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.isReplay && widget.name != null
              ? '${I18n.of(context).view_comment} · ${widget.name}'
              : I18n.of(context).view_comment,
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: AppReadableContainer(
          maxWidth: 760.0,
          child: Column(
            children: <Widget>[
              Expanded(
                child: EasyRefresh(
                  header: PixezDefault.header(context),
                  footer: PixezDefault.footer(context),
                  controller: easyRefreshController,
                  onRefresh: () => _store.fetch(),
                  onLoad: () => _store.next(),
                  child: Observer(
                    builder: (context) {
                      if (_store.errorMessage != null) {
                        return AppErrorState(
                          message: _store.errorMessage,
                          retryLabel: I18n.of(context).retry,
                          onRetry: () => _store.fetch(),
                        );
                      }
                      if (_store.isEmpty) {
                        return AppEmptyState(
                          icon: Icons.chat_bubble_outline,
                          title: I18n.of(context).view_comment,
                          subtitle: I18n.of(context).no_more_data,
                        );
                      }
                      final comments = _store.comments
                          .where(
                            (element) =>
                                !commentHateByUser(element) &&
                                !_isSpamComment(element),
                          )
                          .toList(growable: false);
                      if (comments.isEmpty) {
                        if (_store.comments.isNotEmpty) {
                          return AppEmptyState(
                            icon: Icons.chat_bubble_outline,
                            title: I18n.of(context).view_comment,
                            subtitle: I18n.of(context).no_more_data,
                          );
                        }
                        return Center(
                          child: CircularProgressIndicator(
                            color: colorScheme.primary,
                          ),
                        );
                      }
                      return SelectionArea(
                        focusNode: _selectionFocusNode,
                        contextMenuBuilder: (ctx, selectableRegionState) {
                          return _buildSelectionMenu(
                            selectableRegionState,
                            ctx,
                            supportTranslate,
                          );
                        },
                        onSelectionChanged: (value) {
                          _selectedText = value?.plainText ?? '';
                        },
                        child: ListView.separated(
                          itemCount: comments.length,
                          padding: EdgeInsets.symmetric(
                            horizontal: tokens.spacingLg,
                            vertical: tokens.spacingMd,
                          ),
                          itemBuilder: (itemContext, index) {
                            final comment = comments[index];
                            final int userId = comment.user?.id ?? 0;
                            final String avatarUrl =
                                comment.user?.profileImageUrls.medium ?? '';
                            final String avatarTag = _commentAvatarHeroTag(
                              userId,
                              index,
                            );
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Padding(
                                  padding: const EdgeInsets.only(top: 2.0),
                                  child: Md3SharedElement(
                                    tag: avatarTag,
                                    closedRadius: 19.0,
                                    openRadius: 40.0,
                                    child: PainterAvatar(
                                      url: avatarUrl,
                                      id: userId,
                                      size: const Size(38, 38),
                                      onTap: () {
                                        if (userId <= 0) return;
                                        Leader.pushSharedElement(
                                          itemContext,
                                          UsersPage(
                                            id: userId,
                                            heroTag: avatarTag,
                                          ),
                                        );
                                      },
                                    ),
                                  ),
                                ),
                                SizedBox(width: tokens.spacingMd),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  comment.user?.name ?? '',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: textTheme.labelLarge
                                                      ?.copyWith(
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: colorScheme
                                                            .onSurface,
                                                      ),
                                                ),
                                                Text(
                                                  comment.date
                                                      .toString()
                                                      .toShortTime(),
                                                  style: textTheme.labelSmall
                                                      ?.copyWith(
                                                        color: colorScheme
                                                            .onSurfaceVariant,
                                                      ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          _buildTrailingRow(
                                            comment,
                                            itemContext,
                                          ),
                                        ],
                                      ),
                                      if (comment.parentComment?.user != null)
                                        Padding(
                                          padding: const EdgeInsets.only(
                                            top: 2.0,
                                            bottom: 4.0,
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(
                                                Icons
                                                    .subdirectory_arrow_right_rounded,
                                                size: 14,
                                                color: colorScheme.primary,
                                              ),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  '@${comment.parentComment!.user!.name}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: textTheme.labelSmall
                                                      ?.copyWith(
                                                        color:
                                                            colorScheme.primary,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      const SizedBox(height: 4),
                                      if (comment.stamp == null)
                                        DecoratedBox(
                                          decoration: BoxDecoration(
                                            color:
                                                colorScheme.surfaceContainerLow,
                                            borderRadius:
                                                const BorderRadius.only(
                                                  topLeft: Radius.circular(4),
                                                  topRight: Radius.circular(16),
                                                  bottomLeft:
                                                      Radius.circular(16),
                                                  bottomRight:
                                                      Radius.circular(16),
                                                ),
                                            border: isEInk
                                                ? Border.all(
                                                    color: colorScheme
                                                        .outlineVariant,
                                                    width: 1,
                                                  )
                                                : null,
                                          ),
                                          child: Padding(
                                            padding: EdgeInsets.symmetric(
                                              horizontal: tokens.spacingMd,
                                              vertical: tokens.spacingSm + 2,
                                            ),
                                            child: CommentEmojiText(
                                              text: comment.comment ?? '',
                                            ),
                                          ),
                                        ),
                                      if (comment.stamp != null)
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            tokens.radiusMd,
                                          ),
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              color: colorScheme
                                                  .surfaceContainerLow,
                                              borderRadius:
                                                  BorderRadius.circular(
                                                    tokens.radiusMd,
                                                  ),
                                            ),
                                            child: Padding(
                                              padding: EdgeInsets.all(
                                                tokens.spacingXs,
                                              ),
                                              child: PixivImage(
                                                comment.stamp!.stamp_url!,
                                                height: 92,
                                                width: 92,
                                              ),
                                            ),
                                          ),
                                        ),
                                      if (comment.hasReplies == true)
                                        Padding(
                                          padding: EdgeInsets.only(
                                            top: tokens.spacingXs + 2,
                                          ),
                                          child: ActionChip(
                                            visualDensity:
                                                VisualDensity.compact,
                                            shape: const StadiumBorder(),
                                            backgroundColor:
                                                colorScheme.secondaryContainer
                                                    .withValues(alpha: 0.6),
                                            side: isEInk
                                                ? BorderSide(
                                                    color: colorScheme.outline,
                                                    width: 1,
                                                  )
                                                : BorderSide.none,
                                            avatar: Icon(
                                              Icons.forum_outlined,
                                              size: 15,
                                              color: colorScheme
                                                  .onSecondaryContainer,
                                            ),
                                            label: Text(
                                              I18n.of(itemContext).view_replies,
                                              style: textTheme.labelMedium
                                                  ?.copyWith(
                                                    color: colorScheme
                                                        .onSecondaryContainer,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                            ),
                                            onPressed: () {
                                              HapticUtil.selectionClick();
                                              Leader.push(
                                                itemContext,
                                                CommentPage(
                                                  id: widget.id,
                                                  isReplay: true,
                                                  pId: comment.id!,
                                                  type: widget.type,
                                                  name: comment.user?.name,
                                                ),
                                              );
                                            },
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                          separatorBuilder: (_, __) => Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: tokens.spacingSm + 2,
                            ),
                            child: Divider(
                              height: 1,
                              thickness: 0.6,
                              indent: 50,
                              color: colorScheme.outlineVariant.withValues(
                                alpha: 0.65,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              _buildBottomInputDock(
                context,
                tokens: tokens,
                colorScheme: colorScheme,
                textTheme: textTheme,
                isEInk: isEInk,
                motionDuration: motionDuration,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBottomInputDock(
    BuildContext context, {
    required AppTokens tokens,
    required ColorScheme colorScheme,
    required TextTheme textTheme,
    required bool isEInk,
    required Duration motionDuration,
  }) {
    final bool keyboardOpen =
        (MediaQuery.maybeViewInsetsOf(context)?.bottom ?? 0.0) > 0.0;
    final bool hasReplyTarget = parentCommentName != null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        border: Border(
          top: BorderSide(
            color: isEInk
                ? colorScheme.outline
                : colorScheme.outlineVariant.withValues(alpha: 0.75),
            width: 1,
          ),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSize(
              duration: motionDuration,
              curve: AppMotion.emphasizedDecelerate,
              child: hasReplyTarget
                  ? Container(
                      width: double.infinity,
                      padding: EdgeInsets.fromLTRB(
                        tokens.spacingLg,
                        tokens.spacingXs + 2,
                        tokens.spacingSm,
                        2,
                      ),
                      color: colorScheme.secondaryContainer.withValues(
                        alpha: isEInk ? 1.0 : 0.45,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.reply_rounded,
                            size: 16,
                            color: colorScheme.primary,
                          ),
                          SizedBox(width: tokens.spacingSm),
                          Expanded(
                            child: Text(
                              '${I18n.of(context).reply_to} @$parentCommentName',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                color: colorScheme.onSecondaryContainer,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (!widget.isReplay)
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              iconSize: 18,
                              icon: Icon(
                                Icons.close,
                                color: colorScheme.onSecondaryContainer,
                              ),
                              onPressed: () {
                                HapticUtil.selectionClick();
                                setState(() {
                                  parentCommentName = null;
                                  parentCommentId = null;
                                });
                              },
                            ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                tokens.spacingSm,
                tokens.spacingSm,
                tokens.spacingMd,
                tokens.spacingSm,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  IconButton(
                    icon: Icon(
                      _emojiPanelShow && !keyboardOpen
                          ? Icons.keyboard_alt_outlined
                          : Icons.emoji_emotions_outlined,
                      color: _emojiPanelShow && !keyboardOpen
                          ? colorScheme.primary
                          : colorScheme.onSurfaceVariant,
                    ),
                    onPressed: () {
                      HapticUtil.selectionClick();
                      setState(() {
                        _emojiPanelShow = !_emojiPanelShow;
                        if (_emojiPanelShow) {
                          _inputFocusNode.unfocus();
                        } else {
                          _inputFocusNode.requestFocus();
                        }
                      });
                    },
                  ),
                  Expanded(
                    child: TextField(
                      controller: _editController,
                      focusNode: _inputFocusNode,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 140,
                      textInputAction: TextInputAction.send,
                      onSubmitted: (_) => _submitComment(),
                      onTap: () {
                        if (_emojiPanelShow) {
                          setState(() {
                            _emojiPanelShow = false;
                          });
                        }
                      },
                      decoration: InputDecoration(
                        hintText: hasReplyTarget
                            ? '${I18n.of(context).reply_to} @$parentCommentName'
                            : '${I18n.of(context).reply_to} ${widget.type == CommentArtWorkType.NOVEL ? "novel" : "illust"}',
                        counterText: '',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 11,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(
                            color: isEInk
                                ? colorScheme.outline
                                : colorScheme.outlineVariant,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(
                            color: colorScheme.primary,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: tokens.spacingSm),
                  IconButton.filled(
                    onPressed: (_hasInputText && !_isPosting)
                        ? _submitComment
                        : null,
                    icon: _isPosting
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme.onPrimary,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 20),
                  ),
                ],
              ),
            ),
            AnimatedSize(
              duration: motionDuration,
              curve: AppMotion.emphasizedDecelerate,
              child: (!keyboardOpen && _emojiPanelShow)
                  ? _buildEmojiPanel(context)
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrailingRow(Comment comment, BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!widget.isReplay)
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () {
              HapticUtil.selectionClick();
              setState(() {
                parentCommentId = comment.id;
                parentCommentName = comment.user?.name;
              });
              _inputFocusNode.requestFocus();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                I18n.of(context).reply,
                style: textTheme.labelMedium?.copyWith(
                  color: colorScheme.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        if (!widget.isReplay)
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () {
              HapticUtil.selectionClick();
              showAppModalSheet<void>(
                context: context,
                builder: (sheetContext) {
                  return SafeArea(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          leading: const Icon(Icons.block_outlined),
                          title: Text(I18n.of(sheetContext).ban),
                          onTap: () async {
                            Navigator.of(sheetContext).pop();
                            await muteStore.insertComment(comment);
                          },
                        ),
                        ListTile(
                          leading: const Icon(Icons.flag_outlined),
                          title: Text(I18n.of(sheetContext).report),
                          onTap: () {
                            Navigator.of(sheetContext).pop();
                            Reporter.show(
                              context,
                              () async =>
                                  await muteStore.insertComment(comment),
                            );
                          },
                        ),
                      ],
                    ),
                  );
                },
              );
            },
            child: Padding(
              padding: const EdgeInsets.all(6.0),
              child: Icon(
                Icons.more_horiz,
                size: 18,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }

  bool supportTranslate = false;
  String _selectedText = "";

  AdaptiveTextSelectionToolbar _buildSelectionMenu(
      SelectableRegionState editableTextState,
      BuildContext context,
      bool supportTranslate) {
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
