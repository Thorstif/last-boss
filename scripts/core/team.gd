class_name Team
extends RefCounted
## Which side a unit is on. Plain ints so they survive cloning, saving and comparison.

const NONE: int = -1
const BOSS: int = 0
const HERO: int = 1
