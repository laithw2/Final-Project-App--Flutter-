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
