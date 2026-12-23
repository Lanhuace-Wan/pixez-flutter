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

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/star_icon.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/er/illust_cacher.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/main.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';
import 'package:pixez/page/picture/picture_list_page.dart';
import 'package:pixez/page/picture/tag_for_illust_page.dart';
import 'package:pixez/page/series/illust_series_page.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/theme/md3_transitions.dart';
import 'package:pixez/utils/haptic_util.dart';

class IllustCard extends StatefulWidget {
  final IllustStore store;
  final List<IllustStore>? iStores;
  final bool needToBan;
  final LightingStore lightingStore;

  const IllustCard({
    super.key,
    required this.store,
    required this.lightingStore,
    this.iStores,
    this.needToBan = false,
  });

  @override
  State<IllustCard> createState() => _IllustCardState();
}

class _IllustCardState extends State<IllustCard> {
  static const Duration _kPressScaleDuration = Duration(milliseconds: 120);
  static const double _kPressedScale = 0.975;

  late IllustStore store;
  late List<IllustStore>? iStores;
  late String tag;
  late LightingStore _lightingStore;
  bool _pressed = false;

  @override
  void initState() {
    store = widget.store;
    iStores = widget.iStores;
    _lightingStore = widget.lightingStore;
    // Unique per card instance (the same illust may appear in several feeds /
    // offstage IndexedStack slots at once).
    tag = 'illust_card_${widget.store.id}_${identityHashCode(this)}';
    super.initState();
  }

  @override
  void didUpdateWidget(covariant IllustCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    store = widget.store;
    iStores = widget.iStores;
    _lightingStore = widget.lightingStore;
  }

  void _setPressed(bool value) {
    if (_pressed == value || !mounted) return;
    setState(() {
      _pressed = value;
    });
  }

  Widget _wrapPressScale(BuildContext context, Widget child) {
    final bool disableScale =
        Md3MotionPolicy.isInstant(context) ||
        Md3MotionPolicy.isReduced(context);
    if (disableScale) {
      return child;
    }
    return AnimatedScale(
      scale: _pressed ? _kPressedScale : 1.0,
      duration: _kPressScaleDuration,
      curve: AppMotion.standardDecelerate,
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);
    final bool disableScale =
        Md3MotionPolicy.isInstant(context) ||
        Md3MotionPolicy.isReduced(context);

    if (userSetting.hIsNotAllow) {
      for (int i = 0; i < store.illusts!.tags.length; i++) {
        if (store.illusts!.tags[i].name.startsWith('R-18')) {
          return _wrapPressScale(
            context,
            Card(
              margin: EdgeInsets.all(tokens.spacingXs),
              elevation: 0,
              color: colorScheme.surfaceContainerLow,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(tokens.radiusMd),
                side: userSetting.isEInkMode
                    ? BorderSide(color: colorScheme.outlineVariant, width: 1)
                    : BorderSide.none,
              ),
              child: InkWell(
                onTapDown: disableScale ? null : (_) => _setPressed(true),
                onTapUp: disableScale ? null : (_) => _setPressed(false),
                onTapCancel: disableScale ? null : () => _setPressed(false),
                onTap: () => _buildTap(context),
                onLongPress: () => _onLongPressSave(),
                child: Image.asset(Constants.no_h),
              ),
            ),
          );
        }
      }
    }
    return _wrapPressScale(context, _buildInkWell(context));
  }

  Future<void> _onLongPressSave() async {
    HapticUtil.heavy();
    if (userSetting.longPressSaveConfirm) {
      final result = await showDialog<bool>(
        context: context,
        anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
        builder: (dialogContext) {
          return AlertDialog(
            title: Text(I18n.of(dialogContext).save),
            content: Text(store.illusts?.title ?? ''),
            actions: <Widget>[
              TextButton(
                child: Text(I18n.of(dialogContext).cancel),
                onPressed: () {
                  Navigator.of(dialogContext).pop(false);
                },
              ),
              TextButton(
                child: Text(I18n.of(dialogContext).ok),
                onPressed: () {
                  Navigator.of(dialogContext).pop(true);
                },
              ),
            ],
          );
        },
      );
      if (result != true) {
        return;
      }
    }
    if (!mounted) return;
    saveStore.saveImage(store.illusts!);
    if (userSetting.starAfterSave && (store.state == 0)) {
      bool success = await store.star(
        restrict: userSetting.defaultPrivateLike ? 'private' : 'public',
      );
      if (success && userSetting.followAfterStar) {
        await store.followAfterStar();
      }
    }
  }

  /// Warms the detail page's first (hero-destination) image so the shared
  /// element lands on decoded pixels instead of a placeholder.
  void _precacheDetailHero(BuildContext context) {
    final illust = store.illusts;
    if (illust == null) return;
    try {
      precacheIllustDetailHeroImage(context, illust);
    } catch (_) {}
  }

  Future<dynamic> _buildTap(BuildContext context) {
    return Leader.pushSharedElement(
      context,
      iStores != null
          ? PictureListPage(
              iStores: iStores!,
              store: store,
              lightingStore: _lightingStore,
              heroString: tag,
            )
          : IllustLightingPage(
              id: store.illusts!.id,
              heroString: tag,
              store: store,
            ),
      rootNavigator: true,
    );
  }

  Widget cardText(BuildContext context) {
    final tokens = AppTokens.of(context);
    final labelStyle =
        (Theme.of(context).textTheme.labelSmall ?? const TextStyle(fontSize: 11))
            .copyWith(
              color: tokens.badgeOnContainer,
              fontWeight: FontWeight.w600,
              height: 1.1,
            );
    final String type = store.illusts!.type;
    if (type != 'illust') {
      final IconData? typeIcon = switch (type) {
        'ugoira' => Icons.motion_photos_on_rounded,
        'manga' => Icons.auto_stories_outlined,
        _ => null,
      };
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (typeIcon != null) ...[
            Icon(typeIcon, size: 12, color: tokens.badgeOnContainer),
            const SizedBox(width: 3),
          ],
          Text(type, style: labelStyle),
        ],
      );
    }
    if (store.illusts!.metaPages.isNotEmpty) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.layers_rounded, size: 12, color: tokens.badgeOnContainer),
          const SizedBox(width: 3),
          Text(
            store.illusts!.metaPages.length.toString(),
            style: labelStyle,
          ),
        ],
      );
    }
    return const Text('');
  }

  Widget _buildPic(String tag, bool tooLong, {double? cacheWidth}) {
    final url = switch (userSetting.feedPreviewQuality) {
      0 => store.illusts!.imageUrls.medium,
      1 => store.illusts!.imageUrls.large,
      2 =>
        store.illusts!.metaSinglePage?.originalImageUrl ??
            store.illusts!.metaPages[0].imageUrls!.original,
      _ => store.illusts!.imageUrls.medium,
    };
    final quality = IllustQualityExtension.fromValue(
      userSetting.feedPreviewQuality,
    );
    final double radius = AppTokens.of(context).radiusMd;
    return tooLong
        ? Md3SharedElement(
            tag: tag,
            closedRadius: radius,
            openRadius: 0,
            child: PixivImage(
              store.illusts!.imageUrls.squareMedium,
              fit: BoxFit.fitWidth,
              cacheWidth: cacheWidth,
            ),
          )
        : Md3SharedElement(
            tag: tag,
            closedRadius: radius,
            openRadius: 0,
            child: PixivImage(
              url,
              fit: BoxFit.fitWidth,
              cacheWidth: cacheWidth,
              cacheHeaderData: PixEzCacheHeaderData(key: tag, quality: quality),
            ),
          );
  }

  Widget _buildInkWell(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final tooLong =
        store.illusts!.height.toDouble() / store.illusts!.width.toDouble() > 3;
    final radio = (tooLong)
        ? 1.0
        : store.illusts!.width.toDouble() / store.illusts!.height.toDouble();
    final showR18Badge =
        !userSetting.hIsNotAllow && store.illusts!.xRestrict > 0;
    final showAIBadge =
        userSetting.feedAIBadge && store.illusts!.illustAIType == 2;
    final showTypeBadge =
        store.illusts!.type != 'illust' || store.illusts!.metaPages.isNotEmpty;

    return Card(
      margin: EdgeInsets.all(tokens.spacingXs),
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      color: colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(tokens.radiusMd),
        side: userSetting.isEInkMode
            ? BorderSide(color: colorScheme.outlineVariant, width: 1)
            : BorderSide.none,
      ),
      child: _buildAnimationWraper(
        context,
        Column(
          children: <Widget>[
            AspectRatio(
              aspectRatio: radio,
              child: LayoutBuilder(
                builder: (context, constraints) => Stack(
                  children: [
                    Positioned.fill(
                      child: _buildPic(
                        tag,
                        tooLong,
                        cacheWidth: constraints.maxWidth,
                      ),
                    ),
                    if (showR18Badge || showAIBadge || showTypeBadge)
                      Positioned(
                        top: tokens.spacingSm,
                        right: tokens.spacingSm,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (showR18Badge) _buildR18Badge(context),
                            if (showR18Badge && (showAIBadge || showTypeBadge))
                              SizedBox(width: tokens.spacingXs),
                            if (showAIBadge) _buildAIBadge(context),
                            if (showAIBadge && showTypeBadge)
                              SizedBox(width: tokens.spacingXs),
                            if (showTypeBadge) _buildVisibility(context),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildBottom(context),
                if (store.illusts?.series != null) ...[
                  GestureDetector(
                    onTap: () {
                      HapticUtil.selectionClick();
                      Leader.push(
                        context,
                        IllustSeriesPage(id: store.illusts!.series!.id),
                      );
                    },
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        tokens.spacingMd,
                        0,
                        tokens.spacingMd,
                        tokens.spacingSm,
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8.0,
                          vertical: 4.0,
                        ),
                        decoration: BoxDecoration(
                          color: userSetting.isEInkMode
                              ? colorScheme.surface
                              : colorScheme.primaryContainer.withValues(
                                  alpha: 0.55,
                                ),
                          borderRadius: BorderRadius.circular(tokens.radiusFull),
                          border: userSetting.isEInkMode
                              ? Border.all(
                                  color: colorScheme.outlineVariant,
                                  width: 1,
                                )
                              : null,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.collections_bookmark_outlined,
                              size: 12,
                              color: userSetting.isEInkMode
                                  ? colorScheme.onSurface
                                  : colorScheme.onPrimaryContainer,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                store.illusts?.series?.title ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: userSetting.isEInkMode
                                      ? colorScheme.onSurface
                                      : colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w600,
                                  height: 1.15,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildR18Badge(BuildContext context) {
    final tokens = AppTokens.of(context);
    final String label = store.illusts!.xRestrict == 2 ? 'R-18G' : 'R-18';
    final labelStyle =
        (Theme.of(context).textTheme.labelSmall ?? const TextStyle(fontSize: 11))
            .copyWith(
              color: tokens.onR18Badge,
              fontWeight: FontWeight.w700,
              height: 1.1,
            );
    return Container(
      decoration: BoxDecoration(
        color: userSetting.isEInkMode
            ? tokens.r18Badge
            : tokens.r18Badge.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(tokens.radiusFull),
      ),
      padding: const EdgeInsets.symmetric(vertical: 3.0, horizontal: 7.0),
      child: Text(label, style: labelStyle),
    );
  }

  Widget _buildAIBadge(BuildContext context) {
    final tokens = AppTokens.of(context);
    final labelStyle =
        (Theme.of(context).textTheme.labelSmall ?? const TextStyle(fontSize: 11))
            .copyWith(
              color: tokens.onAiBadge,
              fontWeight: FontWeight.w600,
              height: 1.1,
            );
    return Container(
      decoration: BoxDecoration(
        color: userSetting.isEInkMode
            ? tokens.aiBadge
            : tokens.aiBadge.withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(tokens.radiusFull),
      ),
      padding: const EdgeInsets.symmetric(vertical: 3.0, horizontal: 7.0),
      child: Text('AI', style: labelStyle),
    );
  }

  Widget _buildAnimationWraper(BuildContext context, Widget child) {
    final bool disableScale =
        Md3MotionPolicy.isInstant(context) ||
        Md3MotionPolicy.isReduced(context);
    return InkWell(
      onLongPress: () {
        _buildLongPressToSaveHint();
      },
      onTapDown: (_) {
        if (!disableScale) _setPressed(true);
        _precacheDetailHero(context);
      },
      onTapUp: disableScale ? null : (_) => _setPressed(false),
      onTapCancel: disableScale ? null : () => _setPressed(false),
      onTap: () {
        _buildInkTap(context, tag);
      },
      child: child,
    );
  }

  Future<void> _buildLongPressToSaveHint() async {
    if (Platform.isIOS) {
      final firstLongPress = await Prefer.getBool('first_long_press') ?? true;
      if (firstLongPress) {
        await Prefer.setBool('first_long_press', false);
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
          builder: (dialogContext) {
            return AlertDialog(
              title: Text(I18n.of(dialogContext).save),
              content: Text(I18n.of(dialogContext).media_hint),
              actions: <Widget>[
                TextButton(
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                  },
                  child: Text(I18n.of(dialogContext).ok),
                ),
              ],
            );
          },
        );
      }
    }
    if (!mounted) return;
    await _onLongPressSave();
  }

  Future<void> _buildInkTap(BuildContext context, String heroTag) async {
    HapticUtil.selectionClick();
    await Leader.pushSharedElement(
      context,
      iStores != null
          ? PictureListPage(
              heroString: heroTag,
              store: store,
              lightingStore: _lightingStore,
              iStores: iStores!,
            )
          : IllustLightingPage(
              id: store.illusts!.id,
              heroString: heroTag,
              store: store,
            ),
      rootNavigator: true,
    );
  }

  Widget _buildBottom(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              tokens.spacingMd,
              tokens.spacingSm,
              0,
              tokens.spacingSm,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  store.illusts!.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurface,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  store.illusts!.user.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.2,
                  ),
                ),
              ],
            ),
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          child: Observer(
            builder: (_) {
              return StarIcon(state: store.state);
            },
          ),
          onTap: () async {
            HapticUtil.light();
            final followedLabel = I18n.of(context).followed;
            if (userSetting.saveAfterStar && (store.state == 0)) {
              saveStore.saveImage(store.illusts!);
            }
            // TODO: 添加配置项 开关和过滤器
            final List<String>? tags;
            if (userSetting.autoTagWhenStar) {
              final filters = [RegExp(r'\d+users入り')];
              tags = store.illusts?.tags
                  .map((tag) => tag.name)
                  .where((tag) => !filters.any((regex) => regex.hasMatch(tag)))
                  .toList();
            } else {
              tags = null;
            }
            bool success = await store.star(
              restrict: userSetting.defaultPrivateLike ? 'private' : 'public',
              tags: tags,
            );
            if (success && userSetting.followAfterStar) {
              bool followSuccess = await store.followAfterStar();
              if (followSuccess) {
                AppFeedback.showMessage(
                  '${store.illusts!.user.name} $followedLabel',
                );
              }
            }
          },
          onLongPress: () async {
            HapticUtil.heavy();
            final foldableSpec = AppFoldableSpec.of(context);
            final baseConstraints = foldableSpec.modalSheetConstraints();
            final double preferredHeight =
                foldableSpec.viewportSize.height * 0.618;
            final double maxHeight = baseConstraints.maxHeight.isFinite
                ? math.min(preferredHeight, baseConstraints.maxHeight)
                : preferredHeight;
            final result = await showAppModalSheet<dynamic>(
              context: context,
              showDragHandle: false,
              constraints: BoxConstraints(
                maxWidth: baseConstraints.maxWidth,
                maxHeight: maxHeight,
              ),
              builder: (_) => SizedBox(
                height: maxHeight,
                child: TagForIllustPage(id: store.illusts!.id),
              ),
            );
            if (result is Map && result.isNotEmpty) {
              LPrinter.d(result);
              final String restrict = result['restrict'] as String;
              final List<String>? tags = result['tags'] as List<String>?;
              store.star(restrict: restrict, tags: tags, force: true);
            }
          },
        ),
      ],
    );
  }

  Widget _buildVisibility(BuildContext context) {
    final tokens = AppTokens.of(context);
    return Container(
      decoration: BoxDecoration(
        color: tokens.badgeContainer,
        borderRadius: BorderRadius.circular(tokens.radiusFull),
      ),
      padding: const EdgeInsets.symmetric(vertical: 3.0, horizontal: 7.0),
      child: cardText(context),
    );
  }
}

class TrianglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    var paint = Paint()
      ..color = Colors.yellow
      ..style = PaintingStyle.fill;

    var path = Path();
    path.moveTo(0, 0);
    path.lineTo(size.width, 0);
    path.lineTo(0, size.height);
    path.lineTo(0, 0);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) {
    return false;
  }
}
