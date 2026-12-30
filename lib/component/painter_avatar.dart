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
import 'package:pixez/page/user/users_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

class PainterAvatar extends StatefulWidget {
  final String url;
  final int id;
  final GestureTapCallback? onTap;
  final Size? size;
  final String? semanticLabel;
  final String? tooltip;
  final BoxBorder? border;
  final bool interactive;
  final bool enforceMinTapTarget;

  const PainterAvatar({
    Key? key,
    required this.url,
    required this.id,
    this.onTap,
    this.size,
    this.semanticLabel,
    this.tooltip,
    this.border,
    this.interactive = true,
    this.enforceMinTapTarget = true,
  }) : super(key: key);

  @override
  _PainterAvatarState createState() => _PainterAvatarState();
}

class _PainterAvatarState extends State<PainterAvatar> {
  static const double _minTapTargetExtent = 48.0;

  void pushToUserPage() {
    Navigator.of(context, rootNavigator: true)
        .push(MaterialPageRoute(builder: (_) {
      return UsersPage(id: widget.id);
    }));
  }

  void _handleTap() {
    if (widget.onTap == null) {
      pushToUserPage();
    } else {
      widget.onTap!();
    }
  }

  Widget _buildVisualAvatar(
    BuildContext context, {
    required double logicalWidth,
    required double logicalHeight,
    required int? memCacheWidth,
    required int? memCacheHeight,
  }) {
    Widget avatar = SizedBox(
      width: logicalWidth,
      height: logicalHeight,
      child: CachedNetworkImage(
        imageUrl: widget.url,
        width: logicalWidth,
        height: logicalHeight,
        memCacheWidth: memCacheWidth,
        memCacheHeight: memCacheHeight,
        imageBuilder: (context, imageProvider) => Ink(
          width: logicalWidth,
          height: logicalHeight,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            image: DecorationImage(
              image: ResizeImage.resizeIfNeeded(
                memCacheWidth,
                memCacheHeight,
                imageProvider,
              ),
              fit: BoxFit.cover,
            ),
          ),
        ),
        httpHeaders: Hoster.header(url: widget.url),
        cacheManager: pixivCacheManager,
        errorWidget: (context, url, error) => Ink(
          width: logicalWidth,
          height: logicalHeight,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        ),
      ),
    );

    if (widget.border != null) {
      avatar = Container(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: widget.border,
        ),
        child: avatar,
      );
    }

    return avatar;
  }

  @override
  Widget build(BuildContext context) {
    final devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    final logicalWidth = widget.size?.width ?? 60.0;
    final logicalHeight = widget.size?.height ?? 60.0;
    final memCacheWidth = computePhysicalDecodeDimension(
      logicalWidth,
      devicePixelRatio,
    );
    final memCacheHeight = computePhysicalDecodeDimension(
      logicalHeight,
      devicePixelRatio,
    );

    final visualAvatar = _buildVisualAvatar(
      context,
      logicalWidth: logicalWidth,
      logicalHeight: logicalHeight,
      memCacheWidth: memCacheWidth,
      memCacheHeight: memCacheHeight,
    );

    if (!widget.interactive) {
      return ExcludeSemantics(child: visualAvatar);
    }

    final targetWidth = widget.enforceMinTapTarget
        ? math.max(logicalWidth, _minTapTargetExtent)
        : logicalWidth;
    final targetHeight = widget.enforceMinTapTarget
        ? math.max(logicalHeight, _minTapTargetExtent)
        : logicalHeight;
    final resolvedLabel =
        widget.semanticLabel ?? AppLocalizations.of(context)?.painter ?? 'User';

    Widget interactiveAvatar = Material(
      type: MaterialType.transparency,
      shape: const CircleBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkResponse(
        onTap: _handleTap,
        customBorder: const CircleBorder(),
        containedInkWell: true,
        highlightShape: BoxShape.circle,
        radius: math.max(targetWidth, targetHeight) / 2,
        child: SizedBox(
          width: targetWidth,
          height: targetHeight,
          child: Center(child: visualAvatar),
        ),
      ),
    );

    final tooltip = widget.tooltip;
    if (tooltip != null && tooltip.trim().isNotEmpty) {
      interactiveAvatar = Tooltip(
        message: tooltip,
        child: interactiveAvatar,
      );
    }

    return Semantics(
      button: true,
      label: resolvedLabel,
      child: interactiveAvatar,
    );
  }
}
