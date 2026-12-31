import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/fluent/component/accessible_text_box.dart';
import 'package:pixez/fluent/component/fluent_toast_host.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/fluent/component/pixez_icon_button.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/pixez_network_settings.dart';

class NetworkPage extends StatefulWidget {
  final bool? automaticallyImplyLeading;

  const NetworkPage({Key? key, this.automaticallyImplyLeading})
    : super(key: key);

  @override
  _NetworkPageState createState() => _NetworkPageState();
}

class _NetworkPageState extends State<NetworkPage> {
  late TextEditingController _textEditingController;
  String? _customHostError;

  @override
  void initState() {
    _textEditingController = TextEditingController(
      text: userSetting.pictureSource,
    );
    super.initState();
  }

  @override
  void dispose() {
    _textEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldPage(
      header: PageHeader(title: Text(I18n.of(context).network)),
      content: Observer(
        builder: (context) => ListView(
          children: [
            ListTile(title: Text(I18n.of(context).network_tip)),
            ListTile(
              title: Text(I18n.of(context).proxy_address),
              subtitle: Text(
                userSetting.proxyUrl ?? I18n.of(context).proxy_address_system,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(FluentIcons.edit),
              onPressed: _editProxyUrl,
            ),
            ListTile(
              title: Text(I18n.of(context).ech_lookup_url),
              subtitle: Text(
                userSetting.echLookupUrl ??
                    PixezNetworkSettings.defaultEchLookupUrl,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(FluentIcons.edit),
              onPressed: _editEchLookupUrl,
            ),
            _buildNetworkModeSetting(context),
          ],
        ),
      ),
    );
  }

  Future<void> _editProxyUrl() async {
    final fieldKey = GlobalKey<FormFieldState<String>>();
    final value = await showDialog<String>(
      context: context,
      builder: (context) {
        final labels = I18n.of(context);

        void save() {
          final field = fieldKey.currentState;
          if (field != null && field.validate()) {
            Navigator.of(context).pop(field.value?.trim() ?? '');
          }
        }

        return ContentDialog(
          title: Text(labels.proxy_address),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(labels.proxy_address_description),
              const SizedBox(height: 8),
              PixezFluentTextFormBox(
                fieldKey: fieldKey,
                initialValue: userSetting.proxyUrl,
                label: labels.proxy_address,
                placeholder: 'http://127.0.0.1:7890',
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.url,
                onFieldSubmitted: (_) => save(),
                validator: (value) {
                  final url = (value ?? '').trim();
                  if (url.isNotEmpty &&
                      !PixezNetworkSettings.isValidProxyUrl(url)) {
                    return labels.proxy_address_invalid;
                  }
                  return null;
                },
              ),
            ],
          ),
          actions: [
            Button(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(labels.cancel),
            ),
            FilledButton(onPressed: save, child: Text(labels.save)),
          ],
        );
      },
    );
    if (value == null) return;
    try {
      await userSetting.setProxyUrl(value);
    } catch (_) {
      if (!mounted) return;
      final labels = I18n.of(context);
      final errorText = '${labels.proxy_address} · ${labels.failed}';
      announceFluentInfoBar(
        context,
        errorText,
        severity: InfoBarSeverity.error,
      );
      displayInfoBar(
        context,
        builder: (context, close) => InfoBar(
          title: Semantics(liveRegion: true, child: Text(errorText)),
          severity: InfoBarSeverity.error,
        ),
      );
    }
  }

  Future<void> _editEchLookupUrl() async {
    final fieldKey = GlobalKey<FormFieldState<String>>();
    final value = await showDialog<String>(
      context: context,
      builder: (context) {
        final labels = I18n.of(context);

        void save() {
          final field = fieldKey.currentState;
          if (field != null && field.validate()) {
            Navigator.of(context).pop(field.value?.trim() ?? '');
          }
        }

        return ContentDialog(
          title: Text(labels.ech_lookup_url),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(labels.ech_lookup_url_description),
              const SizedBox(height: 8),
              PixezFluentTextFormBox(
                fieldKey: fieldKey,
                initialValue: userSetting.echLookupUrl,
                label: labels.ech_lookup_url,
                placeholder: PixezNetworkSettings.defaultEchLookupUrl,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.url,
                onFieldSubmitted: (_) => save(),
                validator: (value) {
                  final url = (value ?? '').trim();
                  if (url.isNotEmpty &&
                      !PixezNetworkSettings.isValidEchLookupUrl(url)) {
                    return labels.ech_lookup_url_invalid;
                  }
                  return null;
                },
              ),
            ],
          ),
          actions: [
            Button(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(labels.cancel),
            ),
            FilledButton(onPressed: save, child: Text(labels.save)),
          ],
        );
      },
    );
    if (value == null) return;
    try {
      await userSetting.setEchLookupUrl(value);
    } catch (_) {
      if (!mounted) return;
      final labels = I18n.of(context);
      final errorText = '${labels.ech_lookup_url} · ${labels.failed}';
      announceFluentInfoBar(
        context,
        errorText,
        severity: InfoBarSeverity.error,
      );
      displayInfoBar(
        context,
        builder: (context, close) => InfoBar(
          title: Semantics(liveRegion: true, child: Text(errorText)),
          severity: InfoBarSeverity.error,
        ),
      );
    }
  }

  Widget _buildNetworkModeSetting(BuildContext context) {
    final widget = Expander(
      initiallyExpanded: true,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(I18n.of(context).network_mode),
          Text(
            I18n.of(context).network_mode_restart_may_required,
            style: FluentTheme.of(context).typography.caption,
          ),
          const SizedBox(height: 8),
          _buildModeGroup(
            context,
            title: I18n.of(context).network_mode_oauth,
            groupValue: userSetting.oauthNetworkMode,
            onChanged: userSetting.setOAuthNetworkMode,
          ),
          const SizedBox(height: 12),
          _buildModeGroup(
            context,
            title: I18n.of(context).network_mode_api_service,
            groupValue: userSetting.networkMode,
            onChanged: userSetting.setNetworkMode,
          ),
        ],
      ),
      content: userSetting.networkMode.allowsImageSource
          ? Column(
              children: [
                ListTile(
                  title: Text(
                    I18n.of(context).image_site,
                    style: TextStyle(
                      color: FluentTheme.of(context).accentColor,
                    ),
                  ),
                  trailing: PixEzFluentIconButton(
                    semanticLabel: I18n.of(context).refresh,
                    icon: Icon(FluentIcons.refresh),
                    onPressed: () async {
                      userSetting.setPictureSource(ImageHost);
                      splashStore.setHost(ImageHost);
                      splashStore.helloWord = "= w =";
                      splashStore.maybeFetch();
                    },
                  ),
                ),
                ListTile.selectable(
                  title: Text(I18n.of(context).default_title),
                  selected: userSetting.pictureSource == ImageHost,
                  onSelectionChange: (value) async {
                    userSetting.setPictureSource(ImageHost);
                    splashStore.setHost(ImageHost);
                    splashStore.helloWord = "= w =";
                    splashStore.maybeFetch();
                  },
                ),
                ListTile.selectable(
                  title: Text(ImageCatHost),
                  selected: userSetting.pictureSource == ImageCatHost,
                  onSelectionChange: (value) async {
                    await userSetting.setPictureSource(ImageCatHost);
                    splashStore.setHost(ImageCatHost);
                    splashStore.helloWord = "= w =";
                    splashStore.maybeFetch();
                  },
                ),
                ListTile.selectable(
                  leading: Text(I18n.of(context).custom_host),
                  selected:
                      userSetting.pictureSource != ImageHost &&
                      userSetting.pictureSource != ImageCatHost,
                  title: PixezFluentTextFormBox(
                    label: I18n.of(context).custom_host,
                    showVisualLabel: false,
                    maxLines: 1,
                    placeholder: 'Host',
                    controller: _textEditingController,
                    errorText: _customHostError,
                    autocorrect: false,
                    enableSuggestions: false,
                    onChanged: (_) {
                      if (_customHostError != null) {
                        setState(() {
                          _customHostError = null;
                        });
                      }
                    },
                  ),
                  trailing: PixEzFluentIconButton(
                    semanticLabel: I18n.of(context).save,
                    onPressed: () async {
                      final trimmed = _textEditingController.text.trim();
                      if (trimmed.isEmpty) {
                        final message = I18n.of(context).field_required;
                        setState(() {
                          _customHostError = message;
                        });
                        announceFluentAccessibleError(context, message);
                        return;
                      }
                      if (trimmed.contains(" ")) {
                        final message = I18n.of(context).network_host_invalid;
                        setState(() {
                          _customHostError = message;
                        });
                        announceFluentAccessibleError(context, message);
                        displayInfoBar(
                          context,
                          builder: (context, VoidCallback) =>
                              InfoBar(
                                title: Semantics(
                                  liveRegion: true,
                                  child: Text(message),
                                ),
                                severity: InfoBarSeverity.error,
                              ),
                        );
                        return;
                      }
                      setState(() {
                        _customHostError = null;
                      });
                      await userSetting.setPictureSource(trimmed);
                      if (!mounted) return;
                      FocusScope.of(context).requestFocus(FocusNode());
                    },
                    icon: Icon(FluentIcons.check_mark),
                  ),
                ),
              ],
            )
          : const SizedBox.shrink(),
    );
    return widget;
  }

  Widget _buildModeGroup(
    BuildContext context, {
    required String title,
    required NetworkMode groupValue,
    required Future Function(NetworkMode value) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title),
        const SizedBox(height: 6),
        RadioGroup<NetworkMode>(
          groupValue: groupValue,
          onChanged: (value) async {
            if (value == null || value == groupValue) return;
            await onChanged(value);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: NetworkMode.selectableValues.map((mode) {
              return RadioButton<NetworkMode>(
                value: mode,
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_networkModeTitle(context, mode)),
                    Text(
                      _networkModeMessage(context, mode),
                      style: FluentTheme.of(context).typography.caption,
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  String _networkModeTitle(BuildContext context, NetworkMode mode) {
    switch (mode) {
      case NetworkMode.compat:
        return I18n.of(context).network_mode_compat;
      case NetworkMode.ech:
        return I18n.of(context).network_mode_ech;
      case NetworkMode.standard:
        return I18n.of(context).network_mode_standard;
    }
  }

  String _networkModeMessage(BuildContext context, NetworkMode mode) {
    switch (mode) {
      case NetworkMode.compat:
        return 'bypass sni,doh';
      case NetworkMode.ech:
        return 'ech';
      case NetworkMode.standard:
        return 'standard';
    }
  }
}
