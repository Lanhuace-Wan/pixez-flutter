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
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/picture/illust_store.dart';

/// Side-by-side artwork detail wrapper retained for source compatibility.
///
/// Delegates to the unified foldable-aware [IllustLightingPage] so external
/// [IllustStore] ownership, vertical hinge snapping, clamped drag splits,
/// pane-accurate image sizing, and responsive grids stay in sync.
class IllustRowPage extends StatelessWidget {
  final int id;
  final String? heroString;
  final IllustStore? store;
  final GestureDragEndCallback? onHorizontalDragEnd;

  const IllustRowPage({
    Key? key,
    required this.id,
    this.heroString,
    this.store,
    this.onHorizontalDragEnd,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return IllustLightingPage(
      id: id,
      heroString: heroString,
      store: store,
      onHorizontalDragEnd: onHorizontalDragEnd,
      forcedLayoutMode: IllustDetailLayoutMode.sideBySide,
    );
  }
}
