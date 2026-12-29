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

  const PainterAvatar({
    Key? key,
    required this.url,
    required this.id,
    this.onTap,
    this.size,
    this.semanticLabel,
  }) : super(key: key);

  @override
  _PainterAvatarState createState() => _PainterAvatarState();
}

class _PainterAvatarState extends State<PainterAvatar> {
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
    final resolvedLabel =
        widget.semanticLabel ?? AppLocalizations.of(context)?.painter ?? 'User';

    return Semantics(
      button: true,
      label: resolvedLabel,
      child: Material(
        type: MaterialType.transparency,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkResponse(
          onTap: _handleTap,
          customBorder: const CircleBorder(),
          containedInkWell: true,
          highlightShape: BoxShape.circle,
          radius: math.max(logicalWidth, logicalHeight) / 2,
          child: SizedBox(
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
          ),
        ),
      ),
    );
  }
}
