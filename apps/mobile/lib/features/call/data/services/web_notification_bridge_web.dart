import 'dart:js_interop';

@JS('Notification.permission')
external String get _notificationPermission;

@JS('Notification.requestPermission')
external JSPromise<JSString> _requestPermission();

@JS('Notification')
extension type _JsNotification._(JSObject _) implements JSObject {
  external factory _JsNotification(
    String title,
    _JsNotificationOptions options,
  );
  external void close();
}

@JS()
@anonymous
extension type _JsNotificationOptions._(JSObject _) implements JSObject {
  external factory _JsNotificationOptions({
    String? body,
    String? tag,
    bool? requireInteraction,
  });
}

_JsNotification? _activeNotification;

Future<void> requestWebNotificationPermission() async {
  try {
    if (_notificationPermission == 'default') {
      await _requestPermission().toDart;
    }
  } catch (_) {
    // Ignore browsers without Notification API support.
  }
}

void showWebCallNotification({
  required String title,
  required String body,
}) {
  try {
    if (_notificationPermission != 'granted') return;
    _activeNotification?.close();
    _activeNotification = _JsNotification(
      title,
      _JsNotificationOptions(
        body: body,
        tag: 'leo-chat-call',
        requireInteraction: true,
      ),
    );
  } catch (_) {
    // Ignore notification errors in restricted browser contexts.
  }
}

void closeWebCallNotification() {
  try {
    _activeNotification?.close();
    _activeNotification = null;
  } catch (_) {
    // Ignore cleanup errors.
  }
}
