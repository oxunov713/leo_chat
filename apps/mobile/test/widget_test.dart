import 'package:flutter_test/flutter_test.dart';
import 'package:leo_chat/app.dart';
import 'package:leo_chat/core/l10n/app_strings.dart';
import 'package:leo_chat/features/auth/data/repositories/mock_auth_repository.dart';

void main() {
  testWidgets('LeoChatApp renders Uzbek welcome screen initially',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      LeoChatApp(authRepository: MockAuthRepository()),
    );
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.welcomeTitle), findsOneWidget);
    expect(find.text(AppStrings.signIn), findsOneWidget);
    expect(find.text(AppStrings.register), findsOneWidget);
  });
}
