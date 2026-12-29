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

import 'package:device_info_plus/device_info_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_displaymode/flutter_displaymode.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pixez/document_plugin.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez_open_settings/pixez_open_settings.dart';
import 'package:pixez/page/directory/save_mode_choice_page.dart';
import 'package:pixez/page/hello/setting/save_eval_page.dart';
import 'package:pixez/page/hello/setting/save_format_page.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:url_launcher/url_launcher_string.dart';

class PlatformPage extends StatefulWidget {
  @override
  _PlatformPageState createState() => _PlatformPageState();
}

class _PlatformPageState extends State<PlatformPage> {
  String path = "";
  List<DisplayMode> modes = <DisplayMode>[];
  DisplayMode? selected;

  @override
  void initState() {
    super.initState();
    initVoid();
  }

  Future<void> fetchModes() async {
    try {
      var modeList = await FlutterDisplayMode.supported;
      if (mounted) {
        setState(() {
          modes = modeList;
        });
      }

      /// On OnePlus 7 Pro:
      /// #1 1080x2340 @ 60Hz
      /// #2 1080x2340 @ 90Hz
      /// #3 1440x3120 @ 90Hz
      /// #4 1440x3120 @ 60Hz

      /// On OnePlus 8 Pro:
      /// #1 1080x2376 @ 60Hz
      /// #2 1440x3168 @ 120Hz
      /// #3 1440x3168 @ 60Hz
      /// #4 1080x2376 @ 120Hz
      final preferred = await FlutterDisplayMode.preferred;
      if (mounted) {
        setState(() {
          selected = preferred;
        });
      }
    } on PlatformException catch (e) {
      debugPrint(e.toString());

      /// e.code =>
      /// noAPI - No API support. Only Marshmallow and above.
      /// noActivity - Activity is not available. Probably app is in background
    } catch (_) {}
  }

  initVoid() async {
    try {
      PackageInfo packageInfo = await PackageInfo.fromPlatform();
      if (mounted) {
        setState(() {
          version = packageInfo.version;
        });
      }
    } catch (_) {}
    fetchModes();
    try {
      final resolvedPath = await DocumentPlugin.getPath();
      if (mounted && resolvedPath != null) {
        setState(() {
          path = resolvedPath;
        });
      }
    } catch (_) {}
    try {
      var androidInfo = await DeviceInfoPlugin().androidInfo;
      if (mounted) {
        setState(() {
          _androidInfo = androidInfo;
        });
      }
    } catch (_) {}
  }

  AndroidDeviceInfo? _androidInfo = null;

  String version = "";
  bool singleFolder = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).platform_special_setting),
      ),
      body: Observer(builder: (_) {
        return ListView(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Text(
                I18n.of(context).android_special_setting,
                style: textTheme.labelLarge?.copyWith(
                  color: colorScheme.primary,
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.folder),
              title: Text(
                  '${I18n.of(context).save_path}(${userSetting.saveMode != 0 ? (userSetting.saveMode == 2 ? I18n.of(context).old_way : 'SAF') : "Media"})'),
              subtitle: Text(path),
              onTap: () async {
                await showPathDialog(context);
                final resolvedPath = await DocumentPlugin.getPath();
                if (mounted && resolvedPath != null) {
                  setState(() {
                    path = resolvedPath;
                  });
                }
              },
            ),
            ListTile(
              leading: const Icon(Icons.format_align_left),
              title: Text(I18n.of(context).save_format),
              subtitle: Text(userSetting.fileNameEval == 1
                  ? "Eval"
                  : userSetting.format ?? ""),
              onTap: () async {
                if (userSetting.fileNameEval == 1) {
                  Leader.push(context, SaveEvalPage());
                } else {
                  final result =
                      await Navigator.of(context, rootNavigator: true).push(
                          MaterialPageRoute(
                              builder: (context) => SaveFormatPage()));
                  if (result is String) {
                    userSetting.setFormat(result);
                  }
                }
              },
              trailing: TextButton(
                onPressed: () {
                  Leader.push(context, SaveEvalPage());
                },
                style: TextButton.styleFrom(
                  foregroundColor: userSetting.fileNameEval == 1
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
                child: Text(I18n.of(context).script),
              ),
            ),
            Observer(
              builder: (context) {
                return SwitchListTile(
                  secondary: const Icon(Icons.folder_shared),
                  onChanged: (bool value) async {
                    HapticUtil.light();
                    if (value) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(I18n.of(context).save_wait_time_warning),
                        ),
                      );
                    }
                    await userSetting.setSingleFolder(value);
                  },
                  title: Text(I18n.of(context).separate_folder),
                  subtitle: Text(I18n.of(context).separate_folder_message),
                  value: userSetting.singleFolder,
                );
              },
            ),
            Observer(
              builder: (context) {
                return SwitchListTile(
                  secondary: const Icon(Icons.folder_open),
                  onChanged: (bool value) async {
                    HapticUtil.light();
                    await userSetting.setOverSanityLevelFolder(value);
                  },
                  title: Text(I18n.of(context).sanity_single_folder),
                  value: userSetting.overSanityLevelFolder,
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.mobile_screen_share),
              onTap: () {
                showModalBottomSheet(
                  context: context,
                  useSafeArea: true,
                  showDragHandle: true,
                  builder: (sheetContext) {
                    final sheetTheme = Theme.of(sheetContext);
                    return SafeArea(
                      top: false,
                      child: modes.isNotEmpty
                          ? ListView.builder(
                              shrinkWrap: true,
                              itemCount: modes.length + 1,
                              itemBuilder: (context, index) {
                                if (index == 0) {
                                  return ListTile(
                                    title: Text(
                                      I18n.of(context).display_mode_message,
                                    ),
                                    subtitle: Text(
                                      I18n.of(context).display_mode_warning,
                                    ),
                                  );
                                }
                                final mode = modes[index - 1];
                                final isSelected =
                                    selected != null && selected == mode;
                                return ListTile(
                                  title: Text(mode.toString()),
                                  selected: isSelected,
                                  trailing: isSelected
                                      ? Icon(
                                          Icons.check,
                                          color: sheetTheme.colorScheme.primary,
                                        )
                                      : null,
                                  onTap: () async {
                                    await FlutterDisplayMode.setPreferredMode(
                                      mode,
                                    );
                                    userSetting.setDisplayMode(index - 1);
                                    if (mounted) {
                                      setState(() {
                                        selected = mode;
                                      });
                                    }
                                    if (sheetContext.mounted) {
                                      Navigator.of(sheetContext).pop();
                                    }
                                  },
                                );
                              },
                            )
                          : Padding(
                              padding: const EdgeInsets.fromLTRB(
                                16,
                                0,
                                16,
                                24,
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      I18n.of(sheetContext)
                                          .display_mode_message,
                                    ),
                                    subtitle: Text(
                                      I18n.of(sheetContext)
                                          .display_mode_warning,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    I18n.of(sheetContext).display_mode_empty,
                                    style: sheetTheme.textTheme.bodyMedium
                                        ?.copyWith(
                                      color: sheetTheme
                                          .colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    );
                  },
                );
              },
              title: Text(I18n.of(context).display_mode),
              subtitle: Text('${selected ?? ''}'),
            ),
            Observer(
              builder: (context) {
                final isPhotoPickerEnabled = userSetting.imagePickerType == 1;
                return ListTile(
                  leading: const Icon(Icons.photo_album),
                  title: Text(I18n.of(context).photo_picker),
                  subtitle: Text(I18n.of(context).photo_picker_subtitle),
                  onTap: () async {
                    await userSetting.setImagePickerType(
                      isPhotoPickerEnabled ? 0 : 1,
                    );
                  },
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PixEzIconButton(
                        icon: const Icon(Icons.help_outline),
                        semanticLabel: I18n.of(context).photo_picker_docs_tooltip,
                        onPressed: () {
                          launchUrlString(
                            "https://developer.android.com/training/data-storage/shared/photopicker",
                          );
                        },
                      ),
                      Switch(
                        value: isPhotoPickerEnabled,
                        onChanged: (bool value) async {
                          await userSetting.setImagePickerType(value ? 1 : 0);
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
            if ((_androidInfo?.version.sdkInt ?? 0) > 30) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  I18n.of(context).more_for_android_12,
                  style: textTheme.labelLarge?.copyWith(
                    color: colorScheme.primary,
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.add_link),
                title: Text(I18n.of(context).open_by_default),
                subtitle: Text(I18n.of(context).open_by_default_subtitle),
                onTap: () {
                  OpenSettingPlugin.open();
                },
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16.0),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 320),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        "assets/images/open_by_default_hint.png",
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ]
          ],
        );
      }),
    );
  }
}
