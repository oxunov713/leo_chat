# Loyiha holati

Oxirgi ko‘rib chiqish: 2026-12-29. Versiya: `1.0.7+8`.

## Hozir mavjud

- **Auth va profil:** Email/parol, Google va Telegram OAuth/OIDC, JWT/refresh session, profil tahrirlash, `IosAvatar` rasm ko‘rsatish va initials fallback.
- **Chatlar va xabarlar:** Chat list (`other_user.is_online`, lokal vaqt va kalendar sana formati, bo‘sh suhbat preview, realtime yangi suhbat sync), `ConversationBloc` (matn, reply, edit, pin, delete, forward, deduplikatsiya, read/unread cursor), foydalanuvchi qidiruvi (`@username` va ism).
- **Boshqa foydalanuvchi profili:** Shaxsiy suhbat sarlavhasidan va guruh a’zolari ro‘yxatidan `PeerProfileScreen` ochiladi (`username`, `bio`, onlayn/last-seen holati, qo‘ng‘iroq yoki to‘g‘ridan-to‘g‘ri chat boshlash).
- **Realtime WebSocket (Mobile & Web):** Native ilovalar `Authorization: Bearer` orqali, Web mijoz esa `POST /api/v1/realtime/ticket` dan olingan bir martalik `?ticket=` orqali `/api/v1/realtime` ga ulanadi.
- **Media (Cloudflare R2 + lokal fallback):** `backend/internal/media/store.go` R2 env’lari berilganda Cloudflare R2 ga yozadi/o‘qiydi; bo‘lmasa `MEDIA_DIR` ga saqlaydi.
- **Qo‘ng‘iroqlar (LiveKit) va ruxsatlar:** `ApiCallRepository` va `CallBloc` `/api/v1/calls*` va `livekit_client` bilan ulangan (`000004_livekit_call_provider.up.sql` migratsiyasi bilan); Android (`AndroidManifest.xml`), iOS (`Info.plist`) va Web (`_headers` `Permissions-Policy`) mikrofon/kamera ruxsatlari qo‘shilgan; `CallBloc` xatoliklari `CupertinoAlertDialog` orqali ko‘rsatiladi va `ActiveCallScreen` `VideoTrackRenderer` bilan ishlaydi (`LIVEKIT_URL`, `LIVEKIT_API_KEY`, `LIVEKIT_API_SECRET` sozlanganda).

## Ochiq ishlar va cheklovlar

- **Ko‘p instance’li backend:** Presence va WS hub hozir bitta backend instance xotirasida ishlaydi; ko‘p instance uchun shared pub/sub (Redis) kerak.
- **Push bildirishnomalar:** `device_push_tokens` jadvali bor, ammo push notification yuborish oqimi hali ulanmagan.
- **Ovozli xabar yozish va avatar yuklash (UI):** `ApiConversationRepository.sendVoiceMessage` va profil rasmi yuklash UI hali serverga ulanmagan.
- **Test qamrovi:** Backend’da Go unit/integration testlar hali yozilmagan (`go test ./...` `[no test files]`).

## So‘nggi tekshiruv (2026-12-29)

- `gofmt -w .` va `go test ./...` (`backend/`): xatosiz o‘tdi (`[no test files]`).
- `flutter analyze` va `flutter test` (`apps/mobile/`): xatosiz o‘tdi (6/6 test; 6 ta mavjud `info` lint).
