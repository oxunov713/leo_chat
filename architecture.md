# Arxitektura

Leo Chat — Flutter mijoz ilovasi, Go modular monolith backend va PostgreSQL’dan tashkil topgan chat tizimi. REST asosiy CRUD va command oqimlari uchun, WebSocket esa realtime xabarlar uchun ishlatiladi.

## Yuqori darajadagi ko‘rinish

```text
Flutter ilova (apps/mobile)
  UI (Cupertino) → BLoC → Repository interface
                         ├─ Mock repository (USE_MOCK_DATA=true)
                         └─ API repository → ApiClient → Go REST API
                                  └────────→ RealtimeService → WebSocket

Go API (backend)
  cmd/api → httpapi router → auth/chat handler va service logikasi
                                  ├─ PostgreSQL (pgxpool)
                                  ├─ migrations runner (cmd/migrate)
                                  ├─ lokal audio media katalogi
                                  └─ realtime Hub (WebSocket)
```

## Flutter ilovasi

Kirish nuqtasi `apps/mobile/lib/main.dart`; `app.dart` `CupertinoApp`, asosiy BLoC provider’lar va autentifikatsiya/qo‘ng‘iroq gate’ini yaratadi.

- `features/*/domain/` — entity va repository interfeyslari.
- `features/*/data/` — mock va HTTP API repository implementatsiyalari.
- `features/*/presentation/` — ekranlar, widgetlar, event/state va BLoC’lar.
- `core/di/service_locator.dart` — `AppConfig.useMockData` asosida mock yoki API repository tanlaydi.
- `core/network/api_client.dart` — HTTP so‘rovlari va token bilan ishlash; `core/storage/token_storage.dart` token saqlash interfeysi.
- `core/network/realtime_service.dart` — WebSocket JSON hodisalarini oqim sifatida feature qatlamiga beradi.
- `core/theme`, `core/widgets`, `core/l10n` — umumiy iOS uslub, UI elementlari va markaziy matnlar.

`AppConfig` API/WS URL va provider’larning ommaviy client ID’larini `--dart-define` dan oladi. `USE_MOCK_DATA` standart holatda `false`; demo yoki preview uchun `true` berilishi mumkin. WebSocket klienti hozir web’da Bearer header yubora olmagani sabab ulanishni o‘tkazib yuboradi.

## Backend

`backend/cmd/api/main.go` sozlamalarni yuklaydi, PostgreSQL pool ochib tekshiradi, auth service va HTTP serverni ishga tushiradi hamda signal kelganda serverni toza yopadi. `internal/httpapi/server.go` health/readiness, auth, chat va realtime handler’larini bir routerga birlashtiradi; CORS va security header middleware qo‘llanadi.

- `internal/config/` — muhit va `.env` sozlamalari.
- `internal/auth/` — auth use-case, token/session logikasi, provider tekshiruvi va auth HTTP handler’lari.
- `internal/chat/` — conversation, member, message, media va call endpoint’lari hamda ularga oid SQL operatsiyalar.
- `internal/store/postgres/` — auth uchun PostgreSQL repository adapteri.
- `internal/realtime/` — bearer token bilan tekshiriladigan WebSocket hub, subscribe va event uzatish.
- `internal/httpx/` — JSON javoblari va CORS yordamchilari.
- `internal/migration/`, `migrations/`, `cmd/migrate/` — SQL migratsiyalarini embed qilib qo‘llash.

REST API `/api/v1` ostida. Endpointlarning to‘liq request/response tafsilotlari `docs/openapi.yaml` da. Migratsiyalar `backend/migrations/` ichida ketma-ket SQL fayllar; `cmd/migrate` ularni qo‘llaydi.

## Ma’lumot modeli

Asosiy jadvallar: `users`, `auth_identities`, `refresh_sessions`, `conversations`, `conversation_members`, `messages`, `message_user_hides`, `message_pins`, `attachments`, `call_sessions`, `call_participants` va `device_push_tokens`.

Direct suhbatlar `direct_key` bilan takrorlanishdan himoyalanadi; group suhbatlarda `direct_key` bo‘lmaydi. Message’lar text/voice/audio/system turida, reply/forward aloqalari va attachment reference’lari bilan saqlanadi. `message_user_hides` foydalanuvchi uchun yashirishni, `deleted_at` esa umumiy o‘chirish holatini ifodalaydi. Read cursor conversation member’da saqlanadi.

## Autentifikatsiya va realtime

Client auth endpointlaridan access/refresh token oladi. Himoyalangan REST so‘rovlari access token bilan bajariladi; WebSocket upgrade ham Bearer token bilan tekshiriladi. WebSocket ulanishi suhbatga a’zo bo‘lishni tekshiradi va faqat tegishli conversation’ga obuna bo‘lgan client’ga hodisa uzatishi kerak. WebSocket doimiy saqlash emas: qayta ulanishda client REST orqali tarix va read cursor’ni yangilaydi.

Realtime event nomlari va payload shakllari uchun `docs/realtime-events.md` shartnoma hisoblanadi. Hujjat barcha rejalashtirilgan mutation/call event’lari backend’da to‘liq amalga oshirilganini anglatmaydi; backend README’da event qamrovi to‘liq emasligi qayd etilgan, shu bois kod bilan solishtirish lozim.

## Sozlash va ishga tushirish

Lokal PostgreSQL’ni `docker-compose.yml` orqali ishga tushiring. `backend/.env.example` faylini `backend/.env` qilib nusxalang, keyin `backend` katalogidan migratsiya va API’ni ishga tushiring. Flutter’ni `apps/mobile` katalogidan ishga tushiring; zarur bo‘lsa API/WS URL’larini `--dart-define` bilan o‘zgartiring. Render sozlamalari `render.yaml` va `backend/DEPLOY.md` da.

Backend ishga tushganda DB’ga ulanadi; `/healthz` jarayon javobini, `/readyz` esa DB tayyorligini tekshiradi. Lokal audio fayllar `MEDIA_DIR` (standart `./data/media`) ichida saqlanadi; vaqtinchalik fayl tizimida bu joyni doimiy saqlash deb bo‘lmaydi.

