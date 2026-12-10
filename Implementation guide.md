# Implementation guide

Skeletons for each system in the order to build them: signatures, the steps inside each function, and the traps. Bodies are left for you to write. Everything targets Godot 4.7 and statically typed GDScript.

## Project setup and conventions

Set these before writing game code. The renderer and the typing rule are painful to change later.

| Setting | Value | Why |
| --- | --- | --- |
| Renderer | Compatibility | The only one the web export supports |
| Viewport size | 720 × 1280 | Portrait base for UI layout |
| Stretch mode and aspect | `canvas_items`, `expand` | UI scales with the screen and gains room in landscape |
| Emulate Mouse From Touch | On (the default) | Write input once, against mouse events |
| GDScript warning "Untyped Declaration" | Error | Forces static types, which run faster and fail at parse time instead of mid-battle |
| Web export, Thread Support | Off (the default) | The single-threaded build is the one that runs well on iOS |

Conventions that the rest of this guide assumes:

- One `class_name` per file. The code blocks below show several classes together for reading, but each is its own file.
- State, commands and events extend `RefCounted`. Helpers such as `Grid`, `Rules` and `Combat` hold only static functions. Definitions extend `Resource`.
- Outside the state, a unit is always an integer id. A `UnitState` reference is valid only for the state it came from. An id is valid in every copy.
- Do not name a variable `range`, `round` or `seed`. All three shadow built-in functions. Use `max_range`, `round_number`, `run_seed`.
- No autoloads in the rules layer.

## State classes

Two classes hold everything a command can change, and both must copy cleanly. The AI, previews and undo all depend on `clone()` being correct.

```gdscript
class_name UnitState extends RefCounted

var id: int
var def: UnitDef                       # shared, never modified
var team: int                          # Team.BOSS or Team.HERO
var pos: Vector2i
var hp: int
var ap: int
var banked_ap: int
var move_pool: int
var moved_without_acting: bool         # AI guard, reset at turn start
var cooldowns: Dictionary[StringName, int] = {}
var statuses: Array[StatusInstance] = []
var upgrades: Array[UpgradeDef] = []   # shared, never modified
var windup: Windup = null              # ability id and target tiles

func clone() -> UnitState:
    # copy every field; duplicate() the dictionary;
    # clone each StatusInstance and the Windup; share def and upgrades
```

```gdscript
class_name BattleState extends RefCounted

var board: BoardDef                    # shared; copy its tiles into the state once tiles can change
var units: Array[UnitState] = []
var ground: Dictionary[Vector2i, GroundEffect] = {}
var turn_order: Array[int] = []        # unit ids, fixed at setup
var turn_index: int = 0
var round_number: int = 1

func unit(id: int) -> UnitState
func unit_at(tile: Vector2i) -> UnitState   # null when empty
func active() -> UnitState
func living(team: int) -> Array[UnitState]
func winner() -> int                        # Team.NONE while undecided
func clone() -> BattleState
```

- **Share or copy:** definitions and the board are shared. Everything else is copied. A clone that shares one mutable array is the classic bug here, so the first test should clone, change the clone and assert the original is untouched.
- **No random generator in the state.** Damage is deterministic, so the rules never roll. Randomness lives in setup and in the AI, which receives its generator as an argument.
- **Lookups:** `unit_at` can scan the array. Five units do not need a spatial index.
- **BoardDef** needs `width`, `height`, a `PackedByteArray` of tile types, and `in_bounds`, `blocks_move`, `blocks_sight`. Treat out of bounds as blocking so callers need no separate check.

## Grid maths

All spatial rules live in one static class so that 8-way movement is defined in exactly one place.

```gdscript
class_name Grid

const DIRS: Array[Vector2i] = [
    Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
    Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

static func distance(a: Vector2i, b: Vector2i) -> int:
    var d := (a - b).abs()
    return maxi(d.x, d.y)

static func can_step(state: BattleState, from: Vector2i, dir: Vector2i, mover: UnitState) -> bool:
    # 1. the target tile must not block movement
    # 2. the target tile must not hold an enemy of mover
    # 3. if dir is diagonal, neither (from.x + dir.x, from.y) nor
    #    (from.x, from.y + dir.y) may block movement

static func flood(state: BattleState, mover: UnitState, budget: int) -> FloodResult:
    # breadth-first from mover.pos, every step costs 1
    # FloodResult.cost:      Dictionary[Vector2i, int]
    # FloodResult.came_from: Dictionary[Vector2i, Vector2i]

static func path_to(result: FloodResult, tile: Vector2i) -> Array[Vector2i]:
    # walk came_from back to the start, reverse, drop the start tile

static func square(board: BoardDef, centre: Vector2i, radius: int) -> Array[Vector2i]:
    # the (2r + 1) by (2r + 1) block, clipped to the board

static func line(a: Vector2i, b: Vector2i) -> Array[Vector2i]:
    # Bresenham; if b sorts before a, swap them and reverse the result

static func has_sight(state: BattleState, a: Vector2i, b: Vector2i) -> bool:
    # every tile strictly between a and b must not block sight
```

- **Flood budget** is `move_pool + ap * move_rate`. Read `move_rate` through the stat query so Chilled applies.
- **Queue:** keep a read index into the frontier array. `pop_front()` shifts the whole array on every call.
- **Why breadth-first is enough:** every step costs 1. If difficult terrain arrives, switch to Dijkstra then.
- **Allies:** their tiles stay in the flood so paths can pass through, but drop them when listing where the unit may stop.
- **Move cost:** `needed = max(0, steps - move_pool)`, then `ap_cost = (needed + move_rate - 1) / move_rate`. Plain `needed / move_rate` is integer division and rounds the wrong way.
- **Line direction:** `(target - from).sign()` gives one of the 8 directions. A line target is valid only when the column gap is 0, the row gap is 0, or the two gaps are equal.
- **Swap trick in `line`:** Bresenham can pick different tiles depending on which end it starts from. Sorting the endpoints first makes sight symmetric for free.

## Commands, events and the Rules entry point

Three commands go in, one flat event type comes out, and `Rules.apply` is the only function allowed to change a battle.

```gdscript
class_name Command extends RefCounted
var unit_id: int

class_name MoveCommand extends Command
var path: Array[Vector2i]              # excludes the start tile

class_name CastCommand extends Command
var ability_id: StringName
var target: Vector2i

class_name EndTurnCommand extends Command
```

```gdscript
class_name BattleEvent extends RefCounted

enum Kind {
    TURN_STARTED, TURN_ENDED, UNIT_MOVED, ABILITY_CAST,
    DAMAGE, HEAL, STATUS_APPLIED, STATUS_REMOVED,
    UNIT_PUSHED, UNIT_TELEPORTED, UNIT_DIED,
    WINDUP_DECLARED, WINDUP_CANCELLED,
    GROUND_ADDED, GROUND_REMOVED, AP_CHANGED, BATTLE_ENDED,
}

var kind: Kind
var unit_id: int = -1                  # who it happened to
var source_id: int = -1                # who caused it
var tiles: Array[Vector2i] = []
var amount: int = 0
var result: int = 0                    # health or AP after the change
var ref: StringName = &""              # ability or status id
var group: int = 0                     # events sharing a group play together
```

```gdscript
class_name Rules

static func begin(state: BattleState) -> Array[BattleEvent]    # starts the first turn
static func legal(state: BattleState, cmd: Command) -> bool
static func apply(state: BattleState, cmd: Command) -> Array[BattleEvent]

static func preview(state: BattleState, cmd: Command) -> Array[BattleEvent]:
    return apply(state.clone(), cmd)
```

Inside `apply`:

1. Assert `legal`. The UI and AI should never send an illegal command, so a failure is a bug to surface loudly.
2. Dispatch on type with `if cmd is MoveCommand`, and so on.
3. Sweep: check for a winner and append BATTLE\_ENDED.
4. Return the events.

- **One event class, not seventeen.** A kind enum plus a few general fields keeps the presenter to a single `match`.
- **Events carry results.** By the time an event plays, the state has moved on, so a DAMAGE event must say how much and what health is left.
- **Purity:** `apply` changes the state it was given and nothing else. No signals, no nodes, no awaiting, no global random calls.
- **Legal move:** unit is active, path is not empty, every step passes `can_step`, the last tile is empty, the unit is not Rooted, AP covers the cost.
- **Legal cast:** unit is active, ability is off cooldown, AP covers the cost, target is in `valid_targets`.

## Turn order and the battle loop

With individual turns the whole flow is two rules functions and one loop in the controller. There is no phase state machine to maintain.

At setup, give every unit a seeded tiebreak number, sort unit ids by initiative then tiebreak, and store the result in `turn_order`. It never changes during the encounter. Dead units are skipped, not removed.

```gdscript
class_name Turns

static func start_turn(state: BattleState, events: Array[BattleEvent]) -> void:
    # 1. unit = state.active(); append TURN_STARTED
    # 2. ap = min(ap_per_turn + banked_ap, ap_cap); banked_ap = 0; move_pool = 0
    # 3. lower every cooldown by 1 and erase the ones that reach 0
    # 4. remove statuses other units placed with ends_on_source_turn (Taunt)
    # 5. fire turn-start triggers: Burning, ground under the unit
    # 6. if the unit died in step 5 or is Stunned: end_turn() and return
    # 7. if unit.windup: resolve it against whoever stands on its tiles now, then clear it

static func end_turn(state: BattleState, events: Array[BattleEvent]) -> void:
    # 1. lower the unit's status durations by 1, remove expired, append STATUS_REMOVED
    # 2. banked_ap = min(ap, ap_bank_max); append TURN_ENDED
    # 3. stop here if the battle has a winner
    # 4. advance turn_index to the next living unit; on wrap, round_number += 1
    # 5. start_turn() for that unit
```

- **Durations drop at turn end, not turn start.** Otherwise "Chilled for 1 turn" expires before the hero moves and does nothing.
- **Recursion:** `end_turn` calls `start_turn`, which calls `end_turn` again for a stunned or dead unit. Step 3 is what stops that loop when everyone on one side is gone.
- **Wind-ups:** a Cast of a wind-up ability pays AP, stores the `Windup` on the unit, appends WINDUP\_DECLARED and calls `end_turn`. Cancel in one function, `Combat.cancel_windup`, called from push, stun and death.
- **Resolution uses current occupants.** If the boss walked off the marked tiles, the wind-up resolves and hits nothing. That is the dodge.

The controller loop is short enough to show whole:

```gdscript
# view/battle_controller.gd
func run_battle() -> void:
    await presenter.play(Rules.begin(state))
    while state.winner() == Team.NONE:
        var unit := state.active()
        var cmd: Command
        if unit.team == Team.BOSS:
            hud.unlock(BattleViewModel.build(state))
            cmd = await hud.command_chosen
            hud.lock()
        else:
            cmd = HeroBrain.choose(state, unit.id, ai_rng)
        await presenter.play(Rules.apply(state, cmd))
    battle_finished.emit(state.winner())
```

`hud.command_chosen` is a signal that carries a `Command`, and awaiting it returns that command. The loop asks for one command at a time, so a hero re-plans after every step it takes.

## Abilities: targeting, effects and the cast pipeline

An ability is a Resource that points at one targeting Resource and a list of effect Resources. Adding an ability should mean creating a `.tres` in the inspector, not writing code.

```gdscript
class_name TargetingDef extends Resource

@export var max_range: int = 1
@export var needs_sight: bool = true

# `from` is an argument so the AI can ask "what could I hit from that tile?"
func valid_targets(state: BattleState, caster: UnitState, from: Vector2i,
        ability: ResolvedAbility) -> Array[Vector2i]:
    return []

func affected_tiles(state: BattleState, caster: UnitState, from: Vector2i,
        target: Vector2i, ability: ResolvedAbility) -> Array[Vector2i]:
    return []
```

| Subclass | Valid targets | Affected tiles |
| --- | --- | --- |
| `SelfTargeting` | The caster's tile | Square of the ability's radius around the caster |
| `UnitTargeting` | Tiles holding a unit of the wanted team, in range and sight | The target tile |
| `TileTargeting` | Any tile in range and sight, with `must_be_empty` for Blink | Square of the radius around the target |
| `LineTargeting` | Tiles in range on a straight or diagonal line | Tiles from the caster towards the target, stopping at a wall |

```gdscript
class_name EffectDef extends Resource

enum Affects { ENEMIES, ALLIES, EVERYONE, CASTER }
@export var affects: Affects = Affects.ENEMIES

func apply(ctx: EffectContext) -> void:
    pass


class_name DamageEffect extends EffectDef

@export var amount: int

func apply(ctx: EffectContext) -> void:
    for unit in ctx.units(affects):
        Combat.damage(ctx, unit, ctx.stat(&"damage", amount))
```

`EffectContext` is a small RefCounted that carries the state, caster, resolved ability, origin tile, target tile, affected tiles, the event list and a chain depth. It offers `units(affects)` and `stat(name, base)`. The other effects follow the DamageEffect pattern: Heal, AddStatus, Push, Teleport, SpawnGround, GainAp.

Every change to a unit goes through `Combat`, so shields, deaths and triggers are handled once:

```gdscript
class_name Combat

static func damage(ctx: EffectContext, unit: UnitState, amount: int) -> void
    # shield absorbs first -> lower hp -> emit DAMAGE -> at 0: emit UNIT_DIED, cancel wind-up
static func heal(ctx: EffectContext, unit: UnitState, amount: int) -> void
    # clamp to max health; the event carries the amount actually healed
static func add_status(ctx: EffectContext, unit: UnitState, def: StatusDef, turns: int) -> void
static func push(ctx: EffectContext, unit: UnitState, dir: Vector2i, steps: int) -> void
    # one tile at a time; stop at a wall or unit and deal the blocked damage; cancel wind-up
static func emit(ctx: EffectContext, event: BattleEvent) -> void
    # append the event, then offer it to triggers
```

The cast pipeline inside `Rules.apply`:

1. `ability = Abilities.resolve(caster, def)` to fold in upgrades.
2. Pay `ability.ap_cost`, set the cooldown, emit ABILITY\_CAST with the affected tiles.
3. If the ability is a wind-up: store it, emit WINDUP\_DECLARED, end the turn, stop.
4. Build the EffectContext.
5. Call `apply(ctx)` on each effect in `ability.effects`, in order.

- **Effect order is gameplay.** Damage then push differs from push then damage once burning ground exists. The array order in the inspector is the resolution order.
- **Previews are free.** Call `Rules.preview(state, cast)` and read the DAMAGE, HEAL and STATUS\_APPLIED events to draw numbers over heroes. Deterministic damage makes the preview exact.
- **Push direction** is `(unit.pos - ctx.origin).sign()`. Force Wave therefore pushes along its own line, and a radial push would send each hero straight away from the centre.

## Upgrades: stat operations, resolved abilities and triggers

An upgrade never edits a definition. Numbers are changed at the moment they are read, through one stat query, and extra behaviour is attached as more effects or as triggers.

```gdscript
class_name StatOp extends Resource

enum Op { ADD, MULTIPLY }
@export var stat: StringName           # &"damage", &"ap_cost", &"cooldown", &"max_range",
                                       # &"radius", &"push", &"duration", &"move_rate"
@export var op: Op
@export var value: float
@export var needs_target_status: StringName   # optional condition, e.g. &"burning"


class_name UpgradeDef extends Resource

@export var id: StringName
@export var title: String
@export_multiline var text: String
@export var ability_id: StringName     # empty: match by tag, or apply to the unit itself
@export var tag: StringName
@export var stat_ops: Array[StatOp]
@export var extra_effects: Array[EffectDef]
@export var extra_effects_first: bool  # run before the ability's own effects
@export var targeting_override: TargetingDef
@export var triggers: Array[TriggerDef]

func matches(ability: AbilityDef) -> bool
```

```gdscript
class_name Stats

static func resolve(unit: UnitState, ability: AbilityDef, stat: StringName,
        base: int, target: UnitState = null) -> int:
    # 1. gather StatOps named `stat` from unit.upgrades that match `ability`,
    #    and from unit.statuses; skip ops whose condition fails for `target`
    # 2. result = (base + sum of ADDs) * product of MULTIPLYs
    # 3. round, then clamp by stat: ap_cost >= 1, cooldown >= 0, radius >= 0
```

`Abilities.resolve(unit, def)` returns a `ResolvedAbility`: the definition, the final `ap_cost`, `cooldown`, `max_range` and `radius` from the stat query, the targeting (overridden or not), and the effect list with extras merged in. Build it on demand. It is cheap, and having no cache means nothing to invalidate.

How the 17 upgrades map onto those parts:

| Upgrades | Built from |
| --- | --- |
| Wide Blast, Quick Blink, Overcharge, Permafrost, Ignite, Deep Reserves, Vitality | Stat operations only |
| Shockwave | Stat operations: push +1, blocked damage ×2 |
| Gravity Well | Stat operation: push × −1 |
| Pyromaniac | Stat operation with a target-status condition |
| Piercing Bolt | Targeting override to `LineTargeting` |
| Lingering Flames, Afterimage, Chain Bolt | One extra effect each |
| Glacial | Extra effect run first: if the target is Chilled, add Stunned |
| Soul Siphon, Arcane Ward | Triggers |

```gdscript
class_name TriggerDef extends Resource

enum OwnerIs { SOURCE, TARGET, ANYONE }
@export var on: BattleEvent.Kind
@export var owner_is: OwnerIs
@export var effects: Array[EffectDef]
```

Inside `Combat.emit`: append the event, stop if `ctx.depth` is 8 or more, then for each living unit check the triggers on its upgrades and statuses. A trigger fires when the kind matches and the owner condition holds, and its effects run in a child context with that unit as caster and depth + 1.

- **Soul Siphon** is `on = UNIT_DIED`, `owner_is = SOURCE`, effect GainAp 2.
- **Arcane Ward** is `on = TURN_STARTED`, `owner_is = TARGET`, effect AddStatus Shielded.
- **Conditions sprawl.** One optional condition field on StatOp covers the MVP. Resist building an expression language until three upgrades need it.
- **Slots:** count a unit's upgrades with the same `ability_id` when building offers, not in the rules.

## Statuses

A status is a temporary upgrade. It reuses `StatOp` and `TriggerDef`, so the stat query and `Combat.emit` already handle most of it, and only four behaviours need a flag.

```gdscript
class_name StatusDef extends Resource

@export var id: StringName
@export var stat_ops: Array[StatOp]        # Chilled: move_rate -1
@export var triggers: Array[TriggerDef]    # Burning: own TURN_STARTED -> Damage 2
@export var blocks_movement: bool          # Rooted
@export var skips_turn: bool               # Stunned
@export var forces_target: bool            # Taunted
@export var is_shield: bool                # Shielded: `value` is what is left
@export var ends_on_source_turn: bool      # Taunt lasts until the Knight acts again


class_name StatusInstance extends RefCounted

var def: StatusDef
var turns_left: int
var source_id: int
var value: int

func clone() -> StatusInstance
```

Each flag is read in exactly one place:

| Flag | Checked in |
| --- | --- |
| `blocks_movement` | `Rules.legal` for a Move, and the Teleport effect |
| `skips_turn` | `Turns.start_turn` |
| `forces_target` | `UnitTargeting.valid_targets`, which returns only the taunter while it is in range and sight |
| `is_shield` | `Combat.damage` |

- **Re-applying** a status sets `turns_left` to the larger value. Nothing stacks in the MVP.
- **Taunt out of reach:** if the taunter is not a valid target, the boss may target freely. Otherwise Taunt behind a pillar locks the boss out of its own kit.
- **Ground effects** are the same idea on a tile: a `GroundEffect` holds a status to apply or damage to deal, turns left and a source id. It fires when a unit starts its turn there or steps onto it, and counts down at the end of its source's turn.

## Hero AI

The brain is one static function that turns a state into a single command. It never touches the scene, so it runs the same in the game, in tests and in the headless simulator.

```gdscript
class_name HeroBrain

static func choose(state: BattleState, unit_id: int, rng: RandomNumberGenerator) -> Command:
    # 1. flood from the unit; stops = reachable empty tiles plus its own tile
    # 2. candidates: for each stop, for each ability affordable after that move,
    #    for each valid target from that stop -> Candidate(stop, ability, target);
    #    plus Candidate(stop) for a pure move
    # 3. rank by a cheap estimate (raw damage or healing) and keep 20
    # 4. for each kept candidate: sim = state.clone(); apply the Move, then the Cast;
    #    score = profile.score(state, sim, unit_id)
    # 5. pick among the top 3, weighted by score, using rng
    # 6. return that candidate's FIRST command, or EndTurnCommand when nothing
    #    beats standing still


class_name Consideration extends Resource

@export var weight: float = 1.0

func score(before: BattleState, after: BattleState, unit_id: int) -> float:
    return 0.0
```

`AIProfile` is a Resource with an array of considerations and a noise amount. Its `score` is the weighted sum. Each hero definition points at one profile.

| Consideration | Score |
| --- | --- |
| `DamageDealt` | Boss health lost between `before` and `after`, divided by boss max health |
| `HealingDone` | Ally health gained, divided by the healed ally's max health |
| `PreferredRange` | 1 at the ideal distance, falling by 0.25 per tile off |
| `Protection` | 1 when adjacent to the boss, plus 0.5 when on a line between the boss and the weakest ally |
| `Exposure` | −1 when the end tile is inside the boss's threat area |
| `Clumping` | −0.5 per ally within 1 tile |
| `Hazard` | −1 when ending on a ground effect |
| `WindupValue` | The wind-up's damage if the boss stays, times 0.6 because it may dodge |

- **One command at a time.** The loop plays the command and asks again, so the hero re-plans against what actually happened.
- **Shuffling forever:** a hero that keeps finding a slightly better tile never ends its turn. Allow one pure move per turn using `moved_without_acting`. After that, offer only casts and End Turn.
- **Scale:** keep every consideration in roughly −1 to 1. Weights then mean something when you compare them.
- **Threat area:** flood from the boss once per `choose` call, collect every tile it could hit from any stop, and reuse that set for every candidate.
- **Debug table:** print the top 5 candidates with each consideration's contribution. Tuning from that table is far faster than tuning by watching.
- **Cost:** 20 simulations per decision and about 3 decisions per hero turn is 60 clones. That is small even in WebAssembly.

## Board view, unit views and the event presenter

The view layer is three scripts: one that maps tiles to the 3D room, one per unit that knows how to animate, and one that turns an event list into a sequence of awaited animations.

```gdscript
class_name BoardView extends Node3D

@export var tile_size: float = 2.0     # match your floor piece

func to_world(tile: Vector2i) -> Vector3:
    return Vector3((tile.x + 0.5) * tile_size, 0.0, (tile.y + 0.5) * tile_size)

func tile_at_screen(pos: Vector2) -> Vector2i    # camera ray against the floor plane
func show_tiles(layer: StringName, tiles: Array[Vector2i], color: Color) -> void
func clear(layer: StringName) -> void


class_name UnitView extends Node3D

func move_along(points: Array[Vector3]) -> void  # tween, face the direction, play "walk"
func play_once(anim: StringName) -> void         # await animation_finished
func show_damage(amount: int, hp_after: int) -> void
func die() -> void


class_name EventPresenter extends Node

var speed: float = 1.0

func play(events: Array[BattleEvent]) -> void:
    for e in events:
        match e.kind:
            BattleEvent.Kind.UNIT_MOVED:
                await _view(e.unit_id).move_along(_to_points(e.tiles))
            BattleEvent.Kind.DAMAGE:
                await _view(e.unit_id).show_damage(e.amount, e.result)
            # one branch per kind
```

- **Highlight layers:** one `MultiMeshInstance3D` per layer (move range, path, ability range, affected area, wind-up danger), each a few millimetres higher than the last to avoid flicker. Set `transform_format` and `use_colors` before `instance_count`, and use an unshaded material with vertex colour as albedo.
- **Never read the state during playback.** It is already at the end of the command. Health bars change from the DAMAGE event's numbers.
- **Sync check:** in debug builds, after each `play`, compare every UnitView's tile and health with the state and assert. A missing event shows up on the first run instead of as a ghost bug later.
- **Start sequential.** Play events strictly one after another first. Add the `group` field for simultaneous area damage once that feels slow.
- **Speed:** multiply tween durations and `AnimationPlayer.speed_scale` by `speed`. Fast-forward sets it to 3.
- **Camera:** use an orthographic `Camera3D` tilted about 50 degrees. Far tiles then stay the same tap size as near ones. On resize set `keep_aspect` to keep width in portrait and keep height in landscape, and set `size` to the board's extent plus a margin.
- **Health bars** can be Control nodes placed each frame with `camera.unproject_position`, which keeps them crisp at any resolution.

## UI: input states, view model and orientation

The HUD owns a five-state input machine and emits one signal, `command_chosen(cmd)`. It reads the battle through a view model and through previews, and never changes it.

| State | Tap a tile | Tap an ability button | Board shows |
| --- | --- | --- | --- |
| IDLE | Reachable tile: go to MOVE\_PREVIEW | Go to TARGETING | Move range |
| MOVE\_PREVIEW | Same tile: emit Move. Other tile: preview that one | Go to TARGETING | Path and AP cost |
| TARGETING | Valid target: go to CONFIRM | Same button: back to IDLE | Valid targets |
| CONFIRM | Same target: emit Cast. Other valid target: preview that one | Same button: back to IDLE | Affected tiles and predicted numbers |
| LOCKED | Ignored | Ignored | Nothing. Set while events play and heroes act |

```gdscript
class_name BattleViewModel extends RefCounted

var ap: int
var ap_cap: int
var buttons: Array[AbilityButtonModel]    # id, title, ap_cost, cooldown_left, usable
var turn_order: Array[int]                # unit ids from the active unit onward
var reachable: Dictionary[Vector2i, int]  # tile -> AP cost for the boss

static func build(state: BattleState) -> BattleViewModel
```

- **Board taps** arrive in `_unhandled_input`. Act on the left button being released, not pressed, so a finger that slides off cancels.
- **Predicted numbers** come from `Rules.preview`. The HUD never does damage maths of its own.
- **Orientation:** connect to the viewport's `size_changed`. Portrait is `size.y >= size.x`. Make the action bar a `BoxContainer`, flip its `vertical` property, switch its anchor preset between bottom-wide and right-wide, then tell the camera to refit.
- **Resize must be cheap and repeatable.** Safari's bars showing and hiding change the visible height, so the handler fires often.

Safari handling, from a [list of iOS Safari gotchas for web games](https://abratabia.com/mobile-web-games/ios-safari-gotchas.php):

- Keep controls at least 20 px from every edge. System edge swipes take priority over the page.
- A touch can end with a cancel instead of a release when Safari takes it for a gesture. Treat it as a release, or the HUD can stick in a pressed state.
- Double-tap zoom needs `touch-action: manipulation` on the game container, and `overflow: hidden` on the body stops the page scrolling. Check both in the export's HTML shell.
- Audio stays suspended until a tap, so the title screen's "Tap to start" is required, not decoration.
- Under memory pressure or after time in the background, the WebGL context can be lost and the page reloads. Autosave is the recovery path.

## Run layer: encounters, offers and saving

The run layer sits above battles. It holds what survives between encounters, builds each battle's starting state, and is the only place that writes to disk.

```gdscript
class_name RunState extends RefCounted

var run_seed: int
var encounter_index: int
var boss_hp: int
var boss_max_hp: int
var upgrade_ids: Array[StringName]

func to_dict() -> Dictionary
static func from_dict(data: Dictionary) -> RunState


class_name RunConfig extends Resource

@export var heal_percent: float = 0.3
@export var offer_count: int = 3
@export var slots: Array[EncounterSlot]    # each slot lists its possible parties


class_name Catalog extends Resource

@export var upgrades: Array[UpgradeDef]
@export var abilities: Array[AbilityDef]
@export var units: Array[UnitDef]


class_name Streams

static func make(run_seed: int, name: String) -> RandomNumberGenerator:
    var rng := RandomNumberGenerator.new()
    rng.seed = hash("%d/%s" % [run_seed, name])
    return rng
```

- **Named streams:** use `Streams.make(run_seed, "offers/3")` for the offers after encounter 3, `"party/4"` for the party pick, `"ai/4"` for AI noise. A resumed run then rolls the same results without saving any generator state.
- **Seeded shuffle:** `Array.shuffle()` and `pick_random()` use the global generator, not yours. Write a small Fisher–Yates shuffle that takes the `rng`.
- **Offers:** start from the catalog, drop owned upgrades, drop those whose ability already holds 2, shuffle with the offers stream, take `offer_count`.
- **Between encounters:** `boss_hp = mini(boss_max_hp, boss_hp + roundi(boss_max_hp * heal_percent))`. The percentage is one inspector field, so trying values costs nothing.
- **Battle setup:** `BattleSetup.build(run, encounter, catalog)` places the boss on the throne tile with the run's health and upgrades, places heroes on door tiles, and computes `turn_order`.
- **Catalog over folder scans:** an exported Resource listing every definition is explicit and behaves the same in the editor and in an exported build.
- **Saving:** write `JSON.stringify(run.to_dict())` to `user://run.json` after each encounter and each pick. Store ids, never Resources.
- **Loading:** numbers come back from JSON as floats, so cast with `int()`. If the file is missing or unreadable, start a fresh run without an error. On Safari that will happen.

## Tests and the headless simulator

The rules layer has no nodes, so it tests without a scene. A text-board helper makes each test readable at a glance and is worth writing before the first test.

```gdscript
# tests/test_boards.gd
# '.' floor, '#' wall, 'B' boss, 'K' Knight, 'R' Ranger, 'C' Cleric
static func from_text(rows: Array[String]) -> BattleState


# tests/test_grid.gd
extends GutTest

func test_diagonal_step_cannot_cut_a_wall_corner() -> void:
    var state := TestBoards.from_text([
        "B#",
        "..",
    ])
    var boss := state.active()
    assert_false(Grid.can_step(state, boss.pos, Vector2i(1, 1), boss))
```

The example uses GUT. GdUnit4 works the same way. Tests to write first, in build order:

1. A clone changed after copying leaves the original untouched.
2. On an empty board, a flood with budget 2 from the centre reaches 25 tiles.
3. Sight is symmetric for every pair of tiles on the real board. Brute force all 99 × 99 pairs.
4. Move cost: with move rate 2, three steps cost 2 AP and leave 1 step in the pool.
5. One test per effect and one per upgrade, each asserting on the events returned.
6. A wind-up is declared, cancelled by a push, and hits nothing when its tiles are empty.
7. A smoke battle: a boss that always ends its turn loses to every party within 30 rounds. This catches AI loops.

The simulator is a script that extends `SceneTree` and runs with `godot --headless -s tools/sim.gd`. It plays 200 battles per composition against a scripted boss and prints the win rate and average rounds. Build the scripted boss from the hero brain with a damage-only profile. Use the numbers to compare changes, not as truth about how a person plays.

## Debug tools and replays

Deterministic rules give you replays almost for free. A setup plus a command list reproduces any battle, and that one fact covers bug reports, regression tests and undo.

```gdscript
class_name BattleRecord extends RefCounted

var build: String                      # version stamp
var setup: Dictionary                  # run seed, encounter id, boss health, upgrade ids
var commands: Array[Command] = []      # every command applied, player and AI

func to_dict() -> Dictionary
static func from_dict(data: Dictionary) -> BattleRecord


class_name Replay

static func run(record: BattleRecord, catalog: Catalog) -> BattleState:
    # 1. state = BattleSetup.build(...) from record.setup
    # 2. Rules.begin(state)
    # 3. Rules.apply(state, cmd) for each recorded command
    # 4. return the final state
```

- **Record the AI's commands too.** Replaying what the AI did, instead of asking it again, keeps old records valid after you retune it.
- **Bug reports:** put the record in the "copy run log" output. Paste it into a test, call `Replay.run`, and the tester's bug is on your machine.
- **Golden replays:** keep a few records under `tests/replays/` with a checksum of the final state. A rules change that alters any outcome fails the test, and you decide whether that was intended.
- **Checksum:** add `BattleState.checksum()` that folds each unit's id, tile, health and AP into one integer, visiting units in id order.
- **Outdated records:** an illegal command during a replay means the rules changed under the record. Report that, do not crash.
- **AI determinism check:** re-run a record letting the AI choose again with the same seed, and compare its commands with the recorded ones. A difference means something used the global random generator.

A debug panel, compiled in only when `OS.is_debug_build()` is true:

| Control | Use |
| --- | --- |
| Set seed, jump to encounter N | Reach a situation fast |
| Grant an upgrade, set boss health, kill a hero | Test one interaction |
| Toggle grid coordinates and the boss threat area | See what the rules see |
| Toggle the AI candidate table | Tune considerations |
| Speed ×1, ×3, skip | Iterate quickly |

Two things for testing on phones:

- **On-screen log:** an overlay with the last 20 printed lines behind a hidden button. Safari's Web Inspector needs a Mac cabled to the iPhone, and the overlay works on any tester's phone.
- **Version stamp** in a corner of every screen. With offline caching turned on, a phone can keep serving an old build, and the stamp is how you find out.
