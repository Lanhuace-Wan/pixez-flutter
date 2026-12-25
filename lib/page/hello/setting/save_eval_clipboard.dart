import 'dart:convert';

enum ClipboardScriptStatus {
  ignored,
  loaded,
  invalid,
}

class ClipboardScriptResult {
  final ClipboardScriptStatus status;
  final String? script;
  final String? errorMessage;

  const ClipboardScriptResult._({
    required this.status,
    this.script,
    this.errorMessage,
  });

  const ClipboardScriptResult.ignored()
      : this._(status: ClipboardScriptStatus.ignored);

  const ClipboardScriptResult.loaded(String script)
      : this._(status: ClipboardScriptStatus.loaded, script: script);

  const ClipboardScriptResult.invalid(String errorMessage)
      : this._(status: ClipboardScriptStatus.invalid, errorMessage: errorMessage);
}

/// Parses a `pixez://` clipboard URL and safely base64/UTF-8 decodes its `code`
/// query parameter without executing it.
ClipboardScriptResult decodeClipboardScript(String? clipboardText) {
  if (clipboardText == null) {
    return const ClipboardScriptResult.ignored();
  }
  final trimmed = clipboardText.trim();
  if (!trimmed.startsWith('pixez')) {
    return const ClipboardScriptResult.ignored();
  }
  final link = Uri.tryParse(trimmed);
  if (link == null || link.scheme != 'pixez') {
    return const ClipboardScriptResult.ignored();
  }
  final encodedCode = link.queryParameters['code'];
  if (encodedCode == null || encodedCode.isEmpty) {
    return const ClipboardScriptResult.ignored();
  }
  try {
    final decodedBytes = base64Decode(encodedCode);
    final decodedScript = utf8.decode(decodedBytes);
    return ClipboardScriptResult.loaded(decodedScript);
  } on FormatException {
    return const ClipboardScriptResult.invalid(
      'Invalid script link: malformed base64 or UTF-8 code parameter.',
    );
  } catch (_) {
    return const ClipboardScriptResult.invalid(
      'Invalid script link: unable to decode script.',
    );
  }
}
