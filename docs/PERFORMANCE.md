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
