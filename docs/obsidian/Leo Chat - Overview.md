---
title: Leo Chat — Loyiha Markazi
date: 2026-12-29
tags:
  - leo-chat
  - flutter
  - go
  - startup
aliases:
  - Leo Chat Overview
---

# Leo Chat — Loyiha Markazi

> [!abstract] Qisqacha
> **Leo Chat** — Flutter (Cupertino + BLoC) mijoz ilovasi, Go modular monolith backend va PostgreSQL asosidagi real-time chat tizimi.
> Vizual sxema: [[Leo Chat - Architecture.canvas]]

## Asosiy Qismlar

- **Mobile / Web (`apps/mobile`)**: Cupertino UI, `flutter_bloc`, `ApiClient`, `RealtimeService`, Secure Storage cache (birinchi 50 ta chat + incremental `sync_cursor`).
- **Backend (`backend`)**: Go HTTP API (`/api/v1`), Auth (Email/parol, Google, Telegram, JWT/refresh), Chat & Call lifecycle, WebSocket Hub.
- **Database & Infra**: PostgreSQL (`pgxpool`), SQL migratsiyalar (`backend/migrations/`), Docker Compose, Render blueprint, Cloudflare Pages (Web SPA).

## Keyingi Amaliy Qadamlar

- [ ] Web uchun xavfsiz WebSocket autentifikatsiya yo‘lini joriy etish
- [ ] Agora RTC client integratsiyasi va incoming call lifecycle’ni yakunlash
- [ ] Audio fayllar uchun doimiy/object storage qo‘shish
- [ ] Ko‘p backend instance uchun shared pub/sub va presence store qo‘shish
- [ ] Test qamrovini kengaytirish va performance profiling o‘tkazish

> [!warning] Joriy cheklovlar
> - `RealtimeService` web platformada Bearer header yubora olmagani uchun WS ulanishini o‘tkazib yuboradi.
> - `ApiCallRepository` hozircha `NotConfiguredFailure` qaytaradi (Agora RTC ulanmagan).
> - Audio fayllar `MEDIA_DIR` ostida lokal saqlanadi; vaqtinchalik diskda restart paytida yo‘qolishi mumkin.
