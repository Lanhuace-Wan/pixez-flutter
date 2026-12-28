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
import 'package:pixez/i18n.dart';

class BookmarkTagFilterChip extends StatelessWidget {
  final String? currentTag;
  final VoidCallback onPressed;

  const BookmarkTagFilterChip({
    super.key,
    required this.currentTag,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final hasTag = currentTag != null && currentTag!.isNotEmpty;
    return FilterChip(
      selected: hasTag,
      showCheckmark: false,
      avatar: const Icon(Icons.tag, size: 18),
      label: Text(hasTag ? currentTag! : I18n.of(context).all),
      onSelected: (_) => onPressed(),
    );
  }
}
