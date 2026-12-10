extends GutTest
## Example unit test: core classes are plain objects, so tests need no scene.


func test_spend_within_budget_reduces_points() -> void:
	var ap := ActionPointPool.new(4)
	assert_true(ap.spend(3))
	assert_eq(ap.current, 1)


func test_spend_over_budget_is_rejected_and_changes_nothing() -> void:
	var ap := ActionPointPool.new(2)
	assert_false(ap.spend(3))
	assert_eq(ap.current, 2)


func test_negative_cost_is_rejected() -> void:
	var ap := ActionPointPool.new(2)
	assert_false(ap.spend(-1))
	assert_eq(ap.current, 2)


func test_refill_restores_maximum() -> void:
	var ap := ActionPointPool.new(5)
	ap.spend(5)
	ap.refill()
	assert_eq(ap.current, 5)


func test_spend_emits_changed_with_new_values() -> void:
	var ap := ActionPointPool.new(4)
	watch_signals(ap)
	ap.spend(1)
	assert_signal_emitted_with_parameters(ap, "changed", [3, 4])
