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
import 'package:pixez/component/fullscreen_motion.dart';
import 'package:pixez/utils/motion_util.dart';

/// Collapses top chrome (such as an [AppBar]) smoothly using [ClipRect] and
/// [AnimatedAlign] so its children keep their intrinsic layout height and slide
/// out cleanly without clipping or overflow errors.
class CollapsibleChromeBar extends StatelessWidget {
  final bool collapsed;
  final Widget child;
  final Duration enterDuration;
  final Duration exitDuration;
  final Curve enterCurve;
  final Curve exitCurve;

  const CollapsibleChromeBar({
    super.key,
    required this.collapsed,
    required this.child,
    this.enterDuration = FullscreenMotionTokens.enterDuration,
    this.exitDuration = FullscreenMotionTokens.exitDuration,
    this.enterCurve = FullscreenMotionTokens.enterCurve,
    this.exitCurve = FullscreenMotionTokens.exitCurve,
  });

  @override
  Widget build(BuildContext context) {
    return ChromeVisibilityGate(
      hidden: collapsed,
      child: ClipRect(
        child: AnimatedAlign(
          alignment: Alignment.bottomCenter,
          heightFactor: collapsed ? 0.0 : 1.0,
          duration: MotionUtil.resolveDuration(
            context,
            collapsed ? exitDuration : enterDuration,
          ),
          curve: collapsed ? exitCurve : enterCurve,
          child: child,
        ),
      ),
    );
  }
}
