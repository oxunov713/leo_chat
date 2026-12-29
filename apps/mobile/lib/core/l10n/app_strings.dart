/// Centralized UI strings ready for localization.
///
/// Initial language: Uzbek (O'zbekcha).
/// When multi-language ARB/intl localization is added, each getter maps
/// directly to an ARB key.
class AppStrings {
  const AppStrings._();

  // App
  static const String appName = 'Leo Chat';
  static const String mockModeBanner =
      'Namoyish rejimi (lokal ma’lumotlar). Haqiqiy server hali ulanmagan.';

  // Common actions
  static const String cancel = 'Bekor qilish';
  static const String done = 'Tayyor';
  static const String save = 'Saqlash';
  static const String retry = 'Qayta urinish';
  static const String edit = 'Tahrirlash';
  static const String delete = 'O‘chirish';
  static const String search = 'Qidirish';
  static const String send = 'Yuborish';
  static const String loading = 'Yuklanmoqda...';
  static const String back = 'Orqaga';
  static const String close = 'Yopish';
  static const String ok = 'OK';
  static const String errorTitle = 'Xatolik yuz berdi';
  static const String unknownError = 'Kutilmagan xatolik yuz berdi.';

  // Navigation tabs
  static const String tabChats = 'Suhbatlar';
  static const String tabCalls = 'Qo‘ng‘iroqlar';
  static const String tabProfile = 'Profil';

  // Welcome & Auth
  static const String welcomeTitle = 'Leo Chat’ga xush kelibsiz';
  static const String welcomeSubtitle =
      'Tez, xavfsiz va iOS uslubidagi zamonaviy muloqot ilovasi.';
  static const String signIn = 'Kirish';
  static const String register = 'Ro‘yxatdan o‘tish';
  static const String createAccount = 'Hisob yaratish';
  static const String alreadyHaveAccount = 'Hisobingiz bormi? Kirish';
  static const String noAccountYet = 'Hisobingiz yo‘qmi? Ro‘yxatdan o‘ting';
  static const String emailLabel = 'Elektron pochta';
  static const String emailPlaceholder = 'ism@namuna.uz';
  static const String passwordLabel = 'Parol';
  static const String passwordPlaceholder = 'Kamida 10 ta belgi';
  static const String firstNameLabel = 'Ism';
  static const String firstNamePlaceholder = 'Masalan, Amir';
  static const String lastNameLabel = 'Familiya';
  static const String lastNamePlaceholder = 'Masalan, Karimov';
  static const String usernameLabel = 'Foydalanuvchi nomi';
  static const String usernamePlaceholder = 'masalan, amir_k';
  static const String orContinueWith = 'Yoki quyidagilar orqali davom eting';
  static const String continueWithGoogle = 'Google orqali kirish';
  static const String continueWithApple = 'Apple orqali kirish';
  static const String continueWithFacebook = 'Facebook orqali kirish';
  static const String continueWithTelegram = 'Telegram orqali kirish';
  static const String providerNotConfiguredNote =
      'Sozlanmagan: haqiqiy kirish backend va OAuth kalitlari ulanganda ishlaydi.';
  static const String invalidEmailError = 'To‘g‘ri elektron pochta kiriting.';
  static const String shortPasswordError =
      'Parol kamida 6 ta belgidan iborat bo‘lishi kerak.';
  static const String requiredFieldError = 'Ushbu maydon to‘ldirilishi shart.';

  // Profile
  static const String profileTitle = 'Profil';
  static const String editProfile = 'Profilni tahrirlash';
  static const String bioLabel = 'Bio';
  static const String bioPlaceholder = 'O‘zingiz haqingizda qisqacha...';
  static const String changeAvatar = 'Rasmni o‘zgartirish';
  static const String signOut = 'Chiqish';
  static const String signOutConfirmTitle = 'Hisobdan chiqish';
  static const String signOutConfirmMessage =
      'Rostdan ham hisobingizdan chiqmoqchimisiz?';
  static const String profileUpdated = 'Profil yangilandi';
  static const String profileEmptyBio = 'Bio kiritilmagan';

  // Chat list
  static const String chatsTitle = 'Suhbatlar';
  static const String searchChatsPlaceholder = 'Suhbat va xabarlarni qidirish';
  static const String noChatsTitle = 'Hozircha suhbatlar yo‘q';
  static const String noChatsSubtitle =
      'Yangi suhbat boshlang yoki do‘stlaringizni taklif qiling.';
  static const String noSearchResultsTitle = 'Hech narsa topilmadi';
  static const String noSearchResultsSubtitle =
      'Boshqa kalit so‘z bilan qidirib ko‘ring.';
  static const String groupLabel = 'Guruh';
  static const String groupsLabel = 'Guruhlar';
  static const String directLabel = 'Shaxsiy';
  static const String noDirectChatsTitle = 'Shaxsiy suhbatlar yo‘q';
  static const String noGroupChatsTitle = 'Guruhlar yo‘q';
  static const String voiceMessagePreview = 'Ovozli xabar';
  static const String noMessagesYet = 'Hali xabarlar yo‘q';
  static const String unreadBadge = 'O‘qilmagan';
  static const String simulateIncomingCall = 'Kiruvchi qo‘ng‘iroqni sinash';

  // Conversation
  static const String messagePlaceholder = 'Xabar yozing...';
  static const String emptyConversationTitle = 'Xabarlar yo‘q';
  static const String emptyConversationSubtitle =
      'Birinchi xabarni yuborib suhbatni boshlang.';
  static const String reply = 'Javob berish';
  static const String forward = 'Yo‘naltirish';
  static const String pin = 'Qadash';
  static const String unpin = 'Qadashni olish';
  static const String deleteForMe = 'Mendan o‘chirish';
  static const String deleteForEveryone = 'Hammadan o‘chirish';
  static const String deletedMessageText = 'Xabar o‘chirildi';
  static const String editedTag = 'tahrirlangan';
  static const String forwardedFrom = 'Yo‘naltirilgan:';
  static const String pinnedMessageTitle = 'Qadalgan xabar';
  static const String replyingTo = 'Javob:';
  static const String editingMessage = 'Xabarni tahrirlash';
  static const String forwardToTitle = 'Kimga yo‘naltirish';
  static const String forwardedToast = 'Xabar yo‘naltirildi';
  static const String membersTitle = 'Guruh a’zolari';
  static const String onlineStatus = 'onlayn';
  static const String offlineStatus = 'yaqinda tarmoqda edi';
  static const String adminRole = 'Admin';
  static const String memberRole = 'A’zo';
  static const String readStatus = 'O‘qildi';
  static const String sentStatus = 'Yuborildi';
  static const String deliveredStatus = 'Yetkazildi';

  // Voice messages
  static const String recordingVoice = 'Yozilmoqda...';
  static const String tapToStopOrCancel = 'Yuborish yoki bekor qilish';
  static const String voiceSend = 'Ovozli xabarni yuborish';
  static const String voiceCancel = 'Bekor qilish';

  // Calls
  static const String callsTitle = 'Qo‘ng‘iroqlar';
  static const String callsEmptyTitle = 'Qo‘ng‘iroqlar tarixi bo‘sh';
  static const String callsEmptySubtitle =
      'Suhbat ichidan audio yoki video qo‘ng‘iroq boshlashingiz mumkin.';
  static const String audioCall = 'Audio qo‘ng‘iroq';
  static const String videoCall = 'Video qo‘ng‘iroq';
  static const String incomingAudioCall = 'Kiruvchi audio qo‘ng‘iroq...';
  static const String incomingVideoCall = 'Kiruvchi video qo‘ng‘iroq...';
  static const String calling = 'Chaqirilmoqda...';
  static const String connecting = 'Ulanmoqda...';
  static const String callEnded = 'Qo‘ng‘iroq tugadi';
  static const String accept = 'Qabul qilish';
  static const String decline = 'Rad etish';
  static const String mute = 'Ovozni o‘chirish';
  static const String unmute = 'Ovozni yoqish';
  static const String speaker = 'Karnay';
  static const String camera = 'Kamera';
  static const String cameraOff = 'Kamera o‘chiq';
  static const String endCall = 'Tugatish';
  static const String callMockNotice =
      'Namoyish qo‘ng‘irog‘i: haqiqiy qo‘ng‘iroqlar LiveKit/backend ulanganda ishlaydi.';
}
