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

import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/accessible_text_field.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/comment_emoji_text.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixez_default_header.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/exts.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/comment_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/comment/comment_store.dart';
import 'package:pixez/page/report/report_items_page.dart';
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
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _editController;
  int? parentCommentId;
  String? parentCommentName;
  late EasyRefreshController easyRefreshController;
  late CommentStore _store;
  bool _isSending = false;
  String? _commentError;

  List<String> banList = [
    "bb8.news",
    "77k.live",
    "7mm.live",
    "p26w.com",
    "33h.live"
  ];

  late FocusNode _focusNode;

  @override
  void initState() {
    supportTranslate = SupportorPlugin.supportTranslate;
    _focusNode = FocusNode();
    parentCommentId = widget.isReplay ? widget.pId : null;
    parentCommentName = widget.isReplay ? widget.name : null;
    _editController = TextEditingController();
    easyRefreshController = EasyRefreshController(
        controlFinishLoad: true, controlFinishRefresh: true);
    _store = CommentStore(easyRefreshController, widget.id, widget.pId,
        widget.isReplay, widget.type)
      ..fetch();
    super.initState();
    supportTranslateCheck();
  }

  @override
  void dispose() {
    _editController.dispose();
    easyRefreshController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  bool _emojiPanelShow = false;

  Future<void> _submitComment(BuildContext context) async {
    if (_isSending) return;
    if (_commentError != null) {
      setState(() {
        _commentError = null;
      });
    }
    if (!(_formKey.currentState?.validate() ?? false)) {
      final l10n = I18n.of(context);
      final txt = _editController.text.trim();
      final msg = txt.isEmpty
          ? l10n.comment_required
          : l10n.comment_blocked_word_error;
      announceAccessibleError(context, msg);
      return;
    }
    final txt = _editController.text.trim();
    setState(() {
      _isSending = true;
      _commentError = null;
    });
    final client = apiClient;
    try {
      if (widget.type == CommentArtWorkType.ILLUST) {
        await client.postIllustComment(
          widget.id,
          txt,
          parent_comment_id: parentCommentId,
        );
      } else if (widget.type == CommentArtWorkType.NOVEL) {
        await client.postNovelComment(
          widget.id,
          txt,
          parent_comment_id: parentCommentId,
        );
      }
      _editController.clear();
      HapticUtil.medium();
      _store.fetch();
    } catch (e) {
      if (mounted) {
        final messenger = ScaffoldMessenger.maybeOf(context);
        final l10n = I18n.of(context);
        setState(() {
          _commentError = l10n.state_comment_post_failed;
        });
        announceAccessibleError(context, l10n.state_comment_post_failed);
        messenger?.hideCurrentSnackBar();
        messenger?.showSnackBar(
          SnackBar(
            behavior: SnackBarBehavior.floating,
            content: Text(l10n.state_comment_post_failed),
            action: SnackBarAction(
              label: l10n.retry,
              onPressed: () {
                _submitComment(context);
              },
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSending = false;
        });
      }
    }
  }

  Widget _buildEmojiPanel(BuildContext context) {
    return Container(
      height: 200,
      child: GridView.count(
        crossAxisCount: 5,
        children: [
          for (var i in emojisMap.keys)
            Padding(
              padding: const EdgeInsets.all(4.0),
              child: InkWell(
                onTap: () {
                  final String key = i;
                  final TextEditingValue currentValue = _editController.value;
                  final String text = currentValue.text;
                  final TextSelection textSelection = currentValue.selection;
                  if (!textSelection.isValid) {
                    final String newText = '$text$key';
                    _editController.value = currentValue.copyWith(
                      text: newText,
                      selection: TextSelection.collapsed(
                        offset: newText.length,
                      ),
                      composing: TextRange.empty,
                    );
                    return;
                  }
                  final String newText = text.replaceRange(
                    textSelection.start,
                    textSelection.end,
                    key,
                  );
                  final int newOffset = textSelection.start + key.length;
                  _editController.value = currentValue.copyWith(
                    text: newText,
                    selection: TextSelection.collapsed(offset: newOffset),
                    composing: TextRange.empty,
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
      ),
    );
  }

  bool commentHateByUser(Comment comment) {
    return muteStore.isCommentMutedByUser(comment);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      child: _buildBody(context),
      behavior: HitTestBehavior.translucent,
      onPointerDown: (value) {
        if (_focusNode.hasFocus) _focusNode.unfocus();
      },
      onPointerMove: (value) {
        if (_focusNode.hasFocus) _focusNode.unfocus();
      },
    );
  }

  Container _buildBody(BuildContext context) {
    return Container(
      child: Scaffold(
        appBar: AppBar(
          title: Text('${I18n.of(context).view_comment}'),
        ),
        body: SafeArea(
          child: Column(
            children: <Widget>[
              Expanded(
                child: EasyRefresh(
                  header: PixezDefault.header(context),
                  controller: easyRefreshController,
                  onRefresh: () => _store.fetch(),
                  onLoad: () => _store.next(),
                  child: Observer(
                    builder: (context) {
                      muteStore.revision;
                      final l10n = I18n.of(context);
                      if (_store.errorMessage != null) {
                        return CustomScrollView(
                          slivers: [
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: AppErrorView(
                                rawError: _store.errorMessage,
                                technicalDetails:
                                    AppErrorFormatter.formatTechnicalDetails(
                                  context,
                                  _store.errorMessage,
                                ),
                                onRetry: () {
                                  _store.fetch();
                                },
                              ),
                            ),
                          ],
                        );
                      }
                      if (_store.isEmpty) {
                        return CustomScrollView(
                          slivers: [
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: AppEmptyView(
                                icon: Icons.chat_bubble_outline_rounded,
                                title: l10n.state_comments_empty_title,
                                message: l10n.state_comments_empty_message,
                                actionLabel: l10n.refresh,
                                actionIcon: Icons.refresh_rounded,
                                useTonalAction: true,
                                onAction: () {
                                  _store.fetch();
                                },
                              ),
                            ),
                          ],
                        );
                      }
                      if (_store.comments.isEmpty) {
                        return const AppLoadingView();
                      }
                      var comments = _store.comments
                          .where((element) => !commentHateByUser(element))
                          .where((element) => banList
                              .where((banned) =>
                                  (element.comment ?? '').contains(banned))
                              .isEmpty)
                          .toList();
                      if (comments.isEmpty) {
                        return CustomScrollView(
                          slivers: [
                            SliverFillRemaining(
                              hasScrollBody: false,
                              child: AppEmptyView(
                                icon: Icons.speaker_notes_off_outlined,
                                title: l10n.state_comments_muted_title,
                                message: l10n.state_comments_muted_message,
                                actionLabel: l10n.refresh,
                                actionIcon: Icons.refresh_rounded,
                                useTonalAction: true,
                                onAction: () {
                                  _store.fetch();
                                },
                              ),
                            ),
                          ],
                        );
                      }
                      return ListView.separated(
                              itemCount: comments.length,
                              padding: EdgeInsets.only(top: 10),
                              itemBuilder: (context, index) {
                                var comment = comments[index];
                                return Container(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.max,
                                    mainAxisAlignment: MainAxisAlignment.start,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: PainterAvatar(
                                          url: comments[index]
                                              .user!
                                              .profileImageUrls
                                              .medium,
                                          id: comments[index].user!.id!,
                                          size: Size(36, 36),
                                        ),
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.max,
                                          children: <Widget>[
                                            Row(
                                              mainAxisSize: MainAxisSize.max,
                                              mainAxisAlignment:
                                                  MainAxisAlignment
                                                      .spaceBetween,
                                              children: <Widget>[
                                                Expanded(
                                                  child: Text(
                                                    comment.user!.name,
                                                    maxLines: 1,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .bodySmall
                                                        ?.copyWith(
                                                          color:
                                                              Theme.of(context)
                                                                  .colorScheme
                                                                  .secondary,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                  ),
                                                ),
                                                _buildTrailingRow(
                                                    comment, context)
                                              ],
                                            ),
                                            if (comment.parentComment?.user !=
                                                null)
                                              Text(
                                                  'To ${comment.parentComment!.user!.name}'),
                                            if (comment.stamp == null)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    right: 4.0),
                                                child: _buildCommentContent(
                                                    context, comment),
                                              ),
                                            if (comment.stamp != null)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    right: 4.0),
                                                child: PixivImage(
                                                  comment.stamp!.stamp_url!,
                                                  height: 100,
                                                  width: 100,
                                                ),
                                              ),
                                            if (comment.hasReplies == true)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    right: 4.0),
                                                child: ActionChip(
                                                  label: Text(I18n.of(context)
                                                      .view_replies),
                                                  onPressed: () async {
                                                    Leader.push(
                                                        context,
                                                        CommentPage(
                                                          id: widget.id,
                                                          isReplay: true,
                                                          pId: comment.id!,
                                                          type: widget.type,
                                                          name: comment
                                                              .user!.name,
                                                        ));
                                                  },
                                                ),
                                              ),
                                            Padding(
                                              padding: const EdgeInsets.only(
                                                  top: 8.0),
                                              child: Text(
                                                comment.date
                                                    .toString()
                                                    .toShortTime(),
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall?.copyWith(color: Theme.of(context).colorScheme.secondary),
                                              ),
                                            )
                                          ],
                                        ),
                                      )
                                    ],
                                  ),
                                );
                              },
                              separatorBuilder:
                                  (BuildContext context, int index) {
                                return Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8.0),
                                  child: Divider(thickness: 0.5),
                                );
                              },
                              );
                    },
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Column(
                  children: [
                    Container(
                      color: Theme.of(context).colorScheme.surfaceContainer, // TODO: edge to edge
                      child: Row(
                        children: <Widget>[
                          if (!widget.isReplay && parentCommentName != null)
                            PixEzIconButton(
                              semanticLabel:
                                  I18n.of(context).clear_reply_target,
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                setState(() {
                                  parentCommentName = null;
                                  parentCommentId = null;
                                });
                              },
                            ),
                          PixEzIconButton(
                            semanticLabel: I18n.of(context).emoji_panel,
                            toggled: _emojiPanelShow,
                            icon: Icon(Icons.emoji_emotions_outlined),
                            onPressed: () {
                              setState(() {
                                _emojiPanelShow = !_emojiPanelShow;
                                if (_emojiPanelShow) {
                                  FocusScope.of(context).unfocus();
                                }
                              });
                            },
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(
                                  bottom: 2.0, right: 8.0),
                              child: Form(
                                key: _formKey,
                                child: PixezTextFormField(
                                  controller: _editController,
                                  maxLength: 140,
                                  labelText:
                                      "${I18n.of(context).reply_to} ${parentCommentName ?? (widget.type == CommentArtWorkType.NOVEL ? I18n.of(context).novel : I18n.of(context).illust)}",
                                  errorText: _commentError,
                                  validator: (value) {
                                    final trimmed = (value ?? '').trim();
                                    if (trimmed.isEmpty) {
                                      return I18n.of(context).comment_required;
                                    }
                                    if (banList.any(trimmed.contains)) {
                                      return I18n.of(context)
                                          .comment_blocked_word_error;
                                    }
                                    return null;
                                  },
                                  onChanged: (_) {
                                    if (_commentError != null) {
                                      setState(() {
                                        _commentError = null;
                                      });
                                    }
                                  },
                                  onFieldSubmitted: (_) =>
                                      _submitComment(context),
                                  suffixIcon:
                                      ValueListenableBuilder<TextEditingValue>(
                                    valueListenable: _editController,
                                    builder: (context, value, child) {
                                      return PixEzIconButton(
                                        semanticLabel: I18n.of(context).submit,
                                        icon: _isSending
                                            ? const SizedBox(
                                                width: 20,
                                                height: 20,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                ),
                                              )
                                            : const Icon(
                                                Icons.send,
                                              ),
                                        onPressed: (_isSending ||
                                                value.text.trim().isEmpty)
                                            ? null
                                            : () async {
                                                await _submitComment(context);
                                              },
                                      );
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (MediaQuery.of(context).viewInsets.bottom == 0 &&
                        _emojiPanelShow)
                      _buildEmojiPanel(context),
                  ],
                ),
              )
            ],
          ),
        ),
      ),
    );
  }

  SelectionArea _buildCommentContent(BuildContext context, Comment comment) {
    return SelectionArea(
      focusNode: _focusNode,
      contextMenuBuilder: (context, selectableRegionState) {
        return _buildSelectionMenu(
            selectableRegionState, context, supportTranslate);
      },
      onSelectionChanged: (value) {
        _selectedText = value?.plainText ?? "";
      },
      child: CommentEmojiText(
        text: comment.comment ?? "",
      ),
    );
  }

  Widget _buildTrailingRow(Comment comment, BuildContext context) {
    if (widget.isReplay) {
      return const SizedBox.shrink();
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Tooltip(
          message: I18n.of(context).reply,
          child: TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.secondary,
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              tapTargetSize: MaterialTapTargetSize.padded,
              textStyle: Theme.of(context).textTheme.labelMedium,
            ),
            onPressed: () {
              parentCommentId = comment.id;
              setState(() {
                parentCommentName = comment.user!.name;
              });
            },
            child: Text(I18n.of(context).reply),
          ),
        ),
        PixEzIconButton(
          semanticLabel: I18n.of(context).more,
          color: Theme.of(context).colorScheme.secondary,
          icon: const Icon(Icons.more_horiz),
          onPressed: () {
            showModalBottomSheet(
                context: context,
                useSafeArea: true,
                builder: (context) {
                  return SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ListTile(
                          title: Text(I18n.of(context).ban),
                          onTap: () async {
                            Navigator.of(context).pop();
                            await muteStore.insertComment(comment);
                          },
                        ),
                        ListTile(
                          title: Text(I18n.of(context).report),
                          onTap: () {
                            Navigator.of(context).pop();
                            Reporter.show(
                                context,
                                () async =>
                                    await muteStore.insertComment(comment));
                          },
                        ),
                      ],
                    ),
                  );
                });
          },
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
