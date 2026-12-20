# Last Boss Simulator

Turn-based tactics on a square grid. The player is the final boss in their lair; hero parties attack one encounter at a time. Rogue-lite upgrades between encounters. Action-point economy (Divinity-style). Target: **mobile browsers** (Web export) first, desktop second.

MVP scope: one boss (ranged wizard) with a few upgrade variants, a static boss room, small hero set (tank, healer, ranged) combined into parties. No minions, no room customization yet. Do not build beyond MVP scope without asking.

## Engine — hard pins

- **Godot 4.7.2-stable**, GDScript only, no C#. Version lives in `.godot-version`. If `godot --version` disagrees, stop and say so.
- Training data mixes Godot 3 and early Godot 4. **If an API looks unfamiliar or you are unsure it exists in 4.7, check the 4.7 class reference before using it.** Godot 3 names that must never appear: `KinematicBody`, `Spatial`, `yield`, `export var`, `onready var`, `connect("sig", self, "method")`, `instance()`, `TileMap` (deprecated in 4.3 — see below).
- Renderer: **Compatibility** (`gl_compatibility`). Required for Web. Don't use Forward+/Mobile-only features (SDFGI, volumetric fog, compute shaders).
- Art: KayKit low-poly 3D packs. The board is 3D: use **`GridMap`** for the room's floor and walls. If any 2D tile layer is ever needed, use **`TileMapLayer`**, never `TileMap`.

## Commands — the whole loop is headless

Run these yourself; never ask the human to press Play to check something you could check here.

| Purpose | Command | When |
|---|---|---|
| First run on a fresh checkout | `godot --headless --import` | Once; `.godot/` is not committed |
| Parse-check all scripts | `tools/check.sh` (`--changed` for git-modified files only) | After any edit to a `.gd` file |
| Unit tests (GUT) | `tools/test.sh` (optionally a dir or file) | After any logic change |
| Smoke: load every scene | `tools/scenario.sh smoke_all_scenes` | After any `.tscn`/`.tres` edit, and before saying "done" |
| Visual scenario with screenshots | `tools/scenario.sh <name>` | For UI, camera, layout or flow changes |
| Web build | `tools/export_web.sh` | Before declaring a milestone done |
| Trimmed web engine | `python tools/build_web_template.py` (one-time setup in its docstring) | After a Godot upgrade, or when the game starts using an engine feature it leaves out |
| itch.io zip / push | `tools/publish_itch.sh` (`--push` uploads with butler; see `docs/itch.md`) | Only when the user asks to publish |
| Balance simulator (AI plays both sides) | `godot --headless -s tools/sim.gd -- --battles 40` or `-- --runs 100` | Comparing a balance change |
| Unit portraits (turn strip) | `godot -s tools/make_portraits.gd` (needs a renderer: no `--headless`) | After changing a unit's look in `figure.gd` |
| Sound check (render + measure) | `python tools/render_sounds.py` (writes `.sound_renders/report.html`) | After editing `data/sounds.tres`: compare loudness, and the "phone" column for small speakers |
| Music check | `python tools/render_sounds.py --music` (writes `.sound_renders/music.html`) | After editing `audio/battle_theme.tres`: each mood's loudness against the sounds |
| Golden replay refresh | `godot --headless -s tools/make_golden.gd` | Only when a rules change moves `test_replay`'s checksum on purpose |
| Drive a running game | `godot --path . -- --dev-bridge` then `python3 tools/bridge.py <op> ...` | Interactive debugging |

`tools/scenario.sh` writes traces to `.test_traces/<scenario>/`. Read `summary.md` first, then open the PNG of any failed step with your image viewer. **Look at the screenshots** for anything visual. A passing scenario with a wrong-looking screenshot is a failure.

Screenshots need a real renderer: `scenario.sh` uses `xvfb-run` automatically when no display exists. In `--headless` mode steps still run, but screenshots are skipped.

## Definition of done

A task is done only when all of these hold. Say which you ran.

1. `tools/check.sh` is clean (no parse errors, no warnings promoted to errors).
2. `tools/test.sh` passes; new logic has new tests.
3. `tools/scenario.sh smoke_all_scenes` passes (it fails on any engine or script error logged while loading a scene).
4. For visual or flow changes: a scenario covers it, and you looked at its screenshots.

Never weaken a check to make it pass: no deleting or skipping tests, no lowering warning levels, no adding scenes to the smoke skip list without asking.

## Architecture

```
scripts/core/      Pure rules: grid, AP, combat resolution, abilities, AI. RefCounted classes, no Nodes.
scripts/data/      Resource definitions (AbilityDef, HeroDef, BossDef, UpgradeDef).
data/              .tres instances of the above. Tuning lives here, not in code.
scenes/            Scenes and their view scripts. Views render core state and forward input.
tools/dev/         Dev-only autoloads (DevBridge, DebugGrid). Disabled in release builds.
tests/unit/        GUT tests, mostly against scripts/core.
tests/scenarios/   Step scenarios (screenshots + traces).
```

- **Core never touches the scene tree.** `scripts/core` must not `extends Node`, call `get_node`, `get_tree`, or reference autoloads. This is what keeps combat headless-testable and lets the AI simulate moves.
- **Determinism:** all randomness goes through a `RandomNumberGenerator` passed into core (seeded per run). Never call global `randi()`/`randf()` in core.
- Core reports what happened by returning results or emitting signals; views animate those. Views never mutate core state directly, they issue commands (move, cast, end turn).
- Grid positions are `Vector2i` everywhere. Conversion to world space happens in one place (the board view).
- Abilities, heroes and upgrades are data (`Resource` subclasses + `.tres`). Upgrades modify ability data; they are not subclasses.
- Every gameplay scene's root script implements `func debug_state() -> Dictionary` (turn, AP, unit positions/HP, selected ability). Scenario traces record it at each step.
- Input goes through InputMap actions and works with touch: no hover-only interactions, tap targets at least 48 px.

## GDScript rules (hard)

- **Static typing everywhere**: every variable, parameter and return type. `:=` is fine when the type is obvious from the right side. `untyped_declaration` is set to *error* in `project.godot`; don't change it.
- **Signals up, calls down.** Never `get_parent()`/`../` to reach siblings or parents. Children emit signals; owners connect them.
- **Connect signals in code, not in the editor** (`button.pressed.connect(_on_pressed)`). Before connecting, check the `.tscn` has no `[connection ...]` for the same signal: wiring both makes handlers fire twice.
- Cache node references: `@onready var _grid: GridMap = %Grid`. Use scene-unique names (`%Name`) over long paths. No `get_node()` inside `_process`.
- **Autoloads only for truly global state** (currently: `DevBridge`, `DebugGrid`, and later a `RunState` for rogue-lite progress). Ask before adding one.
- `class_name` for any script referenced from another script.
- No `await` inside `_process`/`_physics_process`. Prefer signals + tweens for animation sequencing.
- Private members start with `_`. Use `@export` for anything a designer might tune.

## Editing scene and resource files directly

`.tscn`/`.tres` are text and you may edit them, carefully:

- Don't invent `uid="uid://..."` values. Omit `uid` on new `ext_resource` lines; Godot fills them in on the next import.
- `id` values of `ext_resource`/`sub_resource` must be unique within the file.
- Godot 4.4+ writes a `.uid` file next to every script and shader. **Commit them, and move or rename them together with their script.**
- After editing a scene, run the smoke scenario. It's the only check that loads it.

## Authority

**Decide on your own:** implementation inside the architecture above; new tests and scenarios; refactors within one module; scene layout; names; bug fixes with a test that reproduces them.

**Ask first:** new autoloads, addons or external dependencies; `project.godot` or export preset changes; changing a Resource schema that existing `.tres` files use; gameplay or balance decisions (AP costs, damage, turn order rules); deleting files you didn't create; anything outside MVP scope; Godot version changes.

**Never:** `git push`, force-push or rewrite history; edit `addons/` (vendored) or `.godot/`; disable, skip or delete a failing test to get green.
