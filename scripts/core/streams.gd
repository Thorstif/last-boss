class_name Streams
extends RefCounted
## Named random streams derived from one run seed. Each system (party picks, offers, turn-order
## ties, AI noise) draws from its own stream, so changing how one of them uses randomness never
## reshuffles the others, and a resumed run rolls the same results without saving any rng state.


## A generator seeded from `run_seed` and `name`, e.g. "offers/3". Same inputs, same sequence.
static func make(run_seed: int, name: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d/%s" % [run_seed, name]).hash()
	return rng
