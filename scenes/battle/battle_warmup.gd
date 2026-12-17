class_name BattleWarmup
extends RefCounted
## A built battle drawn once before it is needed (behind the title screen), so the browser
## prepares every shader then and not in the first second of the fight: each figure the run can
## bring (the boss and every hero in its parties), and the tile highlights in every pattern.
## WebGL compiles a shader the first time something is drawn with it, which on a phone is a
## visible stutter.

const LAYER_PREFIX: String = "warmup_"


## Puts the warm-up figures and highlights on `board_view`; returns the node holding the figures.
static func show(board_view: BoardView, board: BoardDef, boss: UnitDef, run: RunDef, icons: UiIcons) -> Node3D:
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
	for index: int in units.size():
		var unit: UnitDef = units[index]
		var view := UnitView.new()
		view.setup(-1 - index, unit.color, unit.max_hp, index > 0, icons.statuses, unit.id)
		holder.add_child(view)
		view.position = board_view.cell_to_world(floor_cells[(index * 3) % floor_cells.size()])
	for pattern: int in BoardView.Pattern.values():
		var cells: Array[Vector2i] = [floor_cells[(pattern * 5 + 1) % floor_cells.size()]]
		board_view.show_tiles(StringName(LAYER_PREFIX + str(pattern)), cells, Color.WHITE, pattern as BoardView.Pattern)
	return holder


## Takes the warm-up off `board_view`.
static func clear(board_view: BoardView, holder: Node3D) -> void:
	for pattern: int in BoardView.Pattern.values():
		board_view.clear_tiles(StringName(LAYER_PREFIX + str(pattern)))
	if is_instance_valid(holder):
		board_view.remove_child(holder)
		holder.queue_free()
