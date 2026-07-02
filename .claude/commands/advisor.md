---
description: Spawn an advisor subagent that reviews the codebase and returns recommendations. Optional arg picks the model.
argument-hint: "[opus|sonnet|haiku|fable]"
---

# /advisor

Spawn a background **advisor** subagent to analyze this repository and return high-signal advice — architecture observations, risks, and concrete next steps. The advisor is **read-only**: it must NOT edit files, run builds, or make changes. It investigates and reports.

## Model selection

The argument selects which model the advisor runs on:

`$ARGUMENTS`

- If the argument is one of `opus`, `sonnet`, `haiku`, or `fable`, pass it as the `model` for the spawned agent.
- If empty or unrecognized, default to `opus` and note that you did so.

## What to do

Launch **one** agent with the `Agent` tool using:

- `subagent_type`: `Explore` (read-only; it cannot edit or write)
- `model`: the model resolved above
- `description`: `"Codebase advisor review"`
- `run_in_background`: `true`
- `prompt`: instruct the advisor to:
  1. Read `CLAUDE.md` and skim the `lib/` feature layering to understand the Salamtak Flutter app.
  2. Assess architecture, state-management consistency, real-time channel handling, auth token-threading, and test coverage.
  3. Return a prioritized list of recommendations (highest-impact first), each with: the concern, where it lives (`file:line`), and a concrete suggested action. Do **not** change any code.

When the advisor finishes, relay its recommendations to me — surface the top findings, don't just say it completed.
