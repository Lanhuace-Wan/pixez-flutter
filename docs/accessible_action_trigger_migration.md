# Migrating Remaining `onLongPress` Handlers to `AccessibleActionTrigger`

`AccessibleActionTrigger` (`lib/component/accessible_action_trigger.dart`) provides a single reusable wrapper that resolves WCAG 2.2 SC 2.5.1 / SC 2.1.1 failures for secondary actions currently gated behind `onLongPress`:

- Preserves existing `onLongPress` for touch users (`enableLongPress: true`, or `false` when the child widget already wires `onLongPress`).
- Adds mouse right-click (`onSecondaryTap`).
- Adds keyboard activation (`Shift+F10` and `ContextMenu`) while ignoring events whenever an `EditableText` holds primary focus.
- Registers a `CustomSemanticsAction` for TalkBack, VoiceOver, and Narrator.
- Optionally pairs an explicit single-pointer `PixEzIconButton` (`showActionButton: true`) with a localized `semanticLabel`.

## Already Migrated Sites

1. `lib/page/picture/ugoira_loader.dart` — Ugoira encode & export bottom sheet (plus explicit overflow button in playback pill).
2. `lib/component/illust_card.dart` — Bookmark tag selection sheet (`TagForIllustPage`) on `StarIcon`.
3. `lib/page/picture/illust_lighting_page.dart` — Bookmark tag selection sheet on the bookmark `PixEzFab`.
4. `lib/page/picture/illust_detail_content.dart` — Tag action sheet (mute / bookmark / copy) on tag `ActionChip`s.
5. `lib/page/picture/user_follow_button.dart` — Private follow / `FollowDetailAlert` options on `UserFollowButton`.

## Migration Steps for Remaining `onLongPress` Handlers

For each remaining handler in `lib/`:

1. Extract the long-press callback into a named method (e.g., `Future<void> _openItemOptions(BuildContext context)`).
2. Wrap the trigger widget in `AccessibleActionTrigger`:
   ```dart
   AccessibleActionTrigger(
     actionLabel: I18n.of(context).more, // or a specific localized action label
     onTrigger: _openItemOptions,
     enableLongPress: false, // set true if removing GestureDetector.onLongPress
     showActionButton: true, // set false if an explicit button already exists nearby
     child: existingWidget,
   )
   ```
3. Run regression guards and tests:
   - `python3 tool/check_button_semantics.py`
   - `python3 tool/check_md3_colors.py`
   - `dart analyze`

## Remaining Inventory in `lib/`

- **Illustration & Media Views**:
  - `lib/page/zoom/photo_zoom_page.dart` (Save button secondary save without auto-star)
  - `lib/page/picture/illust_row_page.dart` (Bookmark FAB, tag chips, artwork image save sheet)
  - `lib/page/picture/illust_lighting_page.dart` (Artwork image save sheet, tag chips, related works)
  - `lib/page/picture/illust_detail_body.dart` (Legacy detail body image & tag actions)
  - `lib/page/picture/illust_multi_choice_save_sheet.dart` (Preview image in multi-choice save sheet)
  - `lib/component/illust_card.dart` (Card-level quick-save action)
- **Novels & Search**:
  - `lib/page/novel/component/novel_bookmark_button.dart` (Novel bookmark tag sheet)
  - `lib/page/novel/viewer/novel_viewer.dart` & `lib/page/novel/viewer/image_text.dart`
  - `lib/page/novel/search/novel_search_page.dart`
  - `lib/page/search/search_page.dart`, `search_history_section.dart`, `search_trending_grid.dart`, `search_suggestion_page.dart`
- **History, Shield, Profile & Utilities**:
  - `lib/page/history/history_page.dart` (Delete history item)
  - `lib/page/shield/shield_page.dart` & `lib/fluent/page/shield/shield_page.dart`
  - `lib/component/user_profile_header_sliver.dart` (Avatar save)
  - `lib/component/common_back_area.dart` & `lib/component/picker/colorpicker.dart`
