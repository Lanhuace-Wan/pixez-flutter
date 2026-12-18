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
 */

import 'package:material_ui/material_ui.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';

class NovelBookmarkButton extends StatefulWidget {
  final Novel novel;
  final bool animate;

  const NovelBookmarkButton({
    super.key,
    required this.novel,
    this.animate = true,
  });

  @override
  State<NovelBookmarkButton> createState() => _NovelBookmarkButtonState();
}

class _NovelBookmarkButtonState extends State<NovelBookmarkButton> {
  bool _submitting = false;

  Future<void> _toggleBookmark({required bool forcePrivate}) async {
    if (_submitting) return;
    _submitting = true;
    try {
      if (!widget.novel.isBookmarked) {
        final restrict = forcePrivate || userSetting.defaultPrivateLike
            ? 'private'
            : 'public';
        await apiClient.postNovelBookmarkAdd(widget.novel.id, restrict);
        if (forcePrivate) {
          HapticUtil.heavy();
        } else {
          HapticUtil.medium();
        }
        if (!mounted) return;
        setState(() {
          widget.novel.isBookmarked = true;
        });
      } else {
        await apiClient.postNovelBookmarkDelete(widget.novel.id);
        HapticUtil.light();
        if (!mounted) return;
        setState(() {
          widget.novel.isBookmarked = false;
        });
      }
    } catch (_) {
      if (mounted) {
        final l10n = AppLocalizations.of(context);
        AppFeedback.showError(
          l10n?.failed ?? 'Failed',
          context: context,
        );
      }
    } finally {
      _submitting = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasMaterialTheme =
        Theme.of(context).extension<AppTokens>() != null;
    final theme = hasMaterialTheme ? Theme.of(context) : null;
    final tokens = AppTokens.of(context);
    final isDark =
        (theme?.brightness ?? MediaQuery.maybePlatformBrightnessOf(context)) ==
        Brightness.dark;
    final activeColor = tokens.favoriteActive;
    final inactiveColor =
        theme?.colorScheme.onSurfaceVariant ??
        (isDark ? const Color(0xFFCAC4D0) : const Color(0xFF49454F));

    final shouldAnimate =
        widget.animate &&
        !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final iconWidget = Icon(
      widget.novel.isBookmarked ? Icons.favorite : Icons.favorite_border,
      key: ValueKey<bool>(widget.novel.isBookmarked),
      color: widget.novel.isBookmarked ? activeColor : inactiveColor,
    );

    return GestureDetector(
      onLongPress: () => _toggleBookmark(forcePrivate: true),
      child: IconButton(
        visualDensity: VisualDensity.compact,
        icon: shouldAnimate
            ? AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) {
                  return FadeTransition(
                    opacity: animation,
                    child: ScaleTransition(
                      scale: Tween<double>(
                        begin: 0.78,
                        end: 1.0,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: iconWidget,
              )
            : iconWidget,
        onPressed: () => _toggleBookmark(forcePrivate: false),
      ),
    );
  }
}
