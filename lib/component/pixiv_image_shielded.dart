import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/constants.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/illust.dart';

Widget buildHIsNotAllowedImage(
  BuildContext context, {
  bool excludeFromSemantics = false,
  BoxFit? fit,
}) {
  return Container(
    color: Colors.white, // md3-color-allow: matches shielded placeholder asset background
    child: Image.asset(
      Constants.no_h,
      fit: fit,
      excludeFromSemantics: excludeFromSemantics,
      semanticLabel: excludeFromSemantics ? null : I18n.of(context).no_h,
    ),
  );
}

class PixivImageShielded extends StatefulWidget {
  final String url;
  final List<Tags> tags;
  final Widget? placeWidget;
  final bool fade;
  final BoxFit? fit;
  final bool? enableMemoryCache;
  final double? height;
  final double? width;
  final String? host;
  final String? semanticLabel;
  final bool excludeFromSemantics;

  PixivImageShielded(
    this.url, {
    super.key,
    required this.tags,
    this.placeWidget,
    this.fade = true,
    this.fit,
    this.enableMemoryCache,
    this.height,
    this.host,
    this.width,
    this.semanticLabel,
    this.excludeFromSemantics = false,
  });

  @override
  State<PixivImageShielded> createState() => _PixivImageShieldedState();
}

class _PixivImageShieldedState extends State<PixivImageShielded> {
  @override
  Widget build(BuildContext context) {
    return Observer(
      builder: (_) {
        if (userSetting.hIsNotAllow) {
          if (widget.tags.any((tag) => tag.name.startsWith('R-18'))) {
            return buildHIsNotAllowedImage(
              context,
              excludeFromSemantics: widget.excludeFromSemantics,
            );
          }
        }
        return PixivImage(
          widget.url,
          placeWidget: widget.placeWidget,
          fade: widget.fade,
          fit: widget.fit,
          enableMemoryCache: widget.enableMemoryCache,
          height: widget.height,
          width: widget.width,
          host: widget.host,
          semanticLabel: widget.semanticLabel,
          excludeFromSemantics: widget.excludeFromSemantics,
        );
      },
    );
  }
}
