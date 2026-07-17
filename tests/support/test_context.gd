class_name TestContext
extends RefCounted

var assertions := 0
var failures: Array[String] = []
var current_suite_completed := false


func assert_true(value: bool, message: String) -> void:
	assertions += 1
	if not value:
		failures.append(message)


func assert_equal(actual: Variant, expected: Variant, message: String) -> void:
	assertions += 1
	if actual != expected:
		failures.append("%s (expected=%s, actual=%s)" % [message, expected, actual])


func assert_false(value: bool, message: String) -> void:
	assert_true(not value, message)


func assert_approx(actual: float, expected: float, message: String, tolerance := 0.0001) -> void:
	assertions += 1
	if absf(actual - expected) > tolerance:
		failures.append("%s (expected=%s, actual=%s)" % [message, expected, actual])


func assert_has(values: Array, expected: Variant, message: String) -> void:
	assertions += 1
	if not values.has(expected):
		failures.append("%s (missing=%s, actual=%s)" % [message, expected, values])


func begin_suite() -> void:
	current_suite_completed = false


func complete_suite() -> void:
	current_suite_completed = true
