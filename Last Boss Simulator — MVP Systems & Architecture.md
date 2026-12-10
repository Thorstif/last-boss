# Last Boss Simulator — MVP Systems & Architecture

Nov 15, 2026 · @Thor-Stian Follstad

## MVP scope and pillars

The MVP has to prove one thing: playing a lone wizard boss against a coordinated hero party is fun for a 15–20 minute run. Everything else waits.

- **Outnumbered, not outgunned.** One unit against 2–4, with more action points and bigger abilities than any hero.
- **Readable heroes.** Heroes telegraph their strongest moves, so winning is counterplay rather than guesswork.
- **Upgrades change behaviour.** A pick should alter how an ability plays, not only its numbers.
- **Phone first.** Portrait, one thumb, no hover, whole board on screen.

| Area | In the MVP | Later |
| --- | --- | --- |
| Boss | Wizard with 5 abilities | Juggernaut, summoner, trapper |
| Upgrades | About 16 picks: ability modifiers and passives | Lair and hazard upgrades, meta-progression |
| Heroes | Knight (tank), Ranger (ranged), Cleric (healer) | Rogue, mage, hero perk trees |
| Map | One static 9×11 room with pillars | Layout variants, hazards, customisation |
| Run | 6 encounters, pick 1 of 3 upgrades after each | Branching paths, events, unlocks |
| Platform | Mobile browser, portrait | Desktop layout, native builds |

All numbers in this doc are starting values to tune in the grey-box, not balanced figures. Vision, story, art, audio, progression and roadmap live in the [Game Design Document](https://claude.ai/artifact/5snUmoX2UYqecUngDZSRp1).

Milestones, task checklists and the build pipeline live in the [Implementation Plan](https://claude.ai/artifact/7WHjBYwbsdUxnr8vcm1RhB).

## Core loop and run structure

A run is 6 encounters against escalating parties, and the boss's health carries between them. Attrition is the rogue-lite tension: a sloppy win in encounter 2 costs you in encounter 5.

1. A hero party enters through the door at the far end of the room.
2. Combat runs in rounds until the party is dead or the boss is.
3. On a win, pick 1 of 3 upgrades and heal a set percentage of max health (30% to start, then tune).
4. The next party enters. Sizes go 2, 2, 3, 3, 4, 4, and the last party gets one veteran trait per hero.
5. Boss death ends the run with a summary screen. Clearing encounter 6 wins it.

Five upgrade picks per run from a pool of about 16 gives different builds without needing rarity tiers. Meta-progression between runs stays out of the MVP.

## Grid and movement

The board is 9 columns by 11 rows in portrait, with the throne at the top and the hero door at the bottom. At a 390 px wide phone that is about 43 px per column, which is the floor for a comfortable tap target.

- **Adjacency:** 8-way. A diagonal step costs the same as a straight one, so distance is the larger of the column gap and the row gap. Movement, ranges and melee all use that one rule, and every range highlight is a square.
- **Corners:** a diagonal step is blocked if either tile it squeezes between is a wall or pillar. Units do not block diagonals.
- **Tiles:** floor, wall, pillar. Walls and pillars block movement and line of sight. Four to six pillars give the wizard and the healer something to hide behind.
- **Occupancy:** one unit per tile. Heroes can path through allies but not stop on them. Nobody paths through an enemy. With 8-way movement up to 8 heroes can reach the boss, and one body no longer seals a gap.
- **Movement cost:** each unit has a move rate in tiles per AP (wizard 2, Knight 2, Ranger 3, Cleric 2). Spending 1 AP fills a move pool with that many steps. Unused steps last until end of turn, as in Divinity.
- **Line of sight:** a grid line from tile centre to tile centre. It must be symmetric: if A sees B, B sees A. Units do not block sight in the MVP.
- **Footprint:** every unit is 1×1 now, but store footprint as data so a 2×2 juggernaut is possible later.

Left out on purpose: facing, height, cover percentages and attacks of opportunity. The Knight's Taunt does the job that opportunity attacks would.

## Action points and turn structure

Turns are individual: every unit acts once per round in initiative order, as in Divinity. The boss gets 6 AP on its turn against 4 per hero, and that gap is the main balance knob for being outnumbered.

|  | Boss | Each hero |
| --- | --- | --- |
| AP per turn | 6 | 4 |
| Banked AP | Up to 2 unused carry over (8 max) | None |
| Ability cost | 1–3 AP | 2 AP |
| Cooldowns | Counted in own turns | Counted in own turns |

AP and cooldowns are the only resources. No mana in the MVP.

One turn:

1. **Turn start.** The unit gains AP, its cooldowns drop by 1 and its statuses tick. A wind-up it declared last turn resolves now.
2. **Actions.** Move and act in any order until AP runs out or the turn is ended. Declaring a wind-up ends the turn.
3. **Turn end.** The boss banks up to 2 unused AP. The next living unit in the order starts its turn.

**Wind-ups** are the telegraph. A hero ends its turn by declaring a strong ability that targets tiles, and those tiles stay lit until that hero's next turn. The boss always gets exactly one turn in between. The boss can walk out of it, or cancel it by stunning or pushing the hero. Basic hero actions resolve immediately and are not telegraphed.

Initiative is fixed for the encounter and shown as a strip of portraits: Ranger 14, wizard 12, Knight 10, Cleric 8, with ties broken by a seeded roll. Status and cooldown durations count the affected unit's own turns.

Damage is deterministic: no hit rolls, no crits. That keeps previews honest on a small screen and lets the AI simulate outcomes exactly. Variety comes from party composition and upgrades.

## Ability system

An ability is data: a cost, a cooldown, a targeting rule, a list of effects and a set of tags. Boss and hero abilities use the same model, and nothing about a specific ability lives in code.

- **Targeting** answers two questions: which targets are valid from here, and which tiles a chosen target affects. The MVP needs five shapes: self, unit, tile, line, radius.
- **Effects** are small and composable: Damage, Heal, ApplyStatus, Push, Teleport, SpawnGround. Summon joins later for the minion boss.
- **Tags** such as fire, frost, arcane, force, area and movement are what upgrades and statuses hook into.

The wizard has 60 health and five abilities, which fits one row of buttons on a phone.

| Ability | AP | Cooldown | Range | Shape | Effect |
| --- | --- | --- | --- | --- | --- |
| Arcane Bolt | 2 | 0 | 6 | One unit in sight | 6 damage |
| Fireball | 3 | 2 | 5 | Tile, radius 1 | 5 damage and Burning for 2 turns |
| Frost Nova | 2 | 3 | Self | Radius 1 around the boss | 3 damage and Chilled for 1 turn |
| Force Wave | 2 | 2 | 4 | Line | Push 2 tiles, 3 damage if blocked, cancels a wind-up |
| Blink | 1 | 2 | 4 | Empty tile in sight | Teleport |

Areas are squares and lines run in any of the 8 directions. The kit gives one answer to each hero threat: Bolt for focus fire, Fireball to punish clumping, Nova to peel melee, Force Wave to interrupt, Blink to escape.

| Status | Effect |
| --- | --- |
| Burning | 2 damage at the start of the unit's turn |
| Chilled | Move rate drops by 1 tile per AP |
| Rooted | Cannot move or teleport |
| Stunned | Skips its next turn and loses any wind-up |
| Shielded | Absorbs the next few points of damage |
| Taunted | Single-target abilities must target the taunter |

Heroes never stun the boss. Losing a whole turn on a phone game with one unit feels like the game playing itself.

## Upgrades and ability modifiers

Every upgrade is one of three mechanical kinds, and all three are data attached to the boss. No ability code ever asks whether a named upgrade is owned.

| Kind | What it does | Example |
| --- | --- | --- |
| Stat change | Adds to or multiplies a number on an ability or the boss | Wide Blast: Fireball radius +1 |
| Extra effect | Appends or swaps an effect on an ability | Lingering Flames: Fireball leaves burning ground for 2 turns |
| Trigger | Reacts to a combat event with effects of its own | Soul Siphon: a kill refunds 2 AP |

Rules that keep builds interesting:

- Each ability holds at most 2 modifiers. Passives are unlimited. Slots force a choice between going deep on one spell and spreading out.
- Each offer shows 3 options drawn from the pool with a seeded generator, skipping anything owned or blocked by full slots.
- Stat changes apply in a fixed order: add, multiply, clamp. Cost never drops under 1 AP.

A starting pool of 17:

| Attaches to | Upgrades |
| --- | --- |
| Arcane Bolt | Chain Bolt (jumps to a second hero within 2 tiles for half damage), Piercing Bolt (becomes a line), Overcharge (+3 damage, +1 AP) |
| Fireball | Lingering Flames, Wide Blast, Ignite (Burning lasts 2 turns longer) |
| Frost Nova | Glacial (already Chilled targets are Stunned), Permafrost (radius +1, Chilled lasts 1 turn longer) |
| Force Wave | Shockwave (push +1, blocked damage doubled), Gravity Well (pulls instead of pushing) |
| Blink | Afterimage (3 damage in radius 1 at the tile you left), Quick Blink (cooldown −1) |
| Boss passive | Deep Reserves (+1 AP per turn), Arcane Ward (Shielded for 4 each round), Soul Siphon, Pyromaniac (fire abilities deal +2 to Burning targets), Vitality (+15 max health) |

Veteran traits on late-run heroes use the same three kinds, so the system pays for itself twice.

## Heroes and party compositions

Three hero classes are enough for the MVP because each one poses a different question to the boss, and parties of 2–4 with repeats give about ten distinct line-ups.

| Hero | Health | Move per AP | Basic actions (2 AP each) | Wind-up |
| --- | --- | --- | --- | --- |
| Knight (tank) | 30 | 2 | Strike: 3 damage, adjacent. Taunt: range 3, until the Knight's next turn, cooldown 3 | Charge: rushes a lane of up to 5 tiles for 6 damage and Rooted |
| Ranger (ranged) | 16 | 3 | Shot: 3 damage, range 6, needs sight | Aimed Shot: 8 damage along a line |
| Cleric (healer) | 14 | 2 | Mend: heal 6, range 4. Smite: 2 damage, range 4 | Prayer: heals every hero for 5 |

A full trinity deals at most 16 damage a round to a 60-health boss, and less once it has to move. The wizard's 6 AP of Bolts deals 18, enough to kill a Ranger outright if nothing protects it.

Encounters are authored, not generated. Each of the 6 slots lists two or three compositions and the run seed picks one.

| Composition | What it teaches |
| --- | --- |
| Ranger + Ranger | A damage race. Use pillars to break sight. |
| Knight + Cleric | A slow grind. Kill the healer first. |
| Knight + Ranger + Cleric | The standard trinity. Taunt protects the back line. |
| Knight + Knight + Cleric | Lockdown. Nova and Blink get you out. |
| Knight + Ranger + Ranger + Cleric | The finale. Two Aimed Shots to dodge each round. |

Veteran traits for encounter 6, one per hero: Shield Wall (Knight is Shielded for 3 each round), Longbow (Ranger range +1), Cleanse (Mend also removes Burning).

## Hero AI

Heroes use utility scoring: list every action the hero could take right now, score each, do the best one, repeat until AP runs out. With 99 tiles, at most 5 units and deterministic rules, the AI can score an action by applying it to a copy of the battle state and looking at the result.

One decision step:

1. Flood-fill the tiles the hero can reach with its remaining AP.
2. For each reachable tile and each affordable ability, list the valid targets.
3. Score every candidate (move to tile, then use ability on target) and also "move only" and "end turn".
4. Execute the top candidate, or pick among the top three with seeded noise so heroes are not robotic.

The score is a weighted sum of a few considerations. The weights live in a per-role profile, so a Ranger and a Knight run the same code with different numbers.

| Consideration | Rewards | Matters most to |
| --- | --- | --- |
| Damage dealt | Health removed from the boss, bonus for a kill | Ranger |
| Healing done | Missing health restored, bonus for saving a dying ally | Cleric |
| Preferred range | Ending at the role's ideal distance from the boss | All |
| Protection | Standing between the boss and the weakest ally | Knight |
| Exposure | Ending out of the boss's sight or reach | Cleric, Ranger |
| Clumping | Penalty for ending within 1 tile of an ally (Fireball) | All |
| Hazards | Penalty for ending on burning ground | All |

Coordination comes cheap from re-planning. Each hero decides at the start of its own turn with the board as it stands, so the Cleric, last on initiative, heals with full knowledge of the damage taken. No shared plan is needed.

Wind-ups need a rule rather than a score at first: declare one when the hero has 2 AP left, the target tiles contain the boss, and the ability is off cooldown.

Difficulty knobs, all data: noise size, whether the Exposure and Clumping considerations are switched on, and how often wind-ups are chosen. Behaviour trees, planners and tree search are not needed at this scale.

## Controls and actions menu

Every action is tap to preview, tap again to confirm. A phone has no hover, fingers are imprecise, and a mis-tapped Fireball cannot be taken back, so the preview step carries all the information a mouse-over would.

Portrait layout, top to bottom: turn-order strip, the board, AP pips, then an action bar with five ability buttons and End Turn inside thumb reach. In landscape the action bar moves to the right edge, the turn-order strip to the left, and the camera refits the board. Portrait on a phone is the layout to polish.

| Input | Result |
| --- | --- |
| Tap a floor tile (no ability armed) | Path preview with AP cost. Tap the same tile again to move. |
| Tap an ability button | Arms it. Valid targets highlight. Tap the button again to cancel. |
| Tap a valid target | Shows affected tiles and predicted damage over each hero. Tap again to cast. |
| Tap a different target | Moves the preview. Nothing is spent. |
| Tap a hero | Info card: health, statuses, declared wind-up, threat range overlay. |
| Long-press an ability | Tooltip with cost, cooldown and current modifiers. |
| End Turn with AP left | Asks once if more than 2 AP would be wasted. |

Details worth deciding early:

- **Button states:** ready, armed, on cooldown (shows turns left), unaffordable (dimmed with cost in red).
- **Undo:** movement can be undone until an ability is cast. Cheap if battle state can be snapshotted.
- **Camera:** fixed angle, whole board visible, no pan or zoom in the MVP.
- **Pacing:** a fast-forward toggle for hero turns. Hero turns should total under 6 seconds at normal speed.
- **Tap forgiveness:** a tap between tiles snaps to the nearest valid tile for the current mode.
- **Sizes:** buttons at least 48 px with 8 px gaps, and respect the phone's safe-area insets.

## Architecture

Split the game into a rules layer that knows nothing about Godot scenes and a presentation layer that knows nothing about rules. Commands go in, events come out.

&#91;embedded content: battle loop · commands in, events out\]

The player and the hero AI issue the same commands, and the rules layer has finished before any animation plays.

- **Rules layer.** Plain GDScript classes with no nodes and no waiting. It owns the battle state and is deterministic for a given seed.
- **Commands.** The only way state changes: Move, Cast, DeclareWindup, EndTurn. The player's taps and the hero AI produce the same commands.
- **Events.** Each command returns an ordered list of what happened: UnitMoved, DamageDealt, StatusApplied, UnitDied. The rules have finished before the first animation starts.
- **Presentation.** Plays the event list back as movement, animation, effects and floating numbers, and locks input until the queue drains.

| Need | How the split delivers it |
| --- | --- |
| AI that simulates | Apply a command to a copy of the state. No scene involved. |
| Damage previews | Dry-run the Cast on a copy and read its events. |
| Undo | Keep a snapshot from before the move. |
| Tests | Run rules headless, without rendering. |
| Balance runs | Scripted boss against AI parties in a headless batch. |
| Fast-forward | Presentation speeds up or skips. Rules are untouched. |
| Save and resume | Serialise run state plus the seed. |

**Language:** GDScript. Godot 4 projects written in C# cannot be exported to the web ([Godot 4.7 docs](https://docs.godotengine.org/en/stable//tutorials/export/exporting_for_web.html)).

**Definitions and state are separate things.** Definitions are custom Resources saved as `.tres` and edited in the inspector: AbilityDef, EffectDef, TargetingDef, StatusDef, UpgradeDef, UnitDef, AIProfile, EncounterDef, BoardDef. They are never changed at runtime. State is plain objects that can be copied cheaply: RunState, BattleState, UnitState.

```
Main
├─ RunController        run state, encounter order, upgrade offers
├─ Battle
│  ├─ BattleController  owns BattleState, runs the turn loop
│  ├─ BoardView         room meshes, tile highlights, tap-to-tile
│  ├─ Units             one UnitView per unit (model + animations)
│  ├─ EventPresenter    plays event lists as animations
│  └─ Camera3D
└─ UI (CanvasLayer)
   ├─ ActionBar, ApPips, TurnBanner
   ├─ UnitCard, WindupMarkers
   └─ UpgradePicker, RunSummary
```

```
rules/   battle_state, commands, events, effects, targeting, ai
data/    abilities, statuses, upgrades, units, encounters, board (.tres)
view/    battle scene, unit views, effects, presenter
ui/      HUD scenes
tests/   headless rules tests
```

One rule keeps the split honest: nothing under `rules/` extends Node or refers to anything under `view/` or `ui/`.

## Technical solutions per system

Each system below is a small interface in the rules layer plus a thin view. The sketches show shapes and signatures, not finished code.

Class skeletons and step-by-step function outlines for every system: Implementation

### Grid and board

- Coordinates are `Vector2i` everywhere. One pair of functions converts grid to world and back, and nothing else does that maths.
- `BoardDef` holds width, height and a flat array of tile types. It is the only source of truth for the rules. Dress the 3D room by hand over it, and add a debug overlay that draws the logical grid to catch mismatches.
- Tap to tile needs no physics. Intersect the camera ray with the floor plane, then divide by tile size:

```gdscript
var hit = Plane(Vector3.UP, 0.0).intersects_ray(
    camera.project_ray_origin(tap_pos),
    camera.project_ray_normal(tap_pos))
```

- Draw highlights with one `MultiMeshInstance3D` of flat quads using per-instance colour. Avoid 99 nodes with their own materials.

### Movement, paths and line of sight

- Write one breadth-first flood in the rules layer. Given a start tile and a step budget it returns every reachable tile with its cost and parent. That one function feeds the move highlights, the path preview and the AI.
- Godot's `AStarGrid2D` finds single paths well, but it does not return "all tiles within N steps" and it sits outside your copied states. On 99 tiles the hand-written flood is enough.
- Move cost: steps come out of the move pool first, then `ceil(remaining_steps / move_rate)` AP refills it.
- Line of sight: walk a grid line between the two tile centres. Always trace from the lower-ordered endpoint so the result is the same in both directions.

### Abilities, targeting and effects

```gdscript
class_name AbilityDef extends Resource
@export var id: StringName
@export var ap_cost: int
@export var cooldown: int
@export var is_windup: bool
@export var targeting: TargetingDef
@export var effects: Array[EffectDef]
@export var tags: Array[StringName]
```

- `TargetingDef` subclasses (self, unit, tile, line) implement `valid_targets(state, caster)` and `affected_tiles(state, caster, target)`. The UI preview and the AI call the same two functions.
- `EffectDef` subclasses implement `apply(ctx)`. The context carries the state, caster, target, affected units and the event list to append to.
- A Cast resolves in fixed steps: validate, pay AP and start cooldown, compute affected tiles, apply effects in order, run triggers, return events.

### Upgrades and modifiers

- `UpgradeDef` holds a target (ability id, tag or the boss), a list of stat operations, a list of extra effects and a list of triggers.
- Definitions are never copied or edited. `Abilities.resolve(unit, def)` builds a small `ResolvedAbility` with the final cost, cooldown, range, radius and effect list. Tooltips, previews, the AI and resolution all read that, never the base definition.
- Triggers and statuses share one hook: `on_event(event, ctx)`. After an event is appended, the resolver offers it to hooks on the units involved, and a hook may add effects. Cap the chain depth at 8 to stop loops.

### Turn order and the battle loop

- Turn order is an array of unit ids sorted by initiative at encounter start. `state.active()` is the unit whose turn it is.
- The loop needs no phase enum: ask the active unit's owner for a command (the UI for the boss, the AI for a hero), call `Rules.apply(state, command)`, then `await presenter.play(events)`.
- Only the controller awaits. The rules never do.

### Hero AI

- `HeroBrain.choose(state, unit_id, rng) -> Command` is a pure function of the state.
- Each consideration is a small Resource with `score(before, after, unit_id)`. An `AIProfile` lists considerations with weights.
- Budget: about 40 reachable tiles times 3 abilities times a few targets is a few hundred candidates. Rank them with cheap considerations first and simulate only the top 20.
- Write `clone()` by hand on BattleState and UnitState and keep both flat: integers, `Vector2i`, small arrays.
- If a hero turn stutters on a phone, spread scoring across frames with `await get_tree().process_frame`. The default web export is single-threaded, so do not plan on worker threads.

### Randomness and saving

- Derive separate seeded generators from the run seed for encounter picks, upgrade offers and AI noise. Changing one system then does not reshuffle the others.
- Autosave RunState as JSON to `user://` after each encounter. On the web that is browser storage, and private browsing blocks it, so treat a missing save as normal.

### UI

- Control nodes under a CanvasLayer. Base size 720×1280, stretch mode `canvas_items`, aspect `expand`.
- Write input against mouse events and leave touch-to-mouse emulation on. Handle board taps in `_unhandled_input` so buttons consume theirs first.
- The UI never reads rules internals. After each event batch it asks the controller for a view model: AP, button states, valid targets.

### Testing

- GUT or GdUnit4 can run the rules tests headless. Start with move cost, line-of-sight symmetry, one test per effect and one per upgrade.

## Mobile browser constraints

Godot can ship this to phone browsers, but the web build is the project's biggest technical risk, so test on real phones from the first week. The current stable is Godot 4.7.2, released 18 August 2026 ([release posts](https://godotengine.org/blog/release)).

| What the [Godot 4.7 web export docs](https://docs.godotengine.org/en/stable//tutorials/export/exporting_for_web.html) say | What it means here |
| --- | --- |
| Web supports only the Compatibility renderer (WebGL 2). No Forward+, Mobile or WebGPU. | Create the project on Compatibility from day one and judge all visuals there. |
| Single-threaded export is the default and works well on iOS and macOS. | Keep the default. No threads for AI. |
| Safari has WebGL 2 issues other browsers do not. | iPhone Safari is the primary test target. Check every build there first. |
| WebAssembly is slower than native, and phones are limited. | Keep draw calls and animated meshes low. Use feature tags for low-end settings. |
| Audio defaults to Sample playback: low latency, no effects or reverb. | Fine for spell sounds and music. Do not design around audio effects. |
| Browsers block audio until the player interacts. | A "Tap to start" title screen solves it. |
| `user://` depends on browser storage, and private browsing blocks it. | Autosave, and tolerate a missing save. |
| Fullscreen must be triggered from an input event. | Not available on iPhone Safari. Lay out for visible browser bars. |
| The `.wasm` file compresses to about a quarter with gzip. GitHub Pages compresses on the fly, itch.io does not. | Pick a host that compresses. Consider an optimised export template once the game works. |
| The PWA option adds a home-screen icon and offline loading. | Turn it on. It makes the game feel like an app. |

A phone browser cannot be reliably locked to portrait, so the layout should stay usable if the phone is turned.

Two Safari facts shape the design. iPhone Safari offers fullscreen only for video elements, so a game canvas cannot hide the browser bars ([WebKit bug 310661](https://bugs.webkit.org/show_bug.cgi?id=310661)). Safari may also delete a site's stored data after seven days without a visit, while a home-screen install is exempt and runs without browser bars ([iOS Safari gotchas](https://abratabia.com/mobile-web-games/ios-safari-gotchas.php)). So keep controls clear of the screen edges, offer home-screen install, and treat a saved run as a convenience.

Rendering budget:

- At most 5 animated characters on screen, which the MVP never exceeds.
- One directional light. Try real-time shadows on a mid-range Android phone before committing. Blob shadows are the fallback.
- No post-processing.
- Import only the animations you use: idle, walk, attack, cast, hit, death.

KayKit assets, all CC0 and shipped as glTF:

| Pack | Use | Notes |
| --- | --- | --- |
| [Adventurers](https://kaylousberg.itch.io/kaykit-adventurers) | Knight, Ranger, Cleric | 5 characters in the free tier, with weapons and shields |
| [Skeletons](https://kaylousberg.itch.io/kaykit-skeletons) | The wizard boss | The free tier includes a skeleton mage with hat and staff. The paid tier adds a Necromancer. |
| Dungeon Remastered | The boss room | Modular floors, walls, pillars and props |

Both character packs include only basic movement animations and point to the separate KayKit Character Animations pack for more. Check early that it has the cast and attack clips the kit needs.

## Build order

Build the risky thing first and the pretty thing last. Each step ends in something you can play or run.

1. **Web smoke test.** An empty room and one KayKit character, exported and running in Safari on an iPhone. Nothing else matters if this fails.
2. **Rules core, headless.** Battle state, board, flood-fill movement, AP and move pool, Move and EndTurn commands, events. Covered by tests, no visuals.
3. **Grey-box board.** Board view, tap-to-move with path preview, AP pips, End Turn. Cubes for units.
4. **First abilities.** Arcane Bolt and Fireball with targeting preview against a hero that stands still. Damage, death, win and loss.
5. **Hero AI.** One Ranger with utility scoring, then the Knight and Cleric, then initiative order and the turn loop.
6. **Full kit.** Statuses, the remaining three wizard abilities, hero wind-ups and their board markers.
7. **Run loop.** Encounter sequence, upgrade picker, upgrades in order of difficulty: stat changes, then extra effects, then triggers.
8. **Art and feel.** KayKit models and animations, effects, sound, UI polish, then a performance pass on the phone.
9. **Balance.** Headless batch runs plus real playtests to tune the starting numbers.

## Ways the ruleset can break

Six failure modes follow from the rules as written. Each has a cheap fix, and each is something to look for in the simulator and the first playtests. These are proposals, not decisions.

| Failure | Why it happens | Cheapest fix |
| --- | --- | --- |
| Stalemate | Blink and pillars let the wizard avoid a melee party forever, and a hidden Cleric can out-heal a cautious boss (Mend restores 12 a turn). | **Resolve:** from round 7, every hero deals +1 damage for each round past 6. Stalling always loses, so the boss has to commit. |
| Focus fire deletes a hero each turn | Three Bolts deal 18. The Ranger has 16 health and the Cleric 14. | Tune so the first hero death lands on boss turn 2 or later: raise hero health before lowering Bolt, since weak Bolts feel bad. |
| Dodging is free | Stepping off marked tiles costs 1 AP, so wind-ups rarely land and heroes waste turns on them. | Measure the landing rate. Under 1 in 3, widen the areas first. Also let the AI value a wind-up higher when the boss is Rooted, which makes Charge into Aimed Shot a real combo. |
| Lock chains | Two Knights can alternate Taunt. A bigger upgrade pool will eventually allow repeat stuns on heroes. | A unit cannot receive the same control status on the turn after it ends. One rule covers Stun, Root and Taunt. |
| Cornered and Rooted | With 8-way adjacency a Rooted boss in a corner cannot Blink or walk. | Keep the throne off the walls, keep Root to one boss turn, and make sure Nova and Force Wave never need movement. |
| One upgrade always wins | Deep Reserves is +1 AP every turn for the rest of the run. | Give it a cost such as −10 max health, and watch pick rates. |

The Resolve rule is the only one that changes how the game reads to a player, so it needs a visible counter on the turn-order strip from round 5.

## Balance targets

Tune towards a par run that ends the last fight nearly dead. With 60 health and a 30% heal (18) after each win, these losses leave the boss on 5 health at the end of encounter 6.

| Encounters | Par health lost in each | Health entering the next fight |
| --- | --- | --- |
| 1 and 2 | 12, then 15 | 60 (the heal overflows) |
| 3 and 4 | 22, then 25 | 56, then 49 |
| 5 and 6 | 30, then 32 | 37, then the run ends on 5 |

The early heals overflow at par. That is deliberate: a clean early game banks nothing, so the first two fights are safe places to learn.

Other targets to hold the numbers against:

- **Fight length:** 4 to 6 rounds. Under 3 means the boss is too strong. Over 8 is a slog on a phone.
- **First hero death:** boss turn 2 or later.
- **Wind-ups:** about 1 in 3 lands.
- **Upgrades:** nothing picked more than 60% of the times it is offered, nothing under 10%.
- **Clear rate:** an experienced player wins about half of runs.

Change one knob at a time, in this order: boss AP, hero health, hero damage, heal percentage. Boss AP moves everything at once, so settle it first.

## Teaching the game

Skip a tutorial and teach through the first two encounters plus one-line hints that each fire once. A browser game loses people on any screen that is not the game.

- **Fixed opener:** on a first run, encounter 1 is always Knight + Ranger. It shows melee pressure, a ranged threat and Taunt with nothing else going on.
- **Hints on first occurrence**, shown above the action bar:

| When it first happens | Hint |
| --- | --- |
| A hero declares a wind-up | "Marked tiles are hit on that hero's next turn. Step off, or push the hero to cancel it." |
| The boss is Taunted | "Taunted: Bolt must target the Knight. Area spells still hit anyone." |
| End Turn with AP left | "Up to 2 unused AP carry into your next turn." |
| A hero stands next to another | "Heroes standing together are a Fireball target." |
| First upgrade offer | "Each spell holds 2 upgrades. Passives are unlimited." |

- **Threat on demand:** tapping a hero already shows its reach. That teaches ranges better than text.
- **Run summary teaches too:** show which hero class dealt the most damage to the boss. It comes straight from the event log and tells the player what to kill first next time.
- **Hint state lives in the save.** If Safari clears it, the hints show again, which is harmless.

## Later archetypes: what the MVP must not bake in

Build none of the later bosses now, but avoid five assumptions that would force a rewrite when they arrive. Each costs minutes today.

| Later feature | Assumption to avoid | Do this instead |
| --- | --- | --- |
| Summoner boss | The boss team is one unit, and "the boss" is the only enemy heroes consider | Flag one unit `is_boss` and lose when it dies. Have AI considerations look at "enemies of my team". Name the brain `UnitBrain` so minions can use it. |
| Juggernaut (2×2) | A unit occupies exactly `pos` | Ask `unit.tiles()` for occupancy, targeting and area checks, even while it returns one tile. |
| Hazard and trap boss | The board never changes during a battle | Keep the tile array in BattleState rather than reading BoardDef directly, so a tile can change. Ground effects already cover fire and ice. |
| Ability loadouts | The action bar has five fixed buttons | Build the bar from the unit's ability list. |
| More rooms | One global board | Pass the board into battle setup from the encounter definition. |

The upgrade system already works on any unit, so hero perks and minion upgrades need nothing new.

## Playtest plan and what to log

Put the game in someone else's hands at build step 5, when it is cubes on a grid with working hero AI. If one encounter is not fun as cubes, art will not fix it, and that is the cheapest moment to find out.

What to watch for, in order of how early it shows:

1. Do they understand a wind-up without being told?
2. Where do thumbs mis-tap, and does preview-then-confirm catch it?
3. Do they watch hero turns or look away? Looking away means the turns are too slow or carry no information.
4. Do they use all five abilities? An unused ability needs a buff or a replacement.
5. Do they read upgrade text, and do any two upgrades feel like the same pick?

Log one JSON record per run and add a "copy run log" button to the summary screen, so a tester can paste it into a message. No server is needed.

| Field | Answers |
| --- | --- |
| Build version and run seed | Which build, and how to reproduce the run |
| Per encounter: party, rounds, health lost | Whether the balance targets hold |
| Per encounter: casts per ability, AP left unspent | Which abilities are ignored, whether 6 AP is too much or too little |
| Wind-ups declared, landed, cancelled | Whether telegraphing works |
| Upgrades offered and picked | Pick rates |
| Where and how the run ended | The difficulty curve |

Because the rules are deterministic, the seed plus the command list replays a tester's whole run on your machine. The Implementation tab covers how.

## What to cut if it drags

If the MVP runs long, cut in this order. Each item removes real work and leaves the core question answerable.

1. **Landscape layout.** Ship portrait only and show a "rotate your phone" card in landscape.
2. **Triggers.** Ship stat changes and extra effects only. That drops Soul Siphon and Arcane Ward and nothing else.
3. **Ground effects.** Drop Lingering Flames and the Hazard consideration.
4. **Veteran traits.** Make encounter 6 harder with a fourth hero alone.
5. **Undo.** Preview-then-confirm already prevents most mistakes.
6. **Animation variety.** Idle, walk, one attack and death are enough.

Never cut these four, because the design rests on them: the iPhone smoke test, the rules and view split, wind-up telegraphs, and preview-then-confirm.

## Decisions and open questions

The nine design calls were settled on 15 November 2026. Six questions remain, three on tuning and three on proposed rules, and none blocks the rules core.

| Question | Decision |
| --- | --- |
| Turn order | Individual turns in initiative order |
| Adjacency | 8-way, diagonals cost 1 |
| Telegraphing | Wind-ups only |
| Damage | Deterministic |
| Health between encounters | Carries over, heal a tunable percentage |
| Orientation | Adaptive, with portrait on a phone as the focus |
| First browser | iPhone Safari |
| Hero classes | Three: Knight, Ranger, Cleric |
| Run length | 6 encounters |

- [ ] Is 6 AP enough for the boss when four heroes each take a turn? Tune boss AP first, hero damage second.
- [ ] Should the wizard act before the Ranger on initiative?
- [ ] What heal percentage between encounters makes attrition bite without ending runs early?

* [ ] Adopt the Resolve anti-stall rule, or solve stalemates another way?
* [ ] Adopt the one-turn immunity rule for Stun, Root and Taunt?
* [ ] Should Deep Reserves carry a cost?

## Sources

- [Exporting for the Web, Godot 4.7 docs](https://docs.godotengine.org/en/stable//tutorials/export/exporting_for_web.html)
- [Godot release posts](https://godotengine.org/blog/release)
- [KayKit Adventurers](https://kaylousberg.itch.io/kaykit-adventurers)
- [KayKit Skeletons](https://kaylousberg.itch.io/kaykit-skeletons)
