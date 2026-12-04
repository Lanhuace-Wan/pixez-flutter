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

import 'dart:async';

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/page/saucenao/sauce_store.dart';
import 'package:pixez/theme/app_tokens.dart';

class SauceNaoPage extends StatefulWidget {
  final String? path;

  const SauceNaoPage({super.key, this.path});

  @override
  State<SauceNaoPage> createState() => _SauceNaoPageState();
}

class _SauceNaoPageState extends State<SauceNaoPage> {
  final SauceStore _store = SauceStore();
  StreamSubscription<dynamic>? _subscription;

  @override
  void dispose() {
    _subscription?.cancel();
    _store.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _subscription = _store.observableStream.listen((event) {
      if (event != null && _store.results.isNotEmpty && mounted) {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => PageView(
              children: _store.results
                  .map((element) => IllustLightingPage(id: element))
                  .toList(),
            ),
          ),
        );
      }
    });
    if (widget.path != null) {
      _store.findImage(context: context, path: widget.path);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('SauceNAO')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add_photo_alternate_outlined),
        label: Text(l10n.upload_picture),
        onPressed: () {
          _store.findImage(context: context);
        },
      ),
      body: ListView(
        padding: EdgeInsets.all(tokens.spacingLg),
        children: <Widget>[
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: tokens.spacingLg),
              child: Center(
                child: Text('SauceNAO', style: theme.textTheme.titleMedium),
              ),
            ),
          ),
          SizedBox(height: tokens.spacingMd),
          Observer(
            builder: (_) {
              if (_store.notStart) {
                return Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: EdgeInsets.all(tokens.spacingLg),
                    child: Text(
                      widget.path ?? l10n.upload_picture,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                );
              }
              return Card(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () {
                    if (_store.results.isNotEmpty) {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => PageView(
                            children: _store.results
                                .map(
                                  (element) => IllustLightingPage(id: element),
                                )
                                .toList(),
                          ),
                        ),
                      );
                    }
                  },
                  child: _store.results.isNotEmpty
                      ? ListTile(
                          leading: const Icon(Icons.image_search_outlined),
                          title: Text(
                            l10n.tap_to_show_results(
                              _store.results.length.toString(),
                            ),
                          ),
                          trailing: const Icon(Icons.chevron_right),
                        )
                      : Image.asset('assets/images/nine.jpg'),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
