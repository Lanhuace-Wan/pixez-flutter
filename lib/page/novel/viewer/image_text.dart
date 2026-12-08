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

import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/er/lprinter.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';
import 'package:pixez/models/novel_web_response.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/viewer/novel_reader_settings.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';
import 'package:pixez/theme/app_feedback.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:url_launcher/url_launcher_string.dart';

Future<T?> _showSafeViewerDialog<T>({
  required BuildContext hostContext,
  required Widget Function(BuildContext dialogContext) builder,
}) {
  final navigatorContext = Navigator.of(hostContext).context;
  final navHasMaterialL10n =
      Localizations.of<MaterialLocalizations>(
        navigatorContext,
        MaterialLocalizations,
      ) !=
      null;
  if (navHasMaterialL10n) {
    return showDialog<T>(
      context: hostContext,
      builder: (dialogContext) => ensureMaterialViewerContext(
        dialogContext,
        Builder(builder: builder),
        hintContext: hostContext,
      ),
    );
  }
  return showGeneralDialog<T>(
    context: hostContext,
    barrierDismissible: true,
    barrierLabel: 'Dismiss',
    pageBuilder: (dialogContext, _, _) => ensureMaterialViewerContext(
      dialogContext,
      Center(child: Builder(builder: builder)),
      hintContext: hostContext,
    ),
  );
}

//这一堆都是专门给小说特殊约定写的
//🎵 EGOIST - Lovely Icecream Princess Sweetie
//[uploadedimage:123456]
class UploadedImageSpan extends WidgetSpan {
  final String imageUrl;
  final bool fade;
  final double? maxWidth;
  final double? maxHeight;

  UploadedImageSpan(
    this.imageUrl, {
    this.fade = true,
    this.maxWidth,
    this.maxHeight,
  }) : super(
         child: Builder(
           builder: (context) {
             final image = PixivImage(
               imageUrl,
               fade: fade,
               fit: (maxWidth != null || maxHeight != null)
                   ? BoxFit.contain
                   : null,
             );
             final constrained = (maxWidth != null || maxHeight != null)
                 ? ConstrainedBox(
                     constraints: BoxConstraints(
                       maxWidth: maxWidth ?? double.infinity,
                       maxHeight: maxHeight ?? double.infinity,
                     ),
                     child: image,
                   )
                 : image;
             return GestureDetector(
               onLongPress: () => showSaveUploadedImageDialog(context, imageUrl),
               child: constrained,
             );
           },
         ),
       );

  static Future<void> showSaveUploadedImageDialog(
    BuildContext hostContext,
    String imageUrl,
  ) async {
    final action = await _showSafeViewerDialog<String>(
      hostContext: hostContext,
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext);
        final colorScheme = Theme.of(dialogContext).colorScheme;
        final tokens = AppTokens.of(dialogContext);
        return AlertDialog(
          contentPadding: EdgeInsets.symmetric(
            horizontal: tokens.spacingSm,
            vertical: tokens.spacingMd,
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: Icon(
                    Icons.download_outlined,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  title: Text(l10n?.save ?? 'Save'),
                  onTap: () => Navigator.of(dialogContext).pop('save'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(l10n?.cancel ?? 'Cancel'),
            ),
          ],
        );
      },
    );
    if (action == 'save' && hostContext.mounted) {
      await saveUploadedImage(hostContext, imageUrl);
    }
  }

  static Future<void> saveUploadedImage(
    BuildContext context,
    String url,
  ) async {
    final l10n = AppLocalizations.of(context);
    try {
      final sourceUrl = PixivImageSource.resolve(
        url,
        networkMode: userSetting.networkMode,
        pictureSource: userSetting.pictureSource,
      );
      final fileInfo = await pixivCacheManager?.getFileFromCache(sourceUrl);
      final bytes = fileInfo?.file.readAsBytesSync();
      final Uint8List data;
      if (bytes != null) {
        data = bytes;
      } else {
        final dio = Dio();
        final response = await dio.get<List<int>>(
          sourceUrl,
          options: Options(
            responseType: ResponseType.bytes,
            headers: {...Hoster.header(url: url)},
          ),
        );
        final list = response.data;
        if (list == null || list.isEmpty) {
          if (context.mounted) {
            AppFeedback.showError(l10n?.failed ?? 'Failed', context: context);
          }
          return;
        }
        data = Uint8List.fromList(list);
      }

      final uri = Uri.tryParse(url);
      String fileName = (uri != null && uri.pathSegments.isNotEmpty)
          ? uri.pathSegments.last
          : '';
      if (fileName.isEmpty) {
        fileName = 'uploaded_${DateTime.now().millisecondsSinceEpoch}.jpg';
      } else if (!fileName.contains('.')) {
        fileName = '$fileName.jpg';
      }

      await saveStore.saveToGalleryWithUser(data, 'novel', 0, 0, fileName);
      if (context.mounted) {
        AppFeedback.showMessage(l10n?.saved ?? 'Saved', context: context);
      }
    } catch (e) {
      if (context.mounted) {
        AppFeedback.showError(l10n?.failed ?? 'Failed', context: context);
      }
    }
  }
}

//[pixivimage:12551-1]
class PixivImageSpan extends WidgetSpan {
  final int id;
  final int targetIndex;
  final String actualText;
  final NovelIllusts? illusts;
  final bool fade;
  final double? maxWidth;
  final double? maxHeight;

  static int resolveMetaPageIndex(int targetIndex, int metaPagesLength) {
    if (metaPagesLength <= 0 || targetIndex < 1) return 0;
    return (targetIndex - 1).clamp(0, metaPagesLength - 1);
  }

  static String resolveFetchedImageUrl(Illusts data, int targetIndex) {
    if (targetIndex >= 1 && data.metaPages.isNotEmpty) {
      final resolvedIndex = resolveMetaPageIndex(
        targetIndex,
        data.metaPages.length,
      );
      final pageUrl = data.metaPages[resolvedIndex].imageUrls?.medium;
      if (pageUrl != null && pageUrl.isNotEmpty) {
        return pageUrl;
      }
    }
    return data.imageUrls.medium;
  }

  static Future<Illusts?> _getData(int id) async {
    try {
      Response response = await apiClient.getIllustDetail(id);
      final result = Illusts.fromJson(response.data['illust']);
      return result;
    } catch (e) {
      LPrinter.d(e);
    }
    return null;
  }

  PixivImageSpan(
    this.id,
    this.targetIndex,
    this.actualText,
    this.illusts, {
    this.fade = true,
    this.maxWidth,
    this.maxHeight,
  }) : super(
         child: Builder(
           builder: (context) {
             final constrainedMode = maxWidth != null || maxHeight != null;
             final fit = constrainedMode ? BoxFit.contain : null;

             Widget wrapImage(String imageUrl) {
               final img = PixivImage(imageUrl, fade: fade, fit: fit);
               final content = constrainedMode
                   ? ConstrainedBox(
                       constraints: BoxConstraints(
                         maxWidth: maxWidth ?? double.infinity,
                         maxHeight: maxHeight ?? double.infinity,
                       ),
                       child: img,
                     )
                   : Padding(
                       padding: const EdgeInsets.all(16.0),
                       child: img,
                     );
               return GestureDetector(
                 onTap: () {
                   final illustLabel =
                       AppLocalizations.of(context)?.illust ?? 'Illust';
                   Leader.push(
                     context,
                     IllustLightingPage(id: id),
                     icon: const Icon(Icons.image_outlined),
                     title: Text('$illustLabel $id'),
                   );
                 },
                 child: content,
               );
             }

             final preloadedUrl =
                 illusts?.illust.images.medium ??
                 illusts?.illust.images.original ??
                 illusts?.illust.images.small;

             if (preloadedUrl != null) {
               return wrapImage(preloadedUrl);
             }

             return FutureBuilder<Illusts?>(
               future: _getData(id),
               builder: (
                 BuildContext context,
                 AsyncSnapshot<Illusts?> snapshot,
               ) {
                 if (snapshot.connectionState == ConnectionState.done &&
                     snapshot.data != null) {
                   final url = resolveFetchedImageUrl(
                     snapshot.data!,
                     targetIndex,
                   );
                   return wrapImage(url);
                 }
                 return const SizedBox.shrink();
               },
             );
           },
         ),
       );
}

// (newpage)
// [chapter:本章标题]
// [pixlvimage:作品1]
// [jump:链接目标的页面編号]
// [[jumpuri:标题 ＞ 链接目标的URL]]
// [[rb:汉宇＞假名]]
// [uploadedimage:123456]
class NovelSpansGenerator {
  List<NovelSpansData> buildSpans(NovelWebResponse webResponse) {
    final source = webResponse.text;
    try {
      String nowStr = '';
      bool spanCollectStart = false;
      List<NovelSpansData> result = [];
      for (var i = 0; i < source.length; i++) {
        final posStr = source[i];
        if (posStr == '[') {
          if (nowStr.isEmpty) {
            nowStr = posStr;
            spanCollectStart = true;
          } else {
            if (nowStr == '[') {
              spanCollectStart = true;
              nowStr += posStr;
            } else {
              result.add(NovelSpansData(NovelSpansType.normal, nowStr));
              nowStr = posStr;
              spanCollectStart = true;
            }
          }
        } else if (posStr == ']') {
          if (!spanCollectStart) {
            nowStr += posStr;
          } else if (nowStr.startsWith('[[')) {
            if (nowStr.endsWith(']')) {
              spanCollectStart = false;
              nowStr += posStr;
              result.add(_parseText(nowStr, webResponse));
              nowStr = '';
            } else {
              nowStr += posStr;
            }
          } else {
            spanCollectStart = false;
            nowStr += posStr;
            result.add(_parseText(nowStr, webResponse));
            nowStr = '';
          }
        } else {
          nowStr += posStr;
        }
      }
      if (nowStr.isNotEmpty) {
        result.add(NovelSpansData(NovelSpansType.normal, nowStr));
      }
      return result;
    } catch (e) {
      LPrinter.d(e);
    }
    return [NovelSpansData(NovelSpansType.normal, source)];
  }

  RegExp linkRegex = RegExp(r'https?://\S+');

  NovelSpansData _parseText(String spanStr, NovelWebResponse webResponse) {
    if (spanStr.startsWith('[newpage]')) {
      return const NovelSpansData(NovelSpansType.newPage, '');
    } else if (spanStr.startsWith('[chapter:')) {
      const flag = '[chapter:';
      if (spanStr.endsWith(']') && spanStr.length > flag.length + 1) {
        final title = spanStr.substring(flag.length, spanStr.length - 1);
        if (title.trim().isNotEmpty) {
          return NovelSpansData(NovelSpansType.chapter, title);
        }
      }
      return NovelSpansData(NovelSpansType.normal, spanStr);
    } else if (spanStr.startsWith('[pixivimage:')) {
      const flag = '[pixivimage:';
      final endIndex = spanStr.indexOf(']', flag.length);
      if (endIndex <= flag.length) {
        return NovelSpansData(NovelSpansType.normal, spanStr);
      }
      final now = spanStr.substring(flag.length, endIndex).trim();
      int trueId = 0;
      int targetIndex = 0;
      if (now.contains('-')) {
        final parts = now.split('-');
        trueId = int.tryParse(parts.first.trim()) ?? 0;
        targetIndex = int.tryParse(parts.last.trim()) ?? 0;
      } else {
        trueId = int.tryParse(now) ?? 0;
        targetIndex = 0;
      }
      if (trueId <= 0) {
        return NovelSpansData(NovelSpansType.normal, spanStr);
      }
      if (targetIndex < 0) {
        targetIndex = 0;
      }
      final illust = webResponse.illusts?[now];
      return PixivImageSpanData(trueId, targetIndex, spanStr, illust);
    } else if (spanStr.startsWith('[uploadedimage:')) {
      const flag = '[uploadedimage:';
      final endIndex = spanStr.indexOf(']', flag.length);
      if (endIndex <= flag.length) {
        return NovelSpansData(NovelSpansType.normal, spanStr);
      }
      final now = spanStr.substring(flag.length, endIndex);
      LPrinter.d(spanStr);
      final image = webResponse.images?[now];
      String? pickNonEmpty(String? value) =>
          (value != null && value.isNotEmpty) ? value : null;
      final url =
          pickNonEmpty(image?.urls.the1200X1200) ??
          pickNonEmpty(image?.urls.original) ??
          pickNonEmpty(image?.urls.the128X128);
      if (url != null) {
        return NovelSpansData(NovelSpansType.uploadedImage, url);
      } else {
        return NovelSpansData(NovelSpansType.normal, now);
      }
    } else if (spanStr.startsWith('[jump:')) {
      const flag = '[jump:';
      final endIndex = spanStr.indexOf(']', flag.length);
      if (endIndex <= flag.length) {
        return NovelSpansData(NovelSpansType.normal, spanStr);
      }
      final rawPage = spanStr.substring(flag.length, endIndex).trim();
      final pageNumber = int.tryParse(rawPage);
      if (pageNumber != null && pageNumber >= 1) {
        return JumpPageSpanData(pageNumber);
      }
      return NovelSpansData(NovelSpansType.normal, spanStr);
    } else if (spanStr.startsWith('[[jumpuri:')) {
      const flag = '[[jumpuri:';
      final endIndex = spanStr.indexOf(']', flag.length);
      if (endIndex <= flag.length) {
        return NovelSpansData(NovelSpansType.normal, spanStr);
      }
      final now = spanStr.substring(flag.length, endIndex);
      LPrinter.d(spanStr);
      final matches = linkRegex.allMatches(now);
      final matchLink = matches.firstOrNull;
      if (matchLink != null) {
        final link = matchLink.group(0);
        if (link != null) {
          final uri = Uri.tryParse(link);
          final host = uri?.host.toLowerCase();
          if (host != null &&
              (host == 'pixiv.net' || host.endsWith('.pixiv.net'))) {
            final beforeLink = now.substring(0, matchLink.start).trim();
            String title = '';
            if (beforeLink.isNotEmpty) {
              final sepMatch = RegExp(r'[>＞]\s*$').firstMatch(beforeLink);
              title = sepMatch != null
                  ? beforeLink.substring(0, sepMatch.start).trim()
                  : beforeLink;
            }
            return JumpUriSpanData(title: title, url: link);
          }
        }
        return NovelSpansData(NovelSpansType.normal, now);
      } else {
        return NovelSpansData(NovelSpansType.normal, now);
      }
    } else if (spanStr.startsWith('[[rb:')) {
      const flag = '[[rb:';
      final endIndex = spanStr.indexOf(']', flag.length);
      if (endIndex <= flag.length) {
        return NovelSpansData(NovelSpansType.normal, spanStr);
      }
      final inner = spanStr.substring(flag.length, endIndex);
      final parts = inner.split(RegExp(r'[>＞]'));
      if (parts.length < 2) {
        return NovelSpansData(NovelSpansType.normal, spanStr);
      }
      final base = parts.first.trim();
      final ruby = parts.sublist(1).join('>').trim();
      if (base.isEmpty || ruby.isEmpty) {
        return NovelSpansData(NovelSpansType.normal, spanStr);
      }
      return RubySpanData(base, ruby);
    } else {
      return NovelSpansData(NovelSpansType.normal, spanStr);
    }
  }

  static Future<void> openJumpUriDialog(
    BuildContext hostContext,
    String uriText,
  ) async {
    final open = await _showSafeViewerDialog<String>(
      hostContext: hostContext,
      builder: (dialogContext) {
        final l10n = AppLocalizations.of(dialogContext);
        return AlertDialog(
          title: Text(l10n?.novel_reader_external_link ?? 'External link'),
          content: SelectionArea(child: Text(uriText)),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
              },
              child: Text(l10n?.cancel ?? 'Cancel'),
            ),
            FilledButton.tonal(
              onPressed: () {
                Navigator.of(dialogContext).pop('open');
              },
              child: Text(l10n?.novel_reader_open_link ?? 'Open'),
            ),
          ],
        );
      },
    );
    if (open == 'open') {
      await launchUrlString(uriText);
    }
  }

  InlineSpan novelSpansDatatoInlineSpan(
    BuildContext context,
    NovelSpansData data, {
    void Function(int pageNumber)? onJumpToPage,
  }) {
    if (data.type == NovelSpansType.newPage) {
      return const WidgetSpan(child: SizedBox(height: 24));
    } else if (data is JumpPageSpanData) {
      final theme = Theme.of(context);
      final hasTokens = theme.extension<AppTokens>() != null;
      final colorScheme = theme.colorScheme;
      final chipBg = userSetting.isEInkMode
          ? colorScheme.surfaceContainerLow
          : (hasTokens
                ? colorScheme.primaryContainer.withValues(alpha: 0.45)
                : const Color(0xFFEADDFF));
      final chipFg = userSetting.isEInkMode
          ? colorScheme.onSurface
          : (hasTokens ? colorScheme.primary : const Color(0xFF6750A4));
      final borderColor = userSetting.isEInkMode
          ? colorScheme.outline
          : chipFg.withValues(alpha: 0.35);
      return WidgetSpan(
        alignment: PlaceholderAlignment.middle,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: GestureDetector(
            onTap: onJumpToPage != null
                ? () => onJumpToPage(data.pageNumber)
                : null,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: chipBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: borderColor, width: 1),
              ),
              child: Text(
                data.text,
                style: TextStyle(
                  color: chipFg,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
            ),
          ),
        ),
      );
    } else if (data.type == NovelSpansType.jumpUri) {
      final theme = Theme.of(context);
      final linkColor =
          (theme.extension<AppTokens>() != null
              ? theme.colorScheme.primary
              : null) ??
          const Color(0xFF6750A4);
      final displayText = data is JumpUriSpanData
          ? data.displayText
          : data.text;
      final targetUrl = data is JumpUriSpanData ? data.url : data.text;
      return TextSpan(
        text: displayText,
        style: TextStyle(color: linkColor, decoration: TextDecoration.underline),
        recognizer: TapGestureRecognizer()
          ..onTap = () => openJumpUriDialog(context, targetUrl),
      );
    } else if (data is PixivImageSpanData) {
      final trueId = data.illustId;
      final targetIndex = data.targetIndex;
      final illust = data.illust;
      final key = data.text;

      return TextSpan(
        children: [PixivImageSpan(trueId, targetIndex, key, illust)],
        recognizer: TapGestureRecognizer()
          ..onTap = () {
            final illustLabel =
                AppLocalizations.of(context)?.illust ?? 'Illust';
            Leader.push(
              context,
              IllustLightingPage(id: trueId),
              icon: const Icon(Icons.image_outlined),
              title: Text('$illustLabel $trueId'),
            );
          },
      );
    } else if (data.type == NovelSpansType.uploadedImage) {
      return UploadedImageSpan(data.text);
    }
    return TextSpan(text: data.text);
  }
}

enum NovelSpansType {
  normal,
  newPage,
  chapter,
  pixivImage,
  uploadedImage,
  jumpUri,
  rb,
}

@immutable
class NovelSpansData {
  final NovelSpansType type;
  final String text;

  const NovelSpansData(this.type, this.text);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is NovelSpansData &&
        other.runtimeType == runtimeType &&
        other.type == type &&
        other.text == text;
  }

  @override
  int get hashCode => Object.hash(runtimeType, type, text);
}

@immutable
class RubySpanData extends NovelSpansData {
  final String base;
  final String ruby;

  const RubySpanData(this.base, this.ruby)
    : super(NovelSpansType.rb, '$base($ruby)');

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is RubySpanData && other.base == base && other.ruby == ruby;
  }

  @override
  int get hashCode => Object.hash(type, base, ruby);
}

@immutable
class JumpUriSpanData extends NovelSpansData {
  final String title;
  final String url;

  const JumpUriSpanData({required this.title, required this.url})
    : super(NovelSpansType.jumpUri, url);

  String get displayText => title.isNotEmpty ? title : url;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is JumpUriSpanData && other.title == title && other.url == url;
  }

  @override
  int get hashCode => Object.hash(type, title, url);
}

@immutable
class JumpPageSpanData extends NovelSpansData {
  final int pageNumber;

  const JumpPageSpanData(this.pageNumber)
    : super(NovelSpansType.normal, '→ Page $pageNumber');

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is JumpPageSpanData && other.pageNumber == pageNumber;
  }

  @override
  int get hashCode => Object.hash(runtimeType, pageNumber);
}

@immutable
class PixivImageSpanData extends NovelSpansData {
  final int illustId;
  final int targetIndex;
  final NovelIllusts? illust;

  const PixivImageSpanData(
    this.illustId,
    this.targetIndex,
    String text,
    this.illust,
  ) : super(NovelSpansType.pixivImage, text);

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PixivImageSpanData &&
        other.illustId == illustId &&
        other.targetIndex == targetIndex &&
        other.text == text &&
        other.illust == illust;
  }

  @override
  int get hashCode => Object.hash(type, illustId, targetIndex, text, illust);
}
