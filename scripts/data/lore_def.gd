class_name LoreDef
extends Resource
## The game's voice: heroes' names and one-line lives, their last words, the Archmage's rare
## remarks, and how the tavern tells a run. Pure text, so it can be rewritten without touching
## code. Every bio must read after "who": "Brannoc the Knight, who owes the tavern forty gold."
## TODO(review): every line here is my draft of the tone; see DECISIONS_TO_REVIEW.md.

@export var first_names: Array[String] = []
## "who ...": present tense, lower case, no full stop.
@export var bios: Array[String] = []
## A legend's bio; %d is the fight they killed you in.
@export var legend_bio: String = "killed you in fight %d, and has been dining out on it since"
## A hero's last line, said as they fall (only when they fall alone).
@export var last_words: Array[String] = []

@export_group("Archmage")
## The boss stepped out of a wind-up.
@export var bark_dodge: Array[String] = []
## One spell killed several heroes.
@export var bark_multi_kill: Array[String] = []
## A big hit landed on the boss.
@export var bark_hurt: Array[String] = []
## The boss dropped to low health.
@export var bark_low: Array[String] = []
## A legend from a past run fell.
@export var bark_legend: Array[String] = []
@export var bark_victory: Array[String] = []
@export var bark_defeat: Array[String] = []

@export_group("Tavern")
## The run is won. %d: heroes who went in.
@export var tavern_won: String = "The Archmage still stands. %d adventurers went in. None came out."
## The run is lost. %d: the fight; %s: who killed the boss.
@export var tavern_lost: String = "The Archmage fell in fight %d. %s carried the news to the tavern."
## One of the fallen, remembered. %s: name, %s: bio.
@export var tavern_fallen: String = "Among the fallen: %s, who %s."
## After a loss. %d: heroes the boss killed.
@export var tavern_toll: String = "%d adventurers did not come back. The rest will."
