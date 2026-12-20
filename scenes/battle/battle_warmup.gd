class_name BattleWarmup
extends RefCounted
## A built battle drawn once before it is needed (behind the title screen), so the browser
## prepares every shader then and not mid-fight: each figure the run can bring (the boss and
## every hero in its parties), solid and fading; the tile highlights in every pattern; statuses,
## a shield bubble, a damage number, a lethal preview, the selection and wind-up rings and a
## taunt tether; the pillars see-through; every spell effect (orb with its halo and floor light,
## arrow, glowing sparks, flash, gathering motes, ring, beam, dust, refused cross); the fallen's
## leavings; and the screen grade. WebGL compiles a shader the first time something is drawn with
## it, which on a phone is a visible stutter.

const LAYER_PREFIX: String = "warmup_"
## How long the screen grade is drawn under the title before it stops.
const GRADE_SECONDS: float = 0.3


## Puts the warm-up on `board_view` (and `grade` under the title for a moment); returns the node
## holding it.
static func show(
		board_view: BoardView, board: BoardDef, boss: UnitDef, run: RunDef, icons: UiIcons,
		grade: ScreenGrade) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Warmup"
	board_view.add_child(holder)
	var units: Array[UnitDef] = [boss]
	for slot: EncounterSlotDef in run.slots:
		for party: PartyDef in slot.compositions:
			for hero: UnitDef in party.heroes:
				if not units.has(hero):
					units.append(hero)
	var floor_cells: Array[Vector2i] = []
	for y: int in board.height:
		for x: int in board.width:
			if not board.blocks_move(Vector2i(x, y)):
				floor_cells.append(Vector2i(x, y))
	var views: Array[UnitView] = []
	for index: int in units.size() * 2:  # each figure twice: solid, and fading (a death)
		var unit: UnitDef = units[index % units.size()]
		var view := UnitView.new()
		view.setup(-1 - index, unit.color, unit.max_hp, index > 0, icons.statuses, unit.id)
		holder.add_child(view)
		view.position = board_view.cell_to_world(floor_cells[(index * 3) % floor_cells.size()])
		if index >= units.size():
			view.body.figure().set_transparent(true)
		views.append(view)
	_unit_effects(holder, views, icons)
	_spell_effects(holder, board_view.cell_to_world(floor_cells[floor_cells.size() / 2]))
	var trophies := Trophies.new()
	holder.add_child(trophies)
	var fallen: Array[Dictionary] = []
	for hero_class: String in ["knight", "ranger", "cleric"]:
		fallen.append({"name": hero_class, "class": hero_class, "tile": [1 + fallen.size(), 1]})
	trophies.show_fallen(fallen, board_view.cell_to_world)
	board_view.occluders().warm()
	grade.warm(true)
	holder.create_tween().tween_callback(grade.warm.bind(false)).set_delay(GRADE_SECONDS)
	for pattern: int in BoardView.Pattern.values():
		var cells: Array[Vector2i] = [floor_cells[(pattern * 5 + 1) % floor_cells.size()]]
		board_view.show_tiles(StringName(LAYER_PREFIX + str(pattern)), cells, Color.WHITE, pattern as BoardView.Pattern)
	return holder


## Takes the warm-up off `board_view`, and `grade` back to normal.
static func clear(board_view: BoardView, holder: Node3D, grade: ScreenGrade) -> void:
	grade.warm(false)
	for pattern: int in BoardView.Pattern.values():
		board_view.clear_tiles(StringName(LAYER_PREFIX + str(pattern)))
	if is_instance_valid(holder):
		board_view.remove_child(holder)
		holder.queue_free()


## Statuses (and their icons), a shield, a pop, a lethal preview, the rings and a tether.
static func _unit_effects(holder: Node3D, views: Array[UnitView], icons: UiIcons) -> void:
	var first: UnitView = views[0]
	for status: StringName in StatusFx.SHOWN + icons.statuses.keys():
		first.add_status(status)
	first.set_shield(2)
	first.pop_number(3)
	first.pop_text("!", Color.WHITE)
	first.bar.preview(99, 2, true)
	var second: UnitView = views[1 % views.size()]
	second.body.selected = true
	second.body.set_charging(true)
	var tether := Tether.new()
	holder.add_child(tether)
	tether.setup(first, second)


## One of each spell effect at `at`, long enough to be drawn a few times.
static func _spell_effects(holder: Node3D, at: Vector3) -> void:
	var color: Color = SpellFx.ARCANE
	SpellFx.fly(holder, at + Vector3(-1, 1, 0), at + Vector3(1, 1, 0), color, 2.0)
	SpellFx.fly(holder, at + Vector3(1, 1, 1), at + Vector3(-1, 1, 1), color, 2.0, 0.0, true)
	SpellFx.burst(holder, at, color)  # glowing sparks and a flash
	SpellFx.floor_light(holder, at, color, 1.0, 2.0)
	SpellFx.gather(holder, at + Vector3.UP, color, 2.0)
	SpellFx.linger(holder, at, SpellFx.EMBER, 8, 0.5)
	SpellFx.ring(holder, at, color, 0.2, 1.0, 2.0)
	SpellFx.column(holder, at, color, 2.0, true)
	SpellFx.dust(holder, at, 2.0)
	SpellFx.cross(holder, at)
