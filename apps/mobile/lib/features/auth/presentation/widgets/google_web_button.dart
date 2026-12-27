import 'package:cupertino_ui/cupertino_ui.dart';

import 'google_web_button_stub.dart'
    if (dart.library.js_interop) 'google_web_button_web.dart' as impl;

/// Renders the official Google Identity Services button on Web.
/// Returns `null` on non-Web platforms.
Widget? buildGoogleWebButton({required bool isDark}) =>
    impl.buildGoogleWebButton(isDark: isDark);
