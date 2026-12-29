import 'package:firebase_core/firebase_core.dart';
import 'package:cupertino_ui/cupertino_ui.dart';

import 'app.dart';
import 'core/config/app_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (AppConfig.firebaseApiKey.isNotEmpty &&
      AppConfig.firebaseAppId.isNotEmpty &&
      AppConfig.firebaseMessagingSenderId.isNotEmpty &&
      AppConfig.firebaseProjectId.isNotEmpty) {
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: AppConfig.firebaseApiKey,
          appId: AppConfig.firebaseAppId,
          messagingSenderId: AppConfig.firebaseMessagingSenderId,
          projectId: AppConfig.firebaseProjectId,
          storageBucket: AppConfig.firebaseStorageBucket.isEmpty
              ? null
              : AppConfig.firebaseStorageBucket,
          iosBundleId: AppConfig.firebaseIosBundleId,
        ),
      );
    } catch (_) {
      // App remains usable while Firebase project options are not configured.
    }
  }
  runApp(const LeoChatApp());
}
