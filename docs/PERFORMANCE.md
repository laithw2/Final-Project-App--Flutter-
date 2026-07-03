# Performance Guide — Salamtak

Working guide for keeping the app fast. Based on the official
[Flutter Performance Best Practices](https://docs.flutter.dev/perf/best-practices).
The full phased plan lives in the team wiki; this file is the always-on reference
plus a changelog of what has already landed.

## The frame budget

| Device | Total / frame | UI (build) thread | Raster thread |
|---|---|---|---|
| 60 Hz  | **16 ms** | ≤ 8 ms | ≤ 8 ms |
| 120 Hz | **8 ms**  | ≤ 4 ms | ≤ 4 ms |

Fast frames are not just about smoothness — they mean **better battery life, less
thermal throttling, and headroom on low-end devices** (our real target hardware:
mid/low-range Android phones used on-site).

## How to measure (do this before optimizing)

1. **Always profile in profile mode**, never debug (debug is intentionally slow):
   ```bash
   flutter run --profile
   ```
2. Measure on a **real low-end device**, not the emulator and not a flagship.
3. In **DevTools → Performance**, enable:
   - **Track layouts** — surfaces intrinsic layout passes (`$runtimeType intrinsics`).
   - **`checkerboardOffscreenLayers`** — flashes any `saveLayer()` / offscreen buffer.
4. In the IDE Flutter plugin, enable **"Show widget rebuild information"** —
   highlights frames over budget and counts rebuilds.

## Definition of Done for a performance ticket

- Before/after frame-time capture in **profile mode** on the reference device,
  attached to the PR.
- `flutter analyze` clean (no new issues vs. the baseline of 4 pre-existing infos).

## Enforced automatically

`analysis_options.yaml` turns these on so the analyzer nags on every save; they are
auto-fixable with `dart fix --apply`:

- `prefer_const_constructors`
- `prefer_const_constructors_in_immutables`
- `prefer_const_literals_to_create_immutables`
- `prefer_const_declarations`

`const` widgets are canonicalized, so Flutter skips rebuilding them entirely.

## Everyday rules (quick reference)

- **`const` everything** the analyzer will allow.
- **`AnimatedBuilder`/`AnimatedWidget`:** put anything that does *not* depend on the
  animation outside the `builder` (pass via `child:`, or scope the builder to only the
  animating widget). The `builder` runs every tick.
- **Opacity:** don't wrap shapes/text/images in the `Opacity` widget. Use a
  semitransparent color, `Image(opacity:)` / `FadeInImage` for images, or
  `AnimatedOpacity` in animations.
- **Clipping:** prefer `BoxDecoration(borderRadius:)` over `ClipRRect` for solid
  shapes; keep `Clip.antiAlias` (never `Clip.antiAliasWithSaveLayer`) when you must clip.
- **Long/paginated lists:** always `ListView.builder` / slivers, never a big
  `Column`/`ListView(children:)` inside a `SingleChildScrollView`.
- **Big `build()`s:** split into `StatelessWidget`s (not helper methods) along
  change-frequency boundaries, so static subtrees can be `const` and skip rebuilds.
- **`saveLayer()`:** keep it at zero. Watch `ShaderMask`, `ColorFilter`, `Chip`
  (`disabledColorAlpha != 0xff`), gradient/overflow `Text`.

## Changelog

### Sprint 1 — Phase 0 + low-hanging fruit
- Enabled `const` lint rules and ran `dart fix` (const sweep across the codebase).
- `salamtak_header.dart`: replaced the static `Opacity` watermark with the image's
  own `opacity:` paint (no offscreen layer). *(Plan 1.3)*
- `officer_home_screen.dart`: scoped the "مباشر" live-pill `AnimatedBuilder` to just
  the pulsing dot, so the pill background and label no longer rebuild every tick.
  *(Plan 1.2)*
- Documented the budget, profiling workflow, and Definition of Done (this file).

### Sprint 2 — Phase 2 core (state + worker home)
- `alerts_notifier.dart`: memoized `safetyScore` / `alertsToday` / `filteredHistory`
  (recomputed on data change in `_recomputeDerived`, not on every getter read), and
  switched `activeAlerts` / `confirmedHistory` / `confirmingIds` to non-copying
  `Unmodifiable*View`s allocated once. *(Plan 2.3 / 2.4)*
- `worker_home_screen.dart`: removed the whole-page `AnimatedBuilder` and scoped a
  `ListenableBuilder` to each of the two cards that read notifier state; extracted the
  static awareness section + tip card into `const _SafetyAwarenessSection` /
  `_TipCard` widgets so they are skipped on rebuild (also dropped the dead
  `hasAction`/`actionLabel` path). *(Plan 2.1 / 2.2)*

### Sprint 3 — Phase 2 lists + fonts
- `worker_alerts_view.dart`: converted the active-alerts list from
  `SingleChildScrollView` + `...map()` to `CustomScrollView` + `SliverList`
  (lazy `SliverChildBuilderDelegate`). *(Plan 2.5)*
- Audit correction: the **officer** feed (`officer_alerts_view.dart`) was already
  lazy (`CustomScrollView` + `SliverChildBuilderDelegate`, scroll-driven
  `fetchMoreAlerts`, pull-to-refresh), and `worker_history_view.dart` already uses
  `ListView.builder` for its data list (the `ListView` there is a fixed 4-chip
  filter row). No changes needed in either.
- Font bundling (2.6) is **deferred** — see "Bundling the fonts" below; it needs the
  binary `.ttf` files committed to the repo, which must be done manually.

## Bundling the fonts (Plan 2.6 — action required)

All text is rendered with `google_fonts` (`Cairo`, `NotoKufiArabic`, `Manrope`),
which **downloads font files over HTTP on first use**. On a cold start or offline
site this causes a fallback-font flash and competes with first-frame work. To fix,
bundle the fonts so they load from assets:

1. From [fonts.google.com](https://fonts.google.com), download the families/weights
   actually used (grep the code for `GoogleFonts.` — currently Cairo w400–w800,
   NotoKufiArabic w700–w900, Manrope w800/w900).
2. Put the `.ttf` files in `assets/google_fonts/` (e.g. `Cairo-Regular.ttf`,
   `Cairo-Bold.ttf`, `NotoKufiArabic-Bold.ttf`, …) along with the `OFL.txt` license.
3. Declare the folder in `pubspec.yaml`:
   ```yaml
   flutter:
     assets:
       - images/
       - assets/google_fonts/
   ```
4. Enforce no runtime fetching in `main()` so a missing file fails loudly in dev
   instead of silently going to the network:
   ```dart
   GoogleFonts.config.allowRuntimeFetching = false;
   ```
   `google_fonts` then loads the bundled files instead of fetching.

(Alternative: drop `google_fonts` entirely, declare the `.ttf`s under
`flutter: fonts:` with family names, and reference them through the `ThemeData`
`textTheme` — this fully removes the runtime-fetch path.)

## Phase 3 — rendering audit (no code changes; measure-gated)

A full audit of rendering-cost widgets across `lib/` found a clean baseline:

- **`saveLayer` triggers: none.** No `BackdropFilter`, `ShaderMask`, `ColorFilter`,
  `ImageFiltered`, or `Clip.antiAliasWithSaveLayer`.
- **`Opacity` widget: none.** All translucency uses semitransparent colors
  (`Color.withValues(alpha:)`) — the recommended approach.
- **List items are already repaint-isolated** — `SliverChildBuilderDelegate` /
  `ListView.builder` insert `RepaintBoundary`s by default.

Two items are flagged but **left as-is pending a profile-mode capture** — changing
them is a visual-layout redesign that shouldn't be done speculatively:

| Location | Issue | Severity | Fix if profiling shows jank |
|---|---|---|---|
| `worker_history_view.dart` `_buildTimelineEntry` | `IntrinsicHeight` per list item (stretches the timeline connector) | Low — small subtree; lazy list lays out only visible rows | Draw the connector via a `Stack`/`CustomPaint` background instead of `IntrinsicHeight` |
| `admin_home_screen.dart` stat-card row | `IntrinsicHeight` to equalize two stat cards | Negligible — built once, not per item | Give the cards a fixed height |

Also deferred to profiling: the app uses **53 `BoxShadow`s** across 13 files, and a few
cards stack three shadows. Fine on mid/high-end devices; if the raster thread is tight
on the low-end target, collapse the triple shadows to one or two.

**Bottom line:** there is no safe, non-speculative rendering change left to make. The
real next step is a **profile-mode capture on a low-end device** to decide whether the
two `IntrinsicHeight` sites or the shadow stacks actually cost anything.

## Offline-first sprint — WI-1: isolate JSON parsing

- `alerts_service.dart`: heavy list parsing now runs off the main isolate. A top-level
  `_parseAlerts` (the `compute` entry point) + a size-gated `_decodeAlerts` helper back
  the three list endpoints (`fetchAlertsByUsername`, `fetchAlertsFromEndpoint`,
  `fetchWorkerAlertsByType`). Payloads under `_kIsolateParseThreshold` (~50 KB) parse
  inline (isolate hop would cost more than it saves — e.g. 20-item officer pages); larger
  payloads (the unpaginated worker full-history load) offload to a background isolate.
  Method signatures are unchanged, so the aggregator, notifier, and cubit are untouched.
- Verified: `flutter analyze` clean; `test/isolate_parse_test.dart` confirms
  `List<AlertModel>` survives a real `compute()` round-trip (sendability). Runtime
  frame-time delta still needs a device profile capture.

## Offline-first sprint — WI-4a: local cache foundation

- New deps: `sqflite` + `path` (runtime), `sqflite_common_ffi` (dev, for off-device tests).
- `AlertModel.toMap()/fromMap()` — cache serialization (`timestamp` as epoch millis,
  `type` as enum name).
- `core/database/app_database.dart` — opens/creates the SQLite cache. One `alerts` table
  keyed by a **composite PK `(feed, alertId)`** (the same alert can live under a worker
  feed and an officer feed independently), plus an index on `(feed, conf, timestamp)`. A
  `debugPathOverride` hook lets tests point it at an in-memory DB.
- `features/safety_alerts/data/alert_cache_dao.dart` — `AlertCacheDao` with `upsertAll`
  (batch `INSERT OR REPLACE` = dedupe/merge), `getByFeed` (conf filter + newest-first +
  `limit`/`offset` paging), `countByFeed`, `newestTimestamp` (the incremental cursor), and
  `clearFeed`.
- Verified: `flutter analyze` clean; `test/alert_cache_dao_test.dart` runs the DAO against
  real in-memory SQLite (5 tests) — dedupe, conf-flip replace, ordering, pagination,
  cursor, feed isolation, eviction.

## Offline-first sprint — WI-4b: worker feed cache-first

- `alerts_notifier.dart`: `loadAlerts` is cache-first (feed key `worker:<userId>`). On
  entry it paints cached alerts instantly — no spinner when a cache exists — then refreshes
  from the network, re-renders, and `upsertAll`s. A failed refresh keeps showing cached
  data (offline-first) instead of erroring; only a cold, empty cache shows loading→error.
  `confirmAlert` writes the confirmed row through to the cache so re-entry isn't stale.
- `AlertsNotifier` gained an injectable `{repository, cache}` constructor (defaults to the
  real implementations) as a test seam — call sites are unchanged.
- Verified: `flutter analyze` clean; `test/alerts_notifier_cache_test.dart` (3 tests)
  drives `loadAlerts` through a fake repo + in-memory SQLite: cache-first render (no
  spinner on re-entry), offline resilience (network down → cached, no error), cold-cache
  loading→error fallback.

## Offline-first sprint — WI-4c: officer feed cache-first

- `officer_alerts_cubit.dart`: `_loadPage1` is cache-first, keyed per filter combination
  (`officer:<typeFilter>:<filterMode>`). It emits cached page 1 instantly (no spinner if
  cached), then refreshes page 1, `upsertAll`s, and re-emits; a failed refresh keeps cached
  data and only errors on a cold cache. `fetchMoreAlerts` upserts each fetched page.
  Network pagination is otherwise unchanged (cache-first covers page 1); filter switches
  are instant when that combination was previously cached.
- `OfficerAlertsCubit` gained an injectable `{repository, cache}` constructor as a test seam.
- Verified: `flutter analyze` clean; `test/officer_alerts_cubit_cache_test.dart` (3 tests)
  drive `_loadPage1` through a fake repo + in-memory SQLite — cache-first (no Loading on
  re-entry), offline (no Error), cold-cache Loading→Error.
- Deferred (WI-4d): `pushLiveAlert` (WebSocket) and `assignWorker` write-through. The
  latter changes feed membership (known↔unknown), so it's left to the refresh to reconcile.

## Offline-first sprint — WI-4d: live-channel + assign write-through

- **WebSocket write-through.** A live alert arriving over the socket is now persisted the
  moment it's shown, so it survives a background→foreground toggle or a screen re-entry
  instead of vanishing until the next fetch:
  - `alerts_notifier.dart` `pushRealTimeAlert` → `unawaited(_cache.upsertAll(worker:<id>, [alert]))`.
  - `officer_alerts_cubit.dart` `pushLiveAlert` → `unawaited(_cache.upsertAll(<feed>, [alert]))`,
    written only when the alert passed the active dual-axis filter (so the cache mirrors the
    feed it's keyed to). Both are fire-and-forget — the in-memory UI is already updated.
- **Assign write-through.** `assignWorker` now `upsertAll`s the patched alert (assigned
  worker, `isWorkerKnown` = true) into the current feed before emitting success, so a
  re-entry reads the assignment from cache rather than the stale "unknown" row.
- **Analytics dashboard cache (client-only, offline-first).** The officer analytics page is
  now cache-first, same shape as the alert feeds:
  - New generic `kv_cache` table (`app_database.dart`, schema **bumped to v2** with an
    `onUpgrade` that `CREATE TABLE IF NOT EXISTS`) + `KeyValueCacheDao` (`core/database/`),
    a domain-agnostic string-key → JSON-blob store for structured caches that aren't a list
    of alerts.
  - `OfficerDashboardStats.toJson()` mirrors `fromJson` for lossless round-tripping;
    `recentEvents` reuse `AlertModel.toMap/fromMap`.
  - `analytics_cubit.dart` `loadAnalytics` paints the cached dashboard instantly (no spinner
    when cached), refreshes both endpoints, re-emits, and re-caches under `analytics:officer`;
    a failed refresh keeps cached data and only errors on a cold cache. The selected
    `chartPeriod` is tracked so a background refresh doesn't drop the user's chosen tab.
  - `AnalyticsCubit` gained an injectable `{cache, fetchStats, fetchEvents}` constructor as a
    test seam (the stats/events sources are static services, so they're injected as function
    seams); `AnalyticsCubit()` call sites are unchanged.
- Verified: `flutter analyze` clean (4 pre-existing infos, zero new). New tests (all green):
  `test/live_cache_writethrough_test.dart` (worker + officer live-alert write-through via
  fake repo + in-memory SQLite), `test/analytics_cache_test.dart` (toJson round-trip +
  cache-first render + offline resilience + cold-cache Loading→Error),
  `test/key_value_cache_dao_test.dart` (KV get/put/replace/remove). The full cache-suite run
  is 23 tests passing.
- Not unit-tested (documented limitation): the `assignWorker` write-through — it calls the
  real static `AlertsService.assignWorkerToAlert` HTTP method, which throws offline before
  the cache write is reached, so it can't be exercised without an HTTP seam. Verified by
  inspection.
