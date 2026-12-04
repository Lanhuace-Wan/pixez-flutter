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
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/shield/shield_page.dart';
import 'package:pixez/theme/app_tokens.dart';

class BanPage extends StatefulWidget {
  final String name;
  final VoidCallback? onPressed;

  const BanPage({super.key, required this.name, this.onPressed});

  @override
  State<BanPage> createState() => _BanPageState();
}

class _BanPageState extends State<BanPage> {
  @override
  Widget build(BuildContext context) {
    final tokens = AppTokens.of(context);
    final i18n = I18n.of(context);

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0.0,
        scrolledUnderElevation: 0.0,
      ),
      extendBody: true,
      extendBodyBehindAppBar: true,
      body: AppEmptyState(
        icon: Icons.visibility_off_outlined,
        title: i18n.shield_message(widget.name),
        action: Wrap(
          spacing: tokens.spacingSm,
          runSpacing: tokens.spacingSm,
          alignment: WrapAlignment.center,
          children: [
            FilledButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (BuildContext context) => ShieldPage(),
                  ),
                );
              },
              child: Text(i18n.shielding_settings),
            ),
            FilledButton.tonal(
              onPressed: () {
                widget.onPressed?.call();
              },
              child: Text(i18n.temporarily_visible),
            ),
          ],
        ),
      ),
    );
  }
}
