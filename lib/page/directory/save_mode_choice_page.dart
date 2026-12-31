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

import 'package:pixez/er/toaster.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/document_plugin.dart';
import 'package:pixez/er/prefer.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/utils/haptic_util.dart';
import 'package:url_launcher/url_launcher_string.dart';

import 'directory_page.dart';

showPathDialog(BuildContext context, {bool isFirst = false}) async {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (context) => SaveModeChoicePage(isFirst: isFirst),
    ),
  );
}

class SaveModeChoicePage extends StatefulWidget {
  final bool isFirst;

  SaveModeChoicePage({Key? key, required this.isFirst}) : super(key: key);

  @override
  _SaveModeChoicePageState createState() => _SaveModeChoicePageState();
}

class _SaveModeChoicePageState extends State<SaveModeChoicePage>
    with SingleTickerProviderStateMixin {
  int groupValue = 0;
  late AnimationController _animationController;

  @override
  void initState() {
    _animationController = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 500),
    );
    _animationController.addListener(() {
      setState(() {});
    });
    super.initState();
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final buttonBackgroundColor = Color.lerp(
      colorScheme.primary,
      colorScheme.error,
      _animationController.value,
    );
    final buttonForegroundColor = Color.lerp(
      colorScheme.onPrimary,
      colorScheme.onError,
      _animationController.value,
    );
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(I18n.of(context).save_path),
        actions: [
          PixEzIconButton(
            icon: const Icon(Icons.help_outline),
            semanticLabel: I18n.of(context).help,
            onPressed: () {
              Constants.isGooglePlay ||
                      userSetting.networkMode == NetworkMode.standard
                  ? launchUrlString(
                      "https://developer.android.com/training/data-storage/shared/documents-files",
                    )
                  : launchUrlString(
                      "https://developer.android.google.cn/training/data-storage/shared/documents-files",
                    );
            },
          ),
          PixEzIconButton(
            icon: const Icon(Icons.close),
            semanticLabel: I18n.of(context).close,
            onPressed: () {
              Navigator.of(context).pop();
            },
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16.0, 8.0, 16.0, 16.0),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.next_plan),
              onPressed: () async => _onPress(context),
              style: FilledButton.styleFrom(
                backgroundColor: buttonBackgroundColor,
                foregroundColor: buttonForegroundColor,
              ),
              label: Text(I18n.of(context).start),
            ),
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16.0,
                vertical: 8.0,
              ),
              child: SizedBox(
                width: double.infinity,
                child: SegmentedButton<int>(
                  segments: [
                    const ButtonSegment<int>(
                      value: 0,
                      label: Text('Media'),
                    ),
                    const ButtonSegment<int>(
                      value: 1,
                      label: Text('SAF'),
                    ),
                    ButtonSegment<int>(
                      value: 2,
                      label: Text(I18n.of(context).old_way),
                    ),
                  ],
                  selected: {groupValue},
                  onSelectionChanged: (Set<int> selection) {
                    HapticUtil.selectionClick();
                    final v = selection.first;
                    setState(() {
                      groupValue = v;
                    });
                    if (groupValue == 0 || groupValue == 1) {
                      _animationController.reverse();
                    }
                    if (groupValue == 2) {
                      _animationController.forward();
                    }
                  },
                ),
              ),
            ),
            if (groupValue == 0)
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16.0),
                  children: [
                    Text(
                      "MediaStore",
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8.0),
                    Text(
                      I18n.of(context).media_hint,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            if (groupValue == 1)
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16.0),
                  children: [
                    Text(
                      I18n.of(context).saf_hint,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8.0,
                      ),
                      child: Text(
                        '${I18n.of(context).step} 1',
                        style: textTheme.titleSmall,
                      ),
                    ),
                    Image.asset(
                      'assets/images/step1.png',
                      fit: BoxFit.fitWidth,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 8.0,
                      ),
                      child: Text(
                        '${I18n.of(context).step} 2',
                        style: textTheme.titleSmall,
                      ),
                    ),
                    Image.asset(
                      'assets/images/step2.png',
                      fit: BoxFit.fitWidth,
                    ),
                  ],
                ),
              ),
            if (groupValue == 2)
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(16.0),
                  children: [
                    Text(
                      I18n.of(context).old_way_message,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16.0),
                    Card(
                      elevation: 0,
                      color: colorScheme.errorContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: colorScheme.onErrorContainer,
                            ),
                            const SizedBox(width: 12.0),
                            Expanded(
                              child: Text(
                                I18n.of(context).legacy_mode_warning,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future _onPress(BuildContext context) async {
    if (groupValue == 0) {
      await userSetting.setSaveMode(0);
      if (!mounted) return;
      Navigator.of(context).pop();
    } else if (groupValue == 1) {
      await _saffun(context);
      if (!mounted) return;
      Navigator.of(context).pop();
    } else if (groupValue == 2) {
      DeviceInfoPlugin deviceInfo = DeviceInfoPlugin();
      AndroidDeviceInfo androidInfo = await deviceInfo.androidInfo;
      debugPrint('Running on ${androidInfo.version.sdkInt}');
      if (!mounted) return;
      if ((androidInfo.version.sdkInt) > 29) {
        Toaster.showText(I18n.of(context).legacy_mode_warning);
      }
      await _helplessfun(context, isFirst: widget.isFirst);
      if (!mounted) return;
      Navigator.of(context).pop();
    }
  }
}

Future _saffun(BuildContext context) async {
  await userSetting.setSaveMode(1);
  await DocumentPlugin.choiceFolder();
}

Future _helplessfun(BuildContext context, {bool isFirst = false}) async {
  await userSetting.setSaveMode(2);
  String? initPath = isFirst
      ? "/storage/emulated/0/Pictures/pixez"
      : null; //过时api只能硬编码
  final path = await Navigator.of(context).push(
    MaterialPageRoute(builder: (context) => DirectoryPage(initPath: initPath)),
  );
  if (path != null) {
    await Prefer.setString('store_path', path);
  }
}
