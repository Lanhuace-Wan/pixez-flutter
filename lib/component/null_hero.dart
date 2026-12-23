/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'package:material_ui/material_ui.dart';
import 'package:pixez/theme/md3_shared_element.dart';
import 'package:pixez/theme/md3_transitions.dart';

/// Legacy nullable-tag Hero wrapper, now backed by [Md3SharedElement]
/// (arc flight, source-first shuttle, radius & circular shape morph).
///
/// Returns the plain [child] when [tag] is null, under E-Ink, the in-app
/// "no transition animations" switch, or OS reduce-motion.
class NullHero extends StatelessWidget {
  final String? tag;
  final Widget child;
  final double closedRadius;
  final double openRadius;
  final BoxShape shape;
  final BoxFit fit;

  const NullHero({
    Key? key,
    this.tag,
    required this.child,
    this.closedRadius = 12.0,
    this.openRadius = 0.0,
    this.shape = BoxShape.rectangle,
    this.fit = BoxFit.cover,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (tag == null ||
        Md3MotionPolicy.isInstant(context) ||
        Md3MotionPolicy.isReduced(context)) {
      return child;
    }
    return Md3SharedElement(
      tag: tag,
      closedRadius: closedRadius,
      openRadius: openRadius,
      shape: shape,
      fit: fit,
      child: child,
    );
  }
}
