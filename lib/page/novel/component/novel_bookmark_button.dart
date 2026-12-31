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
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/novel_recom_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/utils/haptic_util.dart';

class NovelBookmarkButton extends StatefulWidget {
  final Novel novel;

  const NovelBookmarkButton({Key? key, required this.novel}) : super(key: key);

  @override
  _NovelBookmarkButtonState createState() => _NovelBookmarkButtonState();
}

class _NovelBookmarkButtonState extends State<NovelBookmarkButton> {
  bool _isPending = false;

  Future<void> _toggleBookmark({
    required String restrict,
    required bool isLongPress,
  }) async {
    if (_isPending) return;
    setState(() {
      _isPending = true;
    });
    try {
      if (!widget.novel.isBookmarked) {
        await apiClient.postNovelBookmarkAdd(widget.novel.id, restrict);
        if (isLongPress) {
          HapticUtil.heavy();
        } else {
          HapticUtil.medium();
        }
        if (mounted) {
          setState(() {
            widget.novel.isBookmarked = true;
          });
        }
      } else {
        await apiClient.postNovelBookmarkDelete(widget.novel.id);
        HapticUtil.light();
        if (mounted) {
          setState(() {
            widget.novel.isBookmarked = false;
          });
        }
      }
    } catch (e) {
    } finally {
      if (mounted) {
        setState(() {
          _isPending = false;
        });
      }
    }
  }

  Widget _buildIcon(BuildContext context, bool isBookmarked) {
    final colorScheme = Theme.of(context).colorScheme;
    if (_isPending) {
      if (MediaQuery.disableAnimationsOf(context)) {
        return Icon(
          Icons.hourglass_top,
          size: 18,
          color: colorScheme.onSurfaceVariant,
        );
      }
      return SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: colorScheme.onSurfaceVariant,
        ),
      );
    }
    return isBookmarked
        ? Icon(Icons.bookmark, color: colorScheme.primary)
        : Icon(Icons.bookmark_border, color: colorScheme.onSurfaceVariant);
  }

  @override
  Widget build(BuildContext context) {
    final isBookmarked = widget.novel.isBookmarked;
    final semanticLabel = _isPending
        ? I18n.of(context).bookmarking
        : (isBookmarked
            ? I18n.of(context).bookmarked
            : I18n.of(context).bookmark);
    return MergeSemantics(
      child: InkWell(
        onLongPress: _isPending
            ? null
            : () => _toggleBookmark(restrict: "private", isLongPress: true),
        child: PixEzIconButton(
          semanticLabel: semanticLabel,
          toggled: isBookmarked,
          icon: _buildIcon(context, isBookmarked),
          onPressed: _isPending
              ? null
              : () => _toggleBookmark(
                    restrict:
                        userSetting.defaultPrivateLike ? "private" : "public",
                    isLongPress: false,
                  ),
        ),
      ),
    );
  }
}
