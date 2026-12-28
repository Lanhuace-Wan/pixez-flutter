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

import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:url_launcher/url_launcher_string.dart';

const String photoPickerTypeSelectedKey = "photo_picker_type_selected";

/// Shows a one-time Material Design 3 dialog on Android letting the user choose
/// whether to use the system Photo Picker before selecting an image.
Future<void> ensureAndroidPhotoPickerPreference(
  BuildContext context, {
  @visibleForTesting bool? isAndroidOverride,
}) async {
  final isAndroid = isAndroidOverride ?? Platform.isAndroid;
  if (!isAndroid || !context.mounted) return;
  final skipAlert = Prefer.getBool(photoPickerTypeSelectedKey) ?? false;
  if (skipAlert) return;

  await showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        content: Observer(
          builder: (observerContext) {
            return SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.photo_album),
              onChanged: (bool value) async {
                await userSetting.setImagePickerType(value ? 1 : 0);
              },
              title: InkWell(
                child: Text(I18n.of(observerContext).photo_picker),
                onTap: () {
                  launchUrlString(
                    "https://developer.android.com/training/data-storage/shared/photopicker",
                  );
                },
              ),
              subtitle: Text(I18n.of(observerContext).photo_picker_subtitle),
              value: userSetting.imagePickerType == 1,
            );
          },
        ),
        actions: [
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
  await Prefer.setBool(photoPickerTypeSelectedKey, true);
}
