import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/painter_avatar.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/toaster.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/ban_illust_id.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/page/picture/illust_multi_choice_save_sheet.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/report/report_items_page.dart';
import 'package:pixez/page/user/user_store.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:share_plus/share_plus.dart';

/// Shared Material Design 3 overflow menu for illustration detail pages,
/// built on native [MenuAnchor] with `colorScheme.surfaceContainer`, Level 2
/// elevation (`3.0`), Extra Small (`4dp`) corner radius, and `colorScheme.shadow`.
class IllustDetailOverflowMenu extends StatefulWidget {
  final int illustId;
  final Illusts? illusts;
  final IllustStore illustStore;
  final UserStore? userStore;
  final bool filledTonal;
  final VoidCallback? onMultiChoiceSave;

  const IllustDetailOverflowMenu({
    super.key,
    required this.illustId,
    required this.illusts,
    required this.illustStore,
    this.userStore,
    this.filledTonal = true,
    this.onMultiChoiceSave,
  });

  @override
  State<IllustDetailOverflowMenu> createState() =>
      _IllustDetailOverflowMenuState();
}

class _IllustDetailOverflowMenuState extends State<IllustDetailOverflowMenu> {
  final MenuController _menuController = MenuController();
  final GlobalKey _anchorButtonKey = GlobalKey();

  Rect? _resolveShareOrigin() {
    final box =
        _anchorButtonKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero) & box.size;
  }

  Future<void> _openAuthorProfile(BuildContext context, Illusts illust) async {
    final resolvedUserStore =
        widget.userStore ?? UserStore(illust.user.id, null, illust.user);
    await Leader.push(
      context,
      UsersPage(
        id: illust.user.id,
        userStore: resolvedUserStore,
        heroTag: hashCode.toString(),
      ),
    );
    widget.illustStore.illusts?.user.isFollowed = resolvedUserStore.isFollow;
  }

  Widget _buildAuthorHeader(BuildContext context, Illusts illust) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final resolvedUserStore =
        widget.userStore ?? UserStore(illust.user.id, null, illust.user);
    return InkWell(
      onTap: () async {
        _menuController.close();
        await _openAuthorProfile(context, illust);
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48, minWidth: 200),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              PainterAvatar(
                url: illust.user.profileImageUrls.medium,
                id: illust.user.id,
                size: const Size(32, 32),
                onTap: () async {
                  _menuController.close();
                  await Leader.push(
                    context,
                    UsersPage(
                      id: illust.user.id,
                      userStore: resolvedUserStore,
                      heroTag: hashCode.toString(),
                    ),
                  );
                  widget.illustStore.illusts?.user.isFollowed =
                      resolvedUserStore.isFollow;
                },
              ),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  illust.user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildMenuChildren(BuildContext context, Illusts illust) {
    final l10n = I18n.of(context);
    return <Widget>[
      _buildAuthorHeader(context, illust),
      const Divider(height: 1),
      if (illust.metaPages.isNotEmpty)
        MenuItemButton(
          leadingIcon: const Icon(Icons.save),
          onPressed: () {
            if (widget.onMultiChoiceSave != null) {
              widget.onMultiChoiceSave!();
            } else {
              showIllustMultiChoiceSaveSheet(
                context: context,
                illust: illust,
                illustStore: widget.illustStore,
              );
            }
          },
          child: Text(l10n.muti_choice_save),
        ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.local_library),
        onPressed: () async {
          final str = userSetting.illustToShareInfoText(illust);
          await Clipboard.setData(ClipboardData(text: str));
          Toaster.showText(l10n.copied_to_clipboard);
        },
        child: Text(l10n.copymessage),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.share),
        onPressed: () {
          final shareOrigin = _resolveShareOrigin();
          SharePlus.instance.share(
            ShareParams(
              text: 'https://www.pixiv.net/artworks/${widget.illustId}',
              sharePositionOrigin: shareOrigin,
            ),
          );
        },
        child: Text(l10n.share),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.link),
        onPressed: () async {
          await Clipboard.setData(
            ClipboardData(
              text: 'https://www.pixiv.net/artworks/${widget.illustId}',
            ),
          );
          Toaster.showText(l10n.copied_to_clipboard);
        },
        child: Text(l10n.link),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.brightness_auto),
        onPressed: () {
          muteStore.insertBanIllusts(
            BanIllustIdPersist(
              illustId: widget.illustId.toString(),
              name: illust.title,
            ),
          );
        },
        child: Text(l10n.ban),
      ),
      MenuItemButton(
        leadingIcon: const Icon(Icons.report),
        onPressed: () async {
          if (Platform.isAndroid) {
            await Reporter.show(
              context,
              () async => await muteStore.insertBanIllusts(
                BanIllustIdPersist(
                  illustId: widget.illustId.toString(),
                  name: illust.title,
                ),
              ),
            );
          } else {
            await showDialog<String>(
              context: context,
              builder: (dialogContext) {
                final dialogL10n = I18n.of(dialogContext);
                return AlertDialog(
                  title: Text(dialogL10n.report),
                  content: Text(dialogL10n.report_message),
                  actions: <Widget>[
                    TextButton(
                      child: Text(dialogL10n.cancel),
                      onPressed: () {
                        Navigator.of(dialogContext).pop('CANCEL');
                      },
                    ),
                    TextButton(
                      child: Text(dialogL10n.ok),
                      onPressed: () {
                        Navigator.of(dialogContext).pop('OK');
                      },
                    ),
                  ],
                );
              },
            );
          }
        },
        child: Text(l10n.report),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tooltip =
        AppLocalizations.of(context)?.more ??
        MaterialLocalizations.of(context).showMenuTooltip;
    final illust = widget.illusts;

    return MenuAnchor(
      controller: _menuController,
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colorScheme.surfaceContainer),
        elevation: const WidgetStatePropertyAll(3.0),
        shadowColor: WidgetStatePropertyAll(colorScheme.shadow),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(4)),
          ),
        ),
      ),
      menuChildren: illust == null
          ? const <Widget>[]
          : _buildMenuChildren(context, illust),
      builder: (context, controller, child) {
        final VoidCallback? onPressed = illust == null
            ? null
            : () {
                HapticUtil.selectionClick();
                if (controller.isOpen) {
                  controller.close();
                } else {
                  controller.open();
                }
              };
        final buttonStyle = IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.padded,
        );
        if (widget.filledTonal) {
          return PixEzIconButton.filledTonal(
            key: _anchorButtonKey,
            style: buttonStyle,
            icon: const Icon(Icons.more_vert),
            semanticLabel: tooltip,
            onPressed: onPressed,
          );
        }
        return PixEzIconButton(
          key: _anchorButtonKey,
          style: buttonStyle,
          icon: const Icon(Icons.more_vert),
          semanticLabel: tooltip,
          onPressed: onPressed,
        );
      },
    );
  }
}
