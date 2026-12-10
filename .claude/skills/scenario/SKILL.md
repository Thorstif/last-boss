---
name: scenario
description: Write, run or debug a step scenario (scripted play-through that saves a screenshot and game state per step) for Last Boss Simulator. Use when a flow, UI or visual change needs checking, or a scenario is failing.
argument-hint: "<scenario_name> [what it should cover]"
---

Scenarios live in `tests/scenarios/<name>.gd`, extend `Scenario`, and run with `tools/scenario.sh <name>`. Traces go to `.test_traces/<name>/`.

## If `tests/scenarios/$0.gd` doesn't exist, write it

Start from `tests/scenarios/boss_turn_example.gd`. Rules:

- Drive the game the way a player does: `ctx.tap()` and `ctx.press_action()`. Get screen positions from a debug helper on the scene root (e.g. `debug_cell_to_screen(x, y)`). Never hard-code pixel positions.
- One `await ctx.step("...")` per moment worth seeing. Name steps after what should now be true ("firebolt hits knight"), not after the action.
- Assert on `ctx.state()` (the scene's `debug_state()`), not on pixels. If the state you need isn't exposed, add it to `debug_state()`.
- Wait with `ctx.wait_until(condition, "what")` instead of fixed sleeps.
- Keep a scenario to one flow, about 3 to 10 steps.

## Run and diagnose

1. `tools/scenario.sh $0` (add `--grid` when discussing positions; `RES=390x844` for phone portrait).
2. Read `.test_traces/$0/summary.md`.
3. For each failed step, open its PNG and read its `log` and `state` in `trace.json`. Decide whether the game or the scenario is wrong. Fix the game unless the scenario's expectation is clearly wrong; if unsure, ask.
4. Re-run until it passes, then open every step's PNG once and confirm it looks right.

## ctx API

| Call | Does |
|---|---|
| `await ctx.load_scene(path)` | Instance a scene as current scene, settle; returns its root or null |
| `ctx.current()` / `ctx.state()` | Scene under test / its `debug_state()` |
| `ctx.call_scene(&"method", [args])` | Call a method on the scene root |
| `await ctx.tap(Vector2)` / `await ctx.press_action(&"name")` | Synthetic input |
| `await ctx.wait_frames(n)` / `wait_seconds(s)` / `wait_until(callable, "what", timeout)` | Waiting |
| `ctx.expect(bool, "what")` / `ctx.expect_eq(actual, expected, "what")` | Checks for the current step |
| `await ctx.step("name")` | Close step: screenshot + state + checks + logged errors |
| `ctx.note(text)` / `ctx.skip(reason)` | Annotate / skip the whole scenario |
