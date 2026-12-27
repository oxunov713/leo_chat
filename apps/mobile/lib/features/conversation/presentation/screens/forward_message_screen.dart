import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/l10n/app_strings.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/ios_avatar.dart';
import '../../../chat_list/presentation/bloc/chat_list_bloc.dart';

/// Modal sheet/screen to select a target chat when forwarding a message.
class ForwardMessageScreen extends StatelessWidget {
  const ForwardMessageScreen({super.key, required this.onSelectChatId});

  final ValueChanged<String> onSelectChatId;

  @override
  Widget build(BuildContext context) {
    final background =
        CupertinoDynamicColor.resolve(AppColors.background, context);
    final chats = context.watch<ChatListBloc>().state.allChats;

    return CupertinoPageScaffold(
      backgroundColor: background,
      navigationBar: CupertinoNavigationBar(
        middle: const Text(AppStrings.forwardToTitle),
        leading: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(AppStrings.cancel),
        ),
      ),
      child: SafeArea(
        child: ListView(
          children: [
            CupertinoListSection.insetGrouped(
              children: chats
                  .map(
                    (chat) => CupertinoListTile(
                      leading: IosAvatar(
                        name: chat.title,
                        size: 40,
                        isGroup: chat.isGroup,
                        isOnline: chat.isOnline,
                      ),
                      title: Text(chat.title),
                      subtitle: Text(
                        chat.isGroup
                            ? AppStrings.groupLabel
                            : AppStrings.directLabel,
                      ),
                      trailing: const CupertinoListTileChevron(),
                      onTap: () {
                        onSelectChatId(chat.id);
                        Navigator.of(context).pop();
                      },
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }
}
