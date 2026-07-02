# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

**Salamtak (سلامتك)** — a Flutter PPE (personal protective equipment) safety-monitoring app. An AI vision backend detects safety violations (missing PPE, falls, restricted-zone entry) and this app surfaces them in real time to three roles: **worker** (sees own violations), **safety officer** (triages all site alerts, assigns unknown workers), and **admin** (user management). The UI is **Arabic-only, right-to-left**, with hardcoded strings (no localization framework). Tested on Flutter 3.41 / Dart SDK `^3.11.1`.

## Commands

```bash
flutter pub get                                    # install deps (run after editing pubspec.yaml)
flutter analyze                                    # static analysis — run before declaring work done
flutter test                                       # run all tests
flutter test test/widget_test.dart                 # run a single test file
flutter test --plain-name "Login screen renders"   # run a single test by name
flutter run                                         # run on a connected device/emulator
flutter build apk --debug                          # Android debug build (only after analyze passes)
```

There is currently one widget test (`test/widget_test.dart`); the suite is not a meaningful safety net yet.

## Architecture

### Feature-first layering
```
lib/
  core/          # shared across features
    models/      # AppUser (core/models/user_model.dart)
    network/     # api_constants.dart — base URL + ALL endpoint paths
    services/    # fcm_service, secure_storage_service, in_app_notification_service  (NOTE: services/, not utils/)
    utils/       # app_colors.dart (AppColors — "Atmospheric Precision" palette)
    widgets/     # shared widgets + widgets.dart barrel
  features/<feature>/
    data/          # API service classes + feature models
    cubit/         # state management
    presentation/  # screens (*_screen.dart) and embedded tab widgets (*_view.dart)
```
Features present: `auth`, `dashboard`, `safety_alerts`, `analytics`, `profile`, `user_management`, `worker_history`. (There is **no** `zone_access` feature folder — zone alerts are handled inside `safety_alerts`.)

Naming: top-level routed screens are `*_screen.dart`; widgets embedded as bottom-nav tab content (not navigated to directly) are `*_view.dart`.

### Auth & the token-threading model — read this before touching any networked screen
There is **no global auth state, DI container, or HTTP interceptor.** Understand this flow before adding API calls:

1. `LoginScreen` calls `AuthApiService.login()` (implements the `AuthService` interface). On success it persists the JWT via `SecureStorageService` **and** returns an `AppUser` carrying `token`, `userId`, and `role`.
2. The `AppUser` is passed forward through navigation as a route argument and read back with `ModalRoute.of(context)?.settings.arguments as AppUser?`.
3. From there the raw `token` string is threaded **by hand** into every service call as an `Authorization: Bearer $token` header. Services are mostly `static` methods taking `required String token`.

So: new screens receive auth via the `AppUser` route argument, and new service methods must accept a `token` parameter — do not reach for a global/singleton token.

Role codes from the API: **0 = admin, 1 = safetyOfficer, 2 = worker** (`AppUser.roleFromApi`). Post-login routing goes through `AppUser.getHomeRoute(role)` → `/admin-home`, `/officer-home`, `/worker-home`.

### State management is deliberately mixed
- **`flutter_bloc` Cubit** is the standard for newer features: `AuthCubit`, `OfficerAlertsCubit`, `AnalyticsCubit`, `ReportsCubit`, `ProfileCubit`, `UserManagementCubit`. Prefer Cubit for new work.
- **`AlertsNotifier extends ChangeNotifier`** ([lib/features/safety_alerts/cubit/alerts_notifier.dart](lib/features/safety_alerts/cubit/alerts_notifier.dart)) is the legacy worker-alerts store, driven in the UI via `AnimatedBuilder`. It intentionally mirrors Cubit semantics for a future migration — match its style if you extend it, don't rewrite it in passing.

State objects are **instantiated per-screen and passed down by constructor**, not provided globally. E.g. `WorkerHomeScreen` does `_notifier = AlertsNotifier()` in `initState` and hands it to child views as `WorkerAlertsView(notifier: _notifier, token: token)`. There is no app-wide `BlocProvider`/`MultiProvider` at the root.

Cubit error states carry **Arabic strings meant for direct display** (e.g. `AuthError('اسم المستخدم أو كلمة المرور غير صحيحة')`) — they are UI copy, not developer diagnostics.

### Two real-time channels + in-app banner
1. **WebSocket** (`ws://62.84.179.155:8080/alerts?userId=$userId`) — the live feed while the app is foregrounded. Both `AlertsNotifier` (worker) and `OfficerAlertsCubit` (officer) open their **own** connection. Screens tie the socket to the app lifecycle via `WidgetsBindingObserver`: disconnect on `paused`/`inactive`/`detached`/`hidden`, reconnect on `resumed`. Incoming JSON is parsed into an `AlertModel` and pushed to the top of the active list.
2. **FCM push** (`FcmService`) — background / terminated delivery, plus foreground local notifications for **high-priority only** (`type == FALL` or `severity == high`). The FCM token is fetched at login and sent in the `/auth/login` body as `fcmToken`. `FcmService.onNotificationTap` (wired in `main.dart`) navigates to `IncidentDetailView` via a global `navigatorKey`.
3. **`InAppNotificationService`** — a singleton holding the `navigatorKey`; renders an overlay banner whenever a WebSocket alert arrives (independent of any FCM notification).

Firebase init is wrapped in try/catch in `FcmService.init()` — the app runs fine without `google-services.json`, but FCM is silently disabled and `getToken()` returns null.

### Officer alerts aggregator (`safety_alerts/data/alerts_repository.dart`)
The officer feed fans out over **six** endpoints — PPE / Fall / Zone × Known / Unknown-worker — chosen by a **dual-axis filter**: `AlertFilterMode {all, unknown}` × `AlertTypeFilter {all, ppe, fall, zone}`. `_resolvePaths()` maps a filter combination to the set of paths, `Future.wait` dispatches them concurrently, then results are flattened and sorted newest-first. Pagination `hasReachedMax` is true only when **every** dispatched endpoint returned fewer than `_kPageLimit` (20) items. The worker feed uses a separate aggregator (`getUnifiedWorkerAlerts`) over PPE + Fall only (zone worker endpoint is not built yet).

### One polymorphic `AlertModel` for all alert types
A single `AlertModel` ([lib/features/safety_alerts/data/alert_model.dart](lib/features/safety_alerts/data/alert_model.dart)) covers every alert, discriminated by an `AlertType {ppe, zone, fall, unknown}` enum with type-specific nullable fields (`missingItem`, `severity`, `zoneId`). Type is parsed from the JSON `type` field; when that is missing (the per-type endpoints omit it), use `AlertModel.fromJsonWithPath(json, path)` which **infers the type from the endpoint URL**. Arabic labels, colors, and icons for each type live as getters on the model.

### Navigation
Routes are defined in [lib/main.dart](lib/main.dart): static entries in `routes:` (`/login`, `/officer-home`, `/worker-home`, `/admin-home`); argument-carrying routes (`/officer-alerts`, `/incident-detail`) in `onGenerateRoute`. Add navigable screens there.

## Conventions

- **New endpoint:** add the path constant to `core/network/api_constants.dart` (never hardcode a URL in a service), create/extend a service in the feature's `data/`, then wire it through the cubit.
- **RTL:** wrap every screen's root in `Directionality(textDirection: TextDirection.rtl, ...)`. Text fields also set `textDirection`/`textAlign: TextAlign.right`. In RTL a `prefixIcon` renders on the **right** (leading) side.
- **Fonts:** `GoogleFonts.notoKufiArabic()` for headlines/titles, `GoogleFonts.cairo()` for body/labels/buttons, `GoogleFonts.manrope()`/`inter()` for the rare English/numeric text. Theme default is Inter.
- **Colors:** use `AppColors.*` from `core/utils/app_colors.dart`. Primary is `#005EA4`, scaffold background `#F7F9FB`.
- **Networked screens:** always implement the three states — loading (`CircularProgressIndicator`), error (Arabic message + "إعادة المحاولة" retry), and empty ("لا يوجد بيانات").

Project-specific skills with detailed patterns live in `.agents/skills/`: `api-integration`, `feature-scaffold`, `rtl-arabic-ui`, `flutter-quality`. `.github/copilot-instructions.md` covers similar ground but has some stale paths (it lists `core/utils/` for services and calls some files stubs/empty — trust this file and the code over it).

## Backend contract quirks — do not "fix" these

- **Base URL is a hardcoded IP** (`http://62.84.179.155:8080`) in `api_constants.dart` — no environment switching. Cleartext HTTP, not HTTPS.
- **The confirm-alert request body key is the misspelled `"alerId"`** (not `"alertId"`) in `AlertsService.confirmAlerts` — this matches the backend contract; keep the typo.
- Alert endpoints treat `404` and an empty/`"null"` body as "no data" (return empty/null), not an error.
