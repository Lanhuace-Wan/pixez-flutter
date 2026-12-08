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

import 'dart:math' as math;
import 'dart:ui' show DisplayFeature, DisplayFeatureState, DisplayFeatureType;

import 'package:material_ui/material_ui.dart';

/// Canonical Material Design 3 Baseline motion tokens for PixEz.
///
/// Strictly follows MD3 Baseline easing and duration curves (no MD3 Expressive
/// spring physics) and collapses all durations to [Duration.zero] when the
/// user or platform enables reduced motion (`MediaQuery.disableAnimations`).
abstract final class AppMotion {
  // MD3 Baseline durations
  static const Duration short1 = Duration(milliseconds: 50);
  static const Duration short2 = Duration(milliseconds: 100);
  static const Duration short3 = Duration(milliseconds: 150);
  static const Duration short4 = Duration(milliseconds: 200);
  static const Duration medium1 = Duration(milliseconds: 250);
  static const Duration medium2 = Duration(milliseconds: 300);
  static const Duration medium3 = Duration(milliseconds: 350);
  static const Duration medium4 = Duration(milliseconds: 400);
  static const Duration long1 = Duration(milliseconds: 450);
  static const Duration long2 = Duration(milliseconds: 500);

  // MD3 Baseline easing curves
  static const Curve standard = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve standardDecelerate = Cubic(0.0, 0.0, 0.0, 1.0);
  static const Curve standardAccelerate = Cubic(0.3, 0.0, 1.0, 1.0);
  static const Curve emphasized = Curves.easeInOutCubicEmphasized;
  static const Curve emphasizedDecelerate = Cubic(0.05, 0.7, 0.1, 1.0);
  static const Curve emphasizedAccelerate = Cubic(0.3, 0.0, 0.8, 0.15);

  /// Fluent-safe check for platform reduced-motion preference.
  static bool isReducedMotion(BuildContext context) {
    return MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  /// Resolves [base] to [Duration.zero] when reduced motion is active.
  static Duration resolve(BuildContext context, Duration base) {
    return isReducedMotion(context) ? Duration.zero : base;
  }

  /// Alias for [resolve] matching MD3 motion token call sites.
  static Duration duration(BuildContext context, Duration base) {
    return resolve(context, base);
  }

  /// Canonical MD3 Baseline modal bottom sheet animation style, collapsing to
  /// [AnimationStyle.noAnimation] under reduced motion.
  static AnimationStyle sheetAnimationStyle(BuildContext context) {
    if (isReducedMotion(context)) {
      return AnimationStyle.noAnimation;
    }
    return const AnimationStyle(
      duration: medium3,
      reverseDuration: short4,
      curve: emphasizedDecelerate,
      reverseCurve: emphasizedAccelerate,
    );
  }
}

/// High-level adaptive posture classification spanning standard MD3 breakpoints
/// and foldable dual-pane / tabletop device states.
enum AppFoldablePosture {
  /// Compact single-pane width (`< 600dp`, no active separating hinge).
  compact,

  /// Medium width (`600–839dp`, flat or non-half-opened).
  medium,

  /// Expanded width (`>= 840dp`, flat without a separating hinge).
  expanded,

  /// Two-pane side-by-side foldable posture (vertical `postureHalfOpened` fold
  /// or physical vertical `DisplayFeatureType.hinge`).
  book,

  /// Split top/bottom posture (horizontal `postureHalfOpened` fold or physical
  /// horizontal `DisplayFeatureType.hinge`).
  tabletop,
}

/// Orientation of an active separating [DisplayFeature], if any.
enum AppHingeAxis { none, vertical, horizontal }

/// Immutable geometry & adaptive layout descriptor resolved from viewport size,
/// [DisplayFeature]s, and safe-area padding.
///
/// Always obtain via [AppFoldableSpec.of] or [AppFoldableSpec.resolve]. Safe to
/// call inside `FluentApp` or minimal widget trees without a `MediaQuery` or
/// Material `Theme`.
@immutable
class AppFoldableSpec {
  const AppFoldableSpec({
    required this.viewportSize,
    required this.posture,
    required this.hingeAxis,
    required this.hingeBounds,
    required this.leftPaneWidth,
    required this.rightPaneWidth,
    required this.hingeGapWidth,
    required this.topPaneHeight,
    required this.bottomPaneHeight,
    required this.safePadding,
    required this.allowExtendedRail,
    required this.preferTwoPane,
    required this.dialogAnchorPoint,
  });

  /// Canonical MD3 breakpoint widths.
  static const double compactMaxWidth = 600.0;
  static const double expandedMinWidth = 840.0;

  /// Fallback spec used when no [MediaQuery] is mounted in the widget tree.
  static const AppFoldableSpec fallback = AppFoldableSpec(
    viewportSize: Size(360.0, 800.0),
    posture: AppFoldablePosture.compact,
    hingeAxis: AppHingeAxis.none,
    hingeBounds: null,
    leftPaneWidth: 360.0,
    rightPaneWidth: 0.0,
    hingeGapWidth: 0.0,
    topPaneHeight: 800.0,
    bottomPaneHeight: 0.0,
    safePadding: EdgeInsets.zero,
    allowExtendedRail: false,
    preferTwoPane: false,
    dialogAnchorPoint: null,
  );

  final Size viewportSize;
  final AppFoldablePosture posture;
  final AppHingeAxis hingeAxis;
  final Rect? hingeBounds;

  /// Usable left/start pane width (after subtracting visual crease/hinge gap).
  final double leftPaneWidth;

  /// Usable right/end pane width (after subtracting visual crease/hinge gap).
  final double rightPaneWidth;

  /// Effective visual hinge/crease gap (in dp). For zero-width seamless OLED
  /// `DisplayFeatureType.fold` seams, reserves a symmetric gutter so text and
  /// dividers never collide with the physical fold valley.
  final double hingeGapWidth;

  /// Usable upper pane height (in tabletop mode, above the horizontal hinge).
  final double topPaneHeight;

  /// Usable lower pane height (in tabletop mode, below the horizontal hinge).
  final double bottomPaneHeight;

  final EdgeInsets safePadding;

  /// Whether an extended `NavigationRail` (`220dp`) fits comfortably without
  /// crowding the start pane against a vertical hinge.
  final bool allowExtendedRail;

  /// Whether master-detail / two-pane layouts are recommended.
  final bool preferTwoPane;

  /// Preferred anchor point for dialogs and modal sheets so Flutter's
  /// [DisplayFeatureSubScreen] avoids bisecting a hinge. `null` when flat.
  final Offset? dialogAnchorPoint;

  bool get isCompact => posture == AppFoldablePosture.compact;
  bool get isMedium => posture == AppFoldablePosture.medium;
  bool get isExpanded => posture == AppFoldablePosture.expanded;
  bool get isBookMode => posture == AppFoldablePosture.book;
  bool get isTabletop => posture == AppFoldablePosture.tabletop;

  bool get hasVerticalHinge => hingeAxis == AppHingeAxis.vertical;
  bool get hasHorizontalHinge => hingeAxis == AppHingeAxis.horizontal;
  bool get hasHinge => hingeAxis != AppHingeAxis.none;

  /// Whether wide artwork/detail screens should prefer a side-by-side split
  /// (includes wide landscape medium foldables such as `751x475dp`).
  bool get preferArtworkTwoPane {
    if (isTabletop) return false;
    if (preferTwoPane) return true;
    return viewportSize.width >= 640.0 &&
        viewportSize.width >= viewportSize.height * 0.85;
  }

  /// Resolves the preferred modal anchor point for a specific [textDirection].
  Offset? preferredModalAnchorPoint(TextDirection textDirection) {
    final Rect? bounds = hingeBounds;
    if (bounds == null || !hasHinge) return null;
    if (hasVerticalHinge) {
      if (textDirection == TextDirection.rtl) {
        return Offset(leftPaneWidth / 2.0, viewportSize.height / 2.0);
      }
      final double rightStart = math.min(viewportSize.width, bounds.right);
      final double rightCenter =
          rightStart + math.max(0.0, viewportSize.width - rightStart) / 2.0;
      return Offset(rightCenter, viewportSize.height / 2.0);
    }
    final double bottomStart = math.min(viewportSize.height, bounds.bottom);
    final double bottomCenter =
        bottomStart + math.max(0.0, viewportSize.height - bottomStart) / 2.0;
    return Offset(viewportSize.width / 2.0, bottomCenter);
  }

  /// Computes hinge-safe [BoxConstraints] for modal bottom sheets so sheets
  /// never stretch across a vertical hinge or overflow a tabletop bottom pane.
  BoxConstraints modalSheetConstraints({double maxWidth = 640.0}) {
    final double widthCap;
    if (hasVerticalHinge) {
      final double subScreenWidth = math.max(leftPaneWidth, rightPaneWidth);
      widthCap = subScreenWidth > 0
          ? math.min(maxWidth, subScreenWidth)
          : maxWidth;
    } else if (viewportSize.width > 0) {
      widthCap = math.min(maxWidth, viewportSize.width);
    } else {
      widthCap = maxWidth;
    }

    if (isTabletop && bottomPaneHeight > 0) {
      final double availableBottom = math.max(
        200.0,
        bottomPaneHeight - safePadding.bottom,
      );
      return BoxConstraints(
        maxWidth: widthCap,
        maxHeight: availableBottom,
      );
    }

    return BoxConstraints(maxWidth: widthCap);
  }

  /// Fluent-safe lookup from [BuildContext]. Never throws even when mounted
  /// under `FluentApp` or a bare `Directionality` without `MediaQuery`.
  static AppFoldableSpec of(BuildContext context) {
    final MediaQueryData? mq = MediaQuery.maybeOf(context);
    if (mq == null || mq.size.isEmpty) {
      return fallback;
    }
    final TextDirection textDirection =
        Directionality.maybeOf(context) ?? TextDirection.ltr;
    return resolve(
      mq.size,
      mq.displayFeatures,
      mq.padding,
      textDirection,
    );
  }

  /// Pure deterministic resolver for all 5 foldable & MD3 window postures.
  ///
  /// When resolving for a sub-pane offset from the window origin (such as
  /// content positioned to the right of a [NavigationRail]), supply
  /// [localOffsetX] and/or [localOffsetY] in logical pixels so global
  /// [displayFeatures] bounds are translated into the local pane's coordinate
  /// space and out-of-bounds features are ignored before hinge resolution.
  static AppFoldableSpec resolve(
    Size size, [
    List<DisplayFeature> displayFeatures = const <DisplayFeature>[],
    EdgeInsets safePadding = EdgeInsets.zero,
    TextDirection textDirection = TextDirection.ltr,
    double localOffsetX = 0.0,
    double localOffsetY = 0.0,
  ]) {
    final double width = size.width.isFinite && size.width > 0
        ? size.width
        : fallback.viewportSize.width;
    final double height = size.height.isFinite && size.height > 0
        ? size.height
        : fallback.viewportSize.height;
    final Size normalizedSize = Size(width, height);

    final List<DisplayFeature> effectiveFeatures;
    if (localOffsetX != 0.0 || localOffsetY != 0.0) {
      final Offset shift = Offset(-localOffsetX, -localOffsetY);
      effectiveFeatures = <DisplayFeature>[];
      for (final DisplayFeature feature in displayFeatures) {
        final Rect shifted = feature.bounds.shift(shift);
        final bool completelyOutside =
            shifted.right < 0.0 ||
            shifted.left > width ||
            shifted.bottom < 0.0 ||
            shifted.top > height ||
            (shifted.width > 0.0 &&
                (shifted.right <= 0.0 || shifted.left >= width)) ||
            (shifted.height > 0.0 &&
                (shifted.bottom <= 0.0 || shifted.top >= height));
        if (!completelyOutside) {
          effectiveFeatures.add(
            DisplayFeature(
              bounds: shifted,
              type: feature.type,
              state: feature.state,
            ),
          );
        }
      }
    } else {
      effectiveFeatures = displayFeatures;
    }

    final DisplayFeature? verticalFeature = _findSeparatingFeature(
      normalizedSize,
      effectiveFeatures,
      vertical: true,
    );
    final DisplayFeature? horizontalFeature = _findSeparatingFeature(
      normalizedSize,
      effectiveFeatures,
      vertical: false,
    );

    // 1. Horizontal tabletop posture (`postureHalfOpened` or physical hinge).
    if (horizontalFeature != null) {
      final bool isPhysicalHinge =
          horizontalFeature.type == DisplayFeatureType.hinge &&
          horizontalFeature.bounds.height > 0;
      final bool isHalfOpened =
          horizontalFeature.state == DisplayFeatureState.postureHalfOpened;
      if (isHalfOpened || isPhysicalHinge) {
        final double rawTop = horizontalFeature.bounds.top.clamp(0.0, height);
        final double rawBottom = (height - horizontalFeature.bounds.bottom)
            .clamp(0.0, height);
        if (rawTop >= 160.0 && rawBottom >= 160.0) {
          final double rawGap = horizontalFeature.bounds.height.clamp(
            0.0,
            height,
          );
          final double effectiveGap = rawGap >= 16.0
              ? rawGap
              : math.min(16.0, height * 0.04);
          final double extraEachSide = math.max(
            0.0,
            (effectiveGap - rawGap) / 2.0,
          );
          final double topPane = math.max(0.0, rawTop - extraEachSide);
          final double bottomPane = math.max(0.0, rawBottom - extraEachSide);
          final double bottomStart = math.min(
            height,
            horizontalFeature.bounds.bottom,
          );
          final Offset anchor = Offset(
            width / 2.0 + localOffsetX,
            bottomStart +
                math.max(0.0, height - bottomStart) / 2.0 +
                localOffsetY,
          );
          return AppFoldableSpec(
            viewportSize: normalizedSize,
            posture: AppFoldablePosture.tabletop,
            hingeAxis: AppHingeAxis.horizontal,
            hingeBounds: horizontalFeature.bounds,
            leftPaneWidth: width,
            rightPaneWidth: 0.0,
            hingeGapWidth: effectiveGap,
            topPaneHeight: topPane,
            bottomPaneHeight: bottomPane,
            safePadding: safePadding,
            allowExtendedRail: false,
            preferTwoPane: false,
            dialogAnchorPoint: anchor,
          );
        }
      }
    }

    // 2. Vertical fold/hinge posture (Book mode or hinged Medium/Expanded).
    if (verticalFeature != null) {
      final bool isPhysicalHinge =
          verticalFeature.type == DisplayFeatureType.hinge;
      final bool isHalfOpened =
          verticalFeature.state == DisplayFeatureState.postureHalfOpened;
      final double rawLeft = verticalFeature.bounds.left.clamp(0.0, width);
      final double rawRight = (width - verticalFeature.bounds.right).clamp(
        0.0,
        width,
      );
      final double minPaneFloor = (isPhysicalHinge || isHalfOpened)
          ? 200.0
          : 260.0;

      if (rawLeft >= minPaneFloor && rawRight >= minPaneFloor) {
        final double rawGap = verticalFeature.bounds.width.clamp(0.0, width);
        final double effectiveGap = rawGap >= 16.0
            ? rawGap
            : math.min(20.0, width * 0.05);
        final double extraEachSide = math.max(
          0.0,
          (effectiveGap - rawGap) / 2.0,
        );
        final double leftPane = math.max(0.0, rawLeft - extraEachSide);
        final double rightPane = math.max(0.0, rawRight - extraEachSide);

        final AppFoldablePosture posture;
        if (isHalfOpened || isPhysicalHinge) {
          posture = AppFoldablePosture.book;
        } else if (width >= expandedMinWidth) {
          posture = AppFoldablePosture.expanded;
        } else if (width >= compactMaxWidth) {
          posture = AppFoldablePosture.medium;
        } else {
          posture = AppFoldablePosture.compact;
        }

        final Offset anchor = textDirection == TextDirection.rtl
            ? Offset(
                leftPane / 2.0 + localOffsetX,
                height / 2.0 + localOffsetY,
              )
            : Offset(
                math.min(width, verticalFeature.bounds.right) +
                    math.max(0.0, width - verticalFeature.bounds.right) / 2.0 +
                    localOffsetX,
                height / 2.0 + localOffsetY,
              );

        return AppFoldableSpec(
          viewportSize: normalizedSize,
          posture: posture,
          hingeAxis: AppHingeAxis.vertical,
          hingeBounds: verticalFeature.bounds,
          leftPaneWidth: leftPane,
          rightPaneWidth: rightPane,
          hingeGapWidth: effectiveGap,
          topPaneHeight: height,
          bottomPaneHeight: 0.0,
          safePadding: safePadding,
          allowExtendedRail: false,
          preferTwoPane: true,
          dialogAnchorPoint: anchor,
        );
      }
    }

    // 3. Flat / standard MD3 Window Size Class breakpoints.
    if (width >= expandedMinWidth) {
      return AppFoldableSpec(
        viewportSize: normalizedSize,
        posture: AppFoldablePosture.expanded,
        hingeAxis: AppHingeAxis.none,
        hingeBounds: null,
        leftPaneWidth: width / 2.0,
        rightPaneWidth: width / 2.0,
        hingeGapWidth: 0.0,
        topPaneHeight: height,
        bottomPaneHeight: 0.0,
        safePadding: safePadding,
        allowExtendedRail: true,
        preferTwoPane: true,
        dialogAnchorPoint: null,
      );
    }

    if (width >= compactMaxWidth) {
      return AppFoldableSpec(
        viewportSize: normalizedSize,
        posture: AppFoldablePosture.medium,
        hingeAxis: AppHingeAxis.none,
        hingeBounds: null,
        leftPaneWidth: width,
        rightPaneWidth: 0.0,
        hingeGapWidth: 0.0,
        topPaneHeight: height,
        bottomPaneHeight: 0.0,
        safePadding: safePadding,
        allowExtendedRail: false,
        preferTwoPane: false,
        dialogAnchorPoint: null,
      );
    }

    return AppFoldableSpec(
      viewportSize: normalizedSize,
      posture: AppFoldablePosture.compact,
      hingeAxis: AppHingeAxis.none,
      hingeBounds: null,
      leftPaneWidth: width,
      rightPaneWidth: 0.0,
      hingeGapWidth: 0.0,
      topPaneHeight: height,
      bottomPaneHeight: 0.0,
      safePadding: safePadding,
      allowExtendedRail: false,
      preferTwoPane: false,
      dialogAnchorPoint: null,
    );
  }

  /// Unified, width-driven waterfall grid column count calculator.
  ///
  /// - When [adapt] is `true`, divides [availableWidth] by [adaptWidth]
  ///   (clamped `[50, 2160]`).
  /// - Otherwise, if [userOverride] is provided (`> 0`), respects it directly
  ///   (clamped `[minColumns, maxColumns]`).
  /// - Otherwise, automatically scales columns to [availableWidth]:
  ///   `<560 -> 2`, `560..839 -> 3`, `840..1119 -> 4`, `>=1120 -> 5`.
  static int waterfallCrossAxisCount(
    double availableWidth, {
    int? userOverride,
    bool adapt = false,
    int adaptWidth = 200,
    int minColumns = 1,
    int maxColumns = 8,
  }) {
    final int safeMin = math.max(1, minColumns);
    final int safeMax = math.max(safeMin, maxColumns);
    if (!availableWidth.isFinite || availableWidth <= 0) {
      return 2.clamp(safeMin, safeMax);
    }
    if (adapt) {
      final double clampedStep = adaptWidth.toDouble().clamp(50.0, 2160.0);
      return (availableWidth / clampedStep).floor().clamp(safeMin, safeMax);
    }
    if (userOverride != null && userOverride > 0) {
      return userOverride.clamp(safeMin, safeMax);
    }
    final int autoCount;
    if (availableWidth >= 1120.0) {
      autoCount = 5;
    } else if (availableWidth >= 840.0) {
      autoCount = 4;
    } else if (availableWidth >= 560.0) {
      autoCount = 3;
    } else {
      autoCount = 2;
    }
    return autoCount.clamp(safeMin, safeMax);
  }

  /// Convenience resolver for feed grids backed by `userSetting` preferences.
  ///
  /// When the user has not enabled `adapt` and keeps the default 2-column
  /// portrait setting on unfolded screens (`>= 560dp`), scales up smoothly to
  /// avoid oversized 2-column cards while honoring explicit custom counts.
  static int resolveFeedCrossAxisCount({
    required double availableWidth,
    required bool adapt,
    required int adaptWidth,
    required int fixedCount,
    bool scaleDefaultTwoColumnOnWide = true,
  }) {
    if (adapt) {
      return waterfallCrossAxisCount(
        availableWidth,
        adapt: true,
        adaptWidth: adaptWidth,
      );
    }
    if (scaleDefaultTwoColumnOnWide &&
        fixedCount == 2 &&
        availableWidth >= 560.0) {
      return waterfallCrossAxisCount(availableWidth);
    }
    return waterfallCrossAxisCount(availableWidth, userOverride: fixedCount);
  }

  static DisplayFeature? _findSeparatingFeature(
    Size viewportSize,
    List<DisplayFeature> features, {
    required bool vertical,
  }) {
    for (final DisplayFeature feature in features) {
      if (feature.type != DisplayFeatureType.hinge &&
          feature.type != DisplayFeatureType.fold) {
        continue;
      }
      final Rect bounds = feature.bounds;
      if (vertical) {
        final bool isVertical =
            bounds.height > bounds.width &&
            bounds.height >= viewportSize.height * 0.5 &&
            bounds.left > 0.0 &&
            bounds.right < viewportSize.width;
        if (isVertical) return feature;
      } else {
        final bool isHorizontal =
            bounds.width > bounds.height &&
            bounds.width >= viewportSize.width * 0.5 &&
            bounds.top > 0.0 &&
            bounds.bottom < viewportSize.height;
        if (isHorizontal) return feature;
      }
    }
    return null;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is AppFoldableSpec &&
        other.viewportSize == viewportSize &&
        other.posture == posture &&
        other.hingeAxis == hingeAxis &&
        other.hingeBounds == hingeBounds &&
        other.leftPaneWidth == leftPaneWidth &&
        other.rightPaneWidth == rightPaneWidth &&
        other.hingeGapWidth == hingeGapWidth &&
        other.topPaneHeight == topPaneHeight &&
        other.bottomPaneHeight == bottomPaneHeight &&
        other.safePadding == safePadding &&
        other.allowExtendedRail == allowExtendedRail &&
        other.preferTwoPane == preferTwoPane &&
        other.dialogAnchorPoint == dialogAnchorPoint;
  }

  @override
  int get hashCode => Object.hash(
    viewportSize,
    posture,
    hingeAxis,
    hingeBounds,
    leftPaneWidth,
    rightPaneWidth,
    hingeGapWidth,
    topPaneHeight,
    bottomPaneHeight,
    safePadding,
    allowExtendedRail,
    preferTwoPane,
    dialogAnchorPoint,
  );
}

/// Centers readable form/settings/detail content within a comfortable MD3
/// [maxWidth] while keeping an invariant widget ancestry across live fold and
/// unfold transitions (preventing unnecessary child remounts).
class AppReadableContainer extends StatelessWidget {
  const AppReadableContainer({
    super.key,
    required this.child,
    this.maxWidth = 720.0,
    this.padding,
    this.alignment = Alignment.topCenter,
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry? padding;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    final Widget content = padding != null
        ? Padding(padding: padding!, child: child)
        : child;
    return Align(
      alignment: alignment,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: content,
      ),
    );
  }
}

/// Active display mode resolved by [AppAdaptiveTwoPane].
enum AppTwoPaneMode { single, sideBySide, tabletop }

/// Hinge-aware adaptive two-pane container supporting single-pane, side-by-side
/// (Book / Expanded), and Tabletop (horizontal split) layouts with an invariant
/// [Flex] ancestry so [primary] never unmounts during live fold <-> unfold.
class AppAdaptiveTwoPane extends StatelessWidget {
  const AppAdaptiveTwoPane({
    super.key,
    required this.primary,
    this.secondary,
    this.spec,
    this.primaryRatio = 0.5,
    this.allowTabletop = true,
    this.forceSinglePane = false,
    this.forceTwoPane = false,
    this.showDivider = true,
    this.divider,
    this.animationDuration = AppMotion.medium1,
  });

  final Widget primary;
  final Widget? secondary;

  /// Optional pre-resolved spec; defaults to [AppFoldableSpec.of].
  final AppFoldableSpec? spec;

  /// Primary pane proportion (`0.25 .. 0.75`) when no physical hinge dictates
  /// exact pane widths.
  final double primaryRatio;

  /// Whether horizontal `postureHalfOpened` splits top ([primary]) and bottom
  /// ([secondary]).
  final bool allowTabletop;

  /// Forces single-pane rendering (displaying [primary] full-bleed).
  final bool forceSinglePane;

  /// Forces side-by-side two-pane rendering (when [secondary] is non-null and
  /// [forceSinglePane] is `false`), useful when a pane inside a navigation rail
  /// is slightly narrower than [AppFoldableSpec.expandedMinWidth] while the
  /// outer window is wide enough for two columns.
  final bool forceTwoPane;

  /// Whether to render a subtle 1dp hairline divider in the hinge/pane gutter.
  final bool showDivider;

  /// Custom divider widget placed between panes when two-pane is active.
  final Widget? divider;

  /// Duration for smooth pane ratio adjustments (collapses to [Duration.zero]
  /// when reduced motion is active).
  final Duration animationDuration;

  AppTwoPaneMode _resolveMode(AppFoldableSpec resolved) {
    if (forceSinglePane || secondary == null) {
      return AppTwoPaneMode.single;
    }
    if (allowTabletop && resolved.isTabletop) {
      return AppTwoPaneMode.tabletop;
    }
    if (forceTwoPane || resolved.preferTwoPane) {
      return AppTwoPaneMode.sideBySide;
    }
    return AppTwoPaneMode.single;
  }

  Color _dividerColor(BuildContext context) {
    final bool hasTheme =
        context.findAncestorWidgetOfExactType<Theme>() != null;
    if (hasTheme) {
      return Theme.of(context).colorScheme.outlineVariant;
    }
    return const Color(0xFFCAC4D0);
  }

  @override
  Widget build(BuildContext context) {
    final AppFoldableSpec resolved = spec ?? AppFoldableSpec.of(context);
    final AppTwoPaneMode mode = _resolveMode(resolved);
    final Duration duration = AppMotion.resolve(context, animationDuration);

    final Axis axis = mode == AppTwoPaneMode.sideBySide
        ? Axis.horizontal
        : Axis.vertical;

    double targetRatio = primaryRatio.clamp(0.25, 0.75);
    double gap = 0.0;

    if (mode == AppTwoPaneMode.sideBySide) {
      if (resolved.hasVerticalHinge &&
          resolved.leftPaneWidth + resolved.rightPaneWidth > 0) {
        targetRatio =
            resolved.leftPaneWidth /
            (resolved.leftPaneWidth + resolved.rightPaneWidth);
        gap = resolved.hingeGapWidth;
      } else if (showDivider || divider != null) {
        gap = 1.0;
      }
    } else if (mode == AppTwoPaneMode.tabletop) {
      if (resolved.topPaneHeight + resolved.bottomPaneHeight > 0) {
        targetRatio =
            resolved.topPaneHeight /
            (resolved.topPaneHeight + resolved.bottomPaneHeight);
      }
      gap = resolved.hingeGapWidth;
    }

    final Widget gapChild;
    if (mode == AppTwoPaneMode.single) {
      gapChild = const SizedBox.shrink();
    } else if (divider != null) {
      gapChild = SizedBox(
        width: axis == Axis.horizontal ? (gap > 0 ? gap : null) : null,
        height: axis == Axis.vertical ? (gap > 0 ? gap : null) : null,
        child: Center(child: divider),
      );
    } else if (showDivider) {
      final Color lineColor = _dividerColor(context);
      gapChild = SizedBox(
        width: axis == Axis.horizontal ? math.max(1.0, gap) : double.infinity,
        height: axis == Axis.vertical ? math.max(1.0, gap) : double.infinity,
        child: Center(
          child: ColoredBox(
            color: lineColor,
            child: SizedBox(
              width: axis == Axis.horizontal ? 1.0 : double.infinity,
              height: axis == Axis.vertical ? 1.0 : double.infinity,
            ),
          ),
        ),
      );
    } else {
      gapChild = SizedBox(
        width: axis == Axis.horizontal ? gap : 0.0,
        height: axis == Axis.vertical ? gap : 0.0,
      );
    }

    final bool isSingle = mode == AppTwoPaneMode.single || secondary == null;
    final double resolvedEndRatio = isSingle ? 1.0 : targetRatio;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: resolvedEndRatio),
      duration: isSingle ? Duration.zero : duration,
      curve: AppMotion.emphasizedDecelerate,
      builder: (BuildContext context, double animatedRatio, Widget? _) {
        final int primaryFlex = isSingle
            ? 1000
            : (animatedRatio * 1000).round().clamp(1, 999);
        final int secondaryFlex = (1000 - primaryFlex).clamp(1, 999);
        return Flex(
          direction: axis,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(flex: primaryFlex, child: primary),
            gapChild,
            if (isSingle)
              const SizedBox.shrink()
            else
              Expanded(flex: secondaryFlex, child: secondary!),
          ],
        );
      },
    );
  }
}
