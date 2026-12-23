import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart' show userSetting;
import 'package:pixez/page/hello/recom/recom_user_page.dart';
import 'package:pixez/page/hello/recom/recom_user_store.dart';
import 'package:pixez/theme/app_tokens.dart';
import 'package:pixez/utils/haptic_util.dart';

class RecomUserRoad extends StatefulWidget {
  final RecomUserStore? recomUserStore;

  const RecomUserRoad({super.key, this.recomUserStore});

  @override
  State<RecomUserRoad> createState() => _RecomUserRoadState();
}

class _RecomUserRoadState extends State<RecomUserRoad> {
  late RecomUserStore _recomUserStore;

  @override
  void initState() {
    super.initState();
    _recomUserStore =
        widget.recomUserStore ?? (RecomUserStore(null)..fetch());
  }

  @override
  void didUpdateWidget(covariant RecomUserRoad oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.recomUserStore != null &&
        !identical(widget.recomUserStore, _recomUserStore)) {
      _recomUserStore = widget.recomUserStore!;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = AppTokens.of(context);
    final bool isEInk = userSetting.isEInkMode;

    return Observer(
      builder: (context) {
        if (_recomUserStore.users.isEmpty) {
          return const SizedBox(height: 48);
        }
        return Tooltip(
          message: I18n.of(context).recommend_for_you,
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Material(
              color: isEInk
                  ? colorScheme.surface
                  : colorScheme.surfaceContainerLow,
              shape: StadiumBorder(
                side: BorderSide(
                  color: isEInk
                      ? colorScheme.outline
                      : colorScheme.outlineVariant.withValues(alpha: 0.55),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () {
                  HapticUtil.selectionClick();
                  Leader.push(
                    context,
                    RecomUserPage(recomUserStore: _recomUserStore),
                  );
                },
                child: SizedBox(
                  height: 48,
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(
                      start: tokens.spacingSm,
                      end: tokens.spacingXs,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            physics: const ClampingScrollPhysics(),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (
                                  var i = 0;
                                  i < _recomUserStore.users.length;
                                  i++
                                ) ...[
                                  if (i > 0) const SizedBox(width: 4),
                                  _buildUserAvatar(context, i),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.chevron_right,
                          size: 20,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildUserAvatar(BuildContext context, int index) {
    final data = _recomUserStore.users[index];
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      height: 34,
      width: 34,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.4),
          width: 1,
        ),
      ),
      child: CircleAvatar(
        backgroundColor: colorScheme.surfaceContainerHigh,
        backgroundImage: PixivProvider.url(
          data.user.profileImageUrls.medium,
          preUrl: data.user.profileImageUrls.medium,
        ),
        radius: 17.0,
      ),
    );
  }
}
