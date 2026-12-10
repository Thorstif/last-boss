class_name EncounterSlotDef
extends Resource
## One slot in a run: the parties that may appear there. The run seed picks one, so the curve is
## authored but runs still differ. A single entry makes the slot fixed.

@export var compositions: Array[PartyDef] = []
