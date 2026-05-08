# Salamtak (سلامتك) — Project Guidelines

## Overview

PPE safety monitoring app built with Flutter. Arabic-only UI, three user roles (admin, safety officer, worker), real-time alert push via WebSocket + FCM.

## Architecture

**Feature-First** with three layers per feature:

```
lib/
  core/           # Shared models, network config, utilities, widgets
  features/
    <feature>/
      data/         # Models + API service classes
      cubit/        # State management (Cubit or ChangeNotifier)
      presentation/ # Screens and UI widgets
```

Features: `auth`, `dashboard`, `safety_alerts`, `analytics`, `user_management`, `worker_history`, `zone_access`

Key core files:
- `core/network/api_constants.dart` — base URL + all endpoint paths
- `core/utils/app_colors.dart` — full color palette ("Atmospheric Precision" design system)
- `core/utils/fcm_service.dart` — Firebase Cloud Messaging setup
- `core/utils/secure_storage_service.dart` — JWT + user data persistence
- `core/models/user_model.dart` — `AppUser` model with role-based routing

## Build and Test

```bash
flutter pub get          # Install dependencies
flutter analyze          # Static analysis
flutter build apk        # Android build
flutter test             # Run tests
```

## Code Style

- **State management**: Use `Cubit` (flutter_bloc) for new features. Existing `ChangeNotifier` usage is legacy — migrate when touching those files.
- **Arabic text**: Hardcoded Arabic strings directly in widgets (no localization framework).
- **RTL layout**: Wrap root of every screen with `Directionality(textDirection: TextDirection.rtl)`.
- **Fonts**: `GoogleFonts.notoKufiArabic()` for headlines, `GoogleFonts.cairo()` for body text. Theme-level uses `Inter`.
- **Colors**: Always use `AppColors.*` constants from `core/utils/app_colors.dart`. Primary: `#005EA4`.
- **HTTP**: Use `package:http` with `Authorization: Bearer $token` header. Register new endpoints in `api_constants.dart`.

## Conventions

- New API endpoints → add path constant to `api_constants.dart`, create service in `data/`, wire through cubit.
- New features → follow `data/` + `cubit/` + `presentation/` structure. See `.agents/skills/feature-scaffold/` for the full workflow.
- Route names defined in `main.dart` — static routes in `routes:`, dynamic in `onGenerateRoute`.
- Role enum: `admin=0`, `safetyOfficer=1`, `worker=2` (from `UserRole` in `user_model.dart`).
- WebSocket used for real-time alerts — see `OfficerAlertsCubit` and `AlertsNotifier` for patterns.

## Pitfalls

- **Base URL is a hardcoded IP** (`http://62.84.179.155:8080`) — no environment switching yet.
- **Some cubits are stubs**: `auth/cubit/cubit.dart` and `user_management/cubit/cubit.dart` are placeholders.
- **Zone access** still uses mock data — no real API connected.
- **Firebase init is wrapped in try/catch** — app won't crash without `google-services.json` but FCM will be silent.
- **No shared widget library yet** — `core/widgets/widgets.dart` is empty.
