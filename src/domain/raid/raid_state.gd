class_name RaidState
extends RefCounted

const PREPARING := &"PREPARING"
const ACTIVE := &"ACTIVE"
const EXTRACTING := &"EXTRACTING"
const SUCCESS := &"SUCCESS"
const DEAD := &"DEAD"
const ABANDONED := &"ABANDONED"
const TIMED_OUT := &"TIMED_OUT"

var state: StringName = PREPARING
var duration := 0.0
var elapsed := 0.0


func start(new_duration: float) -> bool:
	if state != PREPARING:
		return false
	duration = maxf(0.0, new_duration)
	elapsed = 0.0
	state = ACTIVE
	return true


func begin_extraction() -> bool:
	if state != ACTIVE:
		return false
	state = EXTRACTING
	return true


func cancel_extraction() -> bool:
	if state != EXTRACTING:
		return false
	state = ACTIVE
	return true


func complete_extraction() -> bool:
	if state != EXTRACTING:
		return false
	state = SUCCESS
	return true


func die() -> bool:
	if state not in [ACTIVE, EXTRACTING]:
		return false
	state = DEAD
	return true


func abandon() -> bool:
	if state not in [ACTIVE, EXTRACTING]:
		return false
	state = ABANDONED
	return true


func advance_time(delta: float) -> void:
	if state not in [ACTIVE, EXTRACTING]:
		return
	elapsed += maxf(0.0, delta)
	if elapsed + 0.0001 >= duration:
		state = TIMED_OUT


func is_terminal() -> bool:
	return state in [SUCCESS, DEAD, ABANDONED, TIMED_OUT]
