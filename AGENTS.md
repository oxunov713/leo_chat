# Agent yo‘riqnomasi

Ushbu fayl `leo_chat` repozitoriysida ishlaydigan agentlar uchun loyiha qoidalarini belgilaydi.

## Kontekstni o‘qish

- Har sessiya boshida faqat `PROGRESS.md` ni o‘qi.
- Qolgan hujjatlarni kerak bo‘lgandagina och:
    - tizim tuzilishi yoki ma’lumot oqimi noma’lum bo‘lsa: `architecture.md`
    - REST o‘zgarsa: `docs/openapi.yaml`
    - WebSocket o‘zgarsa: `docs/realtime-events.md`
    - backend sozlamasi yoki deploy: `backend/README.md`, `backend/DEPLOY.md`
    - Flutter sozlamasi yoki build: `apps/mobile/README.md`
    - loyiha bilan umumiy tanishuv kerak bo‘lsa: `README.md`
- Butun repozitoriyni skanerlama. Avval qidiruv bilan kerakli faylni top, keyin och.

## Repozitoriy tuzilishi

- `apps/mobile/` — Flutter, Cupertino UI va `flutter_bloc` asosidagi ilova.
- `backend/` — Go HTTP API, PostgreSQL adapterlari va migratsiyalar.
- `docs/` — REST va WebSocket shartnomalari.
- `docker-compose.yml` — lokal PostgreSQL xizmati.
- `render.yaml` — Render API xizmati blueprint’i.

## Ishlash qoidalari

1. Mavjud feature va qatlam chegaralarini saqla. Flutter’da `domain/`, `data/`, `presentation/` ajratilishini davom ettir; backend’da HTTP handler, auth/domain logikasi va PostgreSQL kodini tegishli paketlarda tut.
2. REST endpoint yoki JSON shakli o‘zgarsa, `docs/openapi.yaml`, bog‘liq Flutter API repository’lari va kerakli hujjatlarni birga yangila. WebSocket xabarlari o‘zgarsa, `docs/realtime-events.md` va Flutter realtime ishlovini tekshir.
3. Schema o‘zgarishini `backend/migrations/` ichiga yangi tartiblangan SQL migratsiyasi sifatida qo‘sh. Mavjud migratsiyalarni qayta yozma.
4. Maxfiy kalit, token yoki shaxsiy `.env` qiymatlarini repozitoriyga kiritma. Namunaviy sozlamalar `backend/.env.example` ichida, Flutter’ning ommaviy build sozlamalari `--dart-define` orqali beriladi. OAuth client secret faqat backend’da bo‘lsin.
5. Backend API va WebSocket’da autentifikatsiya hamda conversation membership tekshiruvlarini saqla. Yangi hodisalar faqat vakolatli a’zolarga uzatilsin.
6. Go kodi `gofmt`, Dart kodi loyiha formatter/lint qoidalariga mos bo‘lsin. Foydalanuvchiga ko‘rinadigan matnlarni Flutter’dagi `AppStrings` uslubida qo‘sh.
7. Hujjatlarda kodning hozirgi holatini yoz. Rejalashtirilgan yoki qisman ishlaydigan imkoniyatni tayyor deb ta’riflama.
## Ish chegarasi

- Faqat so‘ralgan vazifani bajar. So‘ralmagan refactoring qilma.
- Yangi dependency qo‘shishdan oldin so‘ra.
- Ma’lumotni o‘chiradigan buyruqlar, `git push` va deploy’dan oldin ruxsat so‘ra.
- Vazifa noaniq yoki katta bo‘lsa, avval qisqa reja ber.

## Asosiy buyruqlar

PostgreSQL (repo ildizidan):

```powershell
docker compose up -d postgres
```

Backend (avval `backend/.env.example` nusxasidan `backend/.env` yaratib, sozlamalarni kirit):

```powershell
cd backend
go run ./cmd/migrate
go run ./cmd/api
```

Flutter:

```powershell
cd apps/mobile
flutter pub get
flutter run
```

## Tekshirish

- Backend o‘zgarsa (`backend/` ichida): `go test ./...`
- Flutter o‘zgarsa (`apps/mobile/` ichida): `flutter analyze` va `flutter test`
- Xato yoki bajarilmagan tekshiruvlarni javobda aniq ayt.

## Vazifa tugagach

- `PROGRESS.md` ni yangila: nima qilindi, nima qoldi, qaysi tekshiruv o‘tdi yoki o‘tmadi.
- Uni qisqa tut (taxminan 60 qator). Eskirgan tafsilotlarni o‘chir, tarix git’da bor.
- Javobda o‘zgargan fayllarni qisqacha sanab o‘t.
- Ish bajarilganda versiyani 1 taga o'zgartir