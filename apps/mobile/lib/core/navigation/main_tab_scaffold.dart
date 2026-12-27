import 'package:cupertino_ui/cupertino_ui.dart';

import '../../features/call/presentation/screens/calls_tab_screen.dart';
import '../../features/chat_list/presentation/screens/chat_list_screen.dart';
import '../../features/profile/presentation/screens/profile_screen.dart';
import '../l10n/app_strings.dart';

/// Primary iOS tab navigation shell (Chats, Calls, Profile).
class MainTabScaffold extends StatelessWidget {
  const MainTabScaffold({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoTabScaffold(
      tabBar: CupertinoTabBar(
        items: const [
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.chat_bubble_2_fill),
            label: AppStrings.tabChats,
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.phone_fill),
            label: AppStrings.tabCalls,
          ),
          BottomNavigationBarItem(
            icon: Icon(CupertinoIcons.person_crop_circle_fill),
            label: AppStrings.tabProfile,
          ),
        ],
      ),
      tabBuilder: (context, index) {
        return CupertinoTabView(
          builder: (_) => switch (index) {
            0 => const ChatListScreen(),
            1 => const CallsTabScreen(),
            _ => const ProfileScreen(),
          },
        );
      },
    );
  }
}
