import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/pixez_network_settings.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/theme/foldable_layout.dart';

class NetworkPage extends StatefulWidget {
  final bool? automaticallyImplyLeading;

  const NetworkPage({super.key, this.automaticallyImplyLeading});

  @override
  State<NetworkPage> createState() => _NetworkPageState();
}

class _NetworkPageState extends State<NetworkPage> {
  late bool _automaticallyImplyLeading;
  late TextEditingController _textEditingController;

  @override
  void initState() {
    _textEditingController = TextEditingController(
      text: userSetting.pictureSource,
    );
    _automaticallyImplyLeading = widget.automaticallyImplyLeading ?? false;
    super.initState();
  }

  @override
  void dispose() {
    _textEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = I18n.of(context);
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);

    return Scaffold(
      appBar: _automaticallyImplyLeading
          ? AppBar(title: Text(l10n.network))
          : null,
      body: Observer(
        builder: (_) {
          final isDefaultHost = userSetting.pictureSource == ImageHost;
          final isCatHost = userSetting.pictureSource == ImageCatHost;
          final isCustomHost = !isDefaultHost && !isCatHost;

          return ListView(
            padding: EdgeInsets.fromLTRB(
              tokens.spacingLg,
              _automaticallyImplyLeading ? tokens.spacingSm : tokens.spacingLg,
              tokens.spacingLg,
              tokens.spacingXl,
            ),
            children: [
              if (!_automaticallyImplyLeading) ...[
                Text(
                  l10n.network,
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: tokens.spacingSm),
              ],
              Text(
                l10n.network_tip,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                textAlign: _automaticallyImplyLeading
                    ? TextAlign.start
                    : TextAlign.center,
              ),
              SizedBox(height: tokens.spacingMd),
              _buildNetworkModeSetting(context),
              if (userSetting.networkMode.allowsImageSource) ...[
                SizedBox(height: tokens.spacingLg),
                Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      ListTile(
                        title: Text(
                          l10n.image_site,
                          style: theme.textTheme.titleMedium,
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.refresh_outlined),
                          tooltip: l10n.refresh,
                          onPressed: () async {
                            userSetting.setPictureSource(ImageHost);
                            splashStore.setHost(ImageHost);
                            splashStore.helloWord = '= w =';
                            splashStore.maybeFetch();
                          },
                        ),
                      ),
                      Divider(
                        height: 1,
                        color: colorScheme.outlineVariant.withValues(
                          alpha: 0.5,
                        ),
                      ),
                      ListTile(
                        title: Text(l10n.default_title),
                        selected: isDefaultHost,
                        selectedTileColor: colorScheme.secondaryContainer,
                        selectedColor: colorScheme.onSecondaryContainer,
                        trailing: isDefaultHost
                            ? Icon(
                                Icons.check,
                                color: colorScheme.onSecondaryContainer,
                              )
                            : null,
                        onTap: () async {
                          userSetting.setPictureSource(ImageHost);
                          splashStore.setHost(ImageHost);
                          splashStore.helloWord = '= w =';
                          splashStore.maybeFetch();
                        },
                      ),
                      ListTile(
                        title: const Text(ImageCatHost),
                        selected: isCatHost,
                        selectedTileColor: colorScheme.secondaryContainer,
                        selectedColor: colorScheme.onSecondaryContainer,
                        trailing: isCatHost
                            ? Icon(
                                Icons.check,
                                color: colorScheme.onSecondaryContainer,
                              )
                            : null,
                        onTap: () async {
                          userSetting.setPictureSource(ImageCatHost);
                          splashStore.setHost(ImageCatHost);
                        },
                      ),
                      Container(
                        color: isCustomHost
                            ? colorScheme.secondaryContainer
                            : null,
                        padding: EdgeInsets.symmetric(
                          horizontal: tokens.spacingLg,
                          vertical: tokens.spacingMd,
                        ),
                        child: TextField(
                          maxLines: 1,
                          controller: _textEditingController,
                          style: isCustomHost
                              ? TextStyle(
                                  color: colorScheme.onSecondaryContainer,
                                )
                              : null,
                          decoration: InputDecoration(
                            hintText: 'Host',
                            labelText: l10n.custom_host,
                            suffixIcon: IconButton(
                              onPressed: () async {
                                if (_textEditingController.text.isEmpty) {
                                  return;
                                }
                                if (_textEditingController.text
                                    .trim()
                                    .contains(' ')) {
                                  AppFeedback.showError(
                                    'illegal',
                                    context: context,
                                  );
                                  return;
                                }
                                final host = _textEditingController.text.trim();
                                await userSetting.setPictureSource(host);
                                if (context.mounted) {
                                  FocusScope.of(context).unfocus();
                                }
                              },
                              icon: Icon(
                                Icons.check,
                                color: isCustomHost
                                    ? colorScheme.onSecondaryContainer
                                    : colorScheme.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _buildNetworkModeSetting(BuildContext context) {
    final l10n = I18n.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final divider = Divider(
      height: 1,
      color: colorScheme.outlineVariant.withValues(alpha: 0.5),
    );

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          ListTile(
            title: Text(l10n.network_mode),
            subtitle: Text(l10n.network_mode_restart_may_required),
          ),
          divider,
          ListTile(
            title: Text(l10n.proxy_address),
            subtitle: Text(
              userSetting.proxyUrl ?? l10n.proxy_address_system,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _editProxyUrl,
          ),
          ListTile(
            title: Text(l10n.ech_lookup_url),
            subtitle: Text(
              userSetting.echLookupUrl ??
                  PixezNetworkSettings.defaultEchLookupUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _editEchLookupUrl,
          ),
          divider,
          _buildModeGroup(
            context,
            title: l10n.network_mode_oauth,
            groupValue: userSetting.oauthNetworkMode,
            onChanged: userSetting.setOAuthNetworkMode,
          ),
          divider,
          _buildModeGroup(
            context,
            title: l10n.network_mode_api_service,
            groupValue: userSetting.networkMode,
            onChanged: userSetting.setNetworkMode,
          ),
        ],
      ),
    );
  }

  Future<void> _editProxyUrl() async {
    final fieldKey = GlobalKey<FormFieldState<String>>();
    final value = await showDialog<String>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        final labels = I18n.of(dialogContext);

        void save() {
          final field = fieldKey.currentState;
          if (field != null && field.validate()) {
            Navigator.of(dialogContext).pop(field.value?.trim() ?? '');
          }
        }

        return AlertDialog(
          title: Text(labels.proxy_address),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(labels.proxy_address_description),
              const SizedBox(height: 12),
              TextFormField(
                key: fieldKey,
                initialValue: userSetting.proxyUrl,
                autofocus: true,
                autocorrect: false,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  hintText: 'http://127.0.0.1:7890',
                ),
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
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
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
      AppFeedback.showError(
        '${labels.proxy_address} · ${labels.failed}',
        context: context,
      );
    }
  }

  Future<void> _editEchLookupUrl() async {
    final fieldKey = GlobalKey<FormFieldState<String>>();
    final value = await showDialog<String>(
      context: context,
      anchorPoint: AppFoldableSpec.of(context).dialogAnchorPoint,
      builder: (dialogContext) {
        final labels = I18n.of(dialogContext);

        void save() {
          final field = fieldKey.currentState;
          if (field != null && field.validate()) {
            Navigator.of(dialogContext).pop(field.value?.trim() ?? '');
          }
        }

        return AlertDialog(
          title: Text(labels.ech_lookup_url),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(labels.ech_lookup_url_description),
              const SizedBox(height: 12),
              TextFormField(
                key: fieldKey,
                initialValue: userSetting.echLookupUrl,
                autofocus: true,
                autocorrect: false,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  hintText: PixezNetworkSettings.defaultEchLookupUrl,
                ),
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
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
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
      AppFeedback.showError(
        '${labels.ech_lookup_url} · ${labels.failed}',
        context: context,
      );
    }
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
        AppSectionHeader(title: title),
        RadioGroup<NetworkMode>(
          groupValue: groupValue,
          onChanged: (value) async {
            if (value == null || value == groupValue) return;
            await onChanged(value);
          },
          child: Column(
            children: NetworkMode.selectableValues.map((mode) {
              return RadioListTile<NetworkMode>(
                value: mode,
                title: Text(_networkModeTitle(context, mode)),
                subtitle: Text(_networkModeMessage(context, mode)),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  String _networkModeTitle(BuildContext context, NetworkMode mode) {
    final l10n = I18n.of(context);
    switch (mode) {
      case NetworkMode.compat:
        return l10n.network_mode_compat;
      case NetworkMode.ech:
        return l10n.network_mode_ech;
      case NetworkMode.standard:
        return l10n.network_mode_standard;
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
