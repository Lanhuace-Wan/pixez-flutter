import 'package:pixez/theme/app_feedback.dart';

class Toaster {
  static void downloadOk(String text) {
    AppFeedback.showMessage(text, duration: const Duration(seconds: 2));
  }

  static void showText(String text) {
    AppFeedback.showMessage(text);
  }
}
