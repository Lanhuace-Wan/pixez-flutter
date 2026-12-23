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

import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/utils/haptic_util.dart';

class PainterAvatar extends StatefulWidget {
  final String url;
  final int id;
  final GestureTapCallback? onTap;
  final Size? size;
  final String? heroTag;

  const PainterAvatar({
    super.key,
    required this.url,
    required this.id,
    this.onTap,
    this.size,
    this.heroTag,
  });

  @override
  State<PainterAvatar> createState() => _PainterAvatarState();
}

class _PainterAvatarState extends State<PainterAvatar> {
  late String _defaultHeroTag =
      'user_avatar_${widget.id}_${identityHashCode(this)}';

  @override
  void didUpdateWidget(covariant PainterAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id) {
      _defaultHeroTag = 'user_avatar_${widget.id}_${identityHashCode(this)}';
    }
  }

  /// Only wraps with [Md3SharedElement] when [heroTag] is explicitly passed or
  /// when using the default [pushToUserPage] handler (`onTap == null`), avoiding
  /// nested [Hero] conflicts when callers wrap [PainterAvatar] externally.
  String? get _effectiveHeroTag =>
      widget.heroTag ?? (widget.onTap == null ? _defaultHeroTag : null);

  void pushToUserPage() {
    HapticUtil.selectionClick();
    Leader.pushSharedElement(
      context,
      UsersPage(
        id: widget.id,
        heroTag: _effectiveHeroTag,
      ),
      rootNavigator: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double w = widget.size?.width ?? 60.0;
    final double h = widget.size?.height ?? 60.0;
    final double dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final int? memCacheWidth = w.isFinite && w > 0
        ? (w * dpr).round().clamp(1, 1200)
        : null;
    final int? memCacheHeight = h.isFinite && h > 0
        ? (h * dpr).round().clamp(1, 1200)
        : null;
    final colorScheme = Theme.of(context).colorScheme;
    final Border avatarBorder = Border.all(
      color: colorScheme.outlineVariant.withValues(alpha: 0.35),
      width: 1.0,
    );
    final Widget placeholderAvatar = Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorScheme.surfaceContainerHigh,
        border: avatarBorder,
      ),
    );
    final Widget fallbackAvatar = Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: colorScheme.surfaceContainerHigh,
        border: avatarBorder,
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.person_outline,
        size: w * 0.5,
        color: colorScheme.onSurfaceVariant,
      ),
    );

    Widget avatarVisual = widget.url.isEmpty
        ? fallbackAvatar
        : CachedNetworkImage(
            imageUrl: widget.url,
            httpHeaders: Hoster.header(url: widget.url),
            cacheManager: pixivCacheManager,
            width: w,
            height: h,
            memCacheWidth: memCacheWidth,
            memCacheHeight: memCacheHeight,
            placeholder: (context, url) => placeholderAvatar,
            errorWidget: (context, url, error) => fallbackAvatar,
            imageBuilder: (context, imageProvider) => Container(
              width: w,
              height: h,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: avatarBorder,
                image: DecorationImage(
                  image: imageProvider,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          );

    final String? heroTag = _effectiveHeroTag;
    if (heroTag != null && heroTag.isNotEmpty) {
      avatarVisual = Md3SharedElement(
        tag: heroTag,
        closedRadius: math.min(w, h) / 2.0,
        openRadius: 40.0,
        child: avatarVisual,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (widget.onTap == null) {
          pushToUserPage();
        } else {
          widget.onTap!();
        }
      },
      child: avatarVisual,
    );
  }
}
