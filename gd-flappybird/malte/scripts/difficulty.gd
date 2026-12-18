## Shared difficulty for every Flappy level (Visuract levels and Malte's
## GDScript level). Every pipe makes the next one a bit harder, with no
## limit, so it keeps getting harder until the player dies.
##
## Three things get harder with each pipe:
##   1. Speed     - pipes and ground move faster.
##   2. Spacing   - pipes come closer together.
##   3. Height    - gaps spread over the whole screen, and can jump further
##                  between one pipe and the next.
##
## Everything is static, so no autoload or scene setup is needed. A new run
## (a reloaded or different level) resets it automatically.
##
## Tweak the numbers below to change how hard it gets, for all levels at once.
class_name Difficulty
extends RefCounted

## Speed added per pipe. 0.03 means: 1.6x at pipe 20, 2.5x at pipe 50,
## 4x at pipe 100. Never stops growing.
const SPEED_PER_PIPE := 0.03

## How fast the pipes move closer together. Distance between pipes is
## divided by (1 + this * pipes): about 0.8x at pipe 20, 0.63x at pipe 50.
const CLOSER_PER_PIPE := 0.012
## Pipes never get closer than this fraction of the level's own spacing,
## so they can't overlap.
const MIN_SPACING := 0.55

## Gap height: how much of the full range is used at pipe 0, and how much
## more each pipe adds. Full range is reached at pipe 13.
const START_HEIGHT := 0.35
const HEIGHT_PER_PIPE := 0.05

## Largest height change between two pipes in a row (as a fraction of the
## full range). Starts small and grows: 2.0 means anything goes.
const START_HEIGHT_STEP := 0.6
const HEIGHT_STEP_PER_PIPE := 0.05
const MAX_HEIGHT_STEP := 2.0

## Full height range for Visuract levels, in pixels up/down from the
## spawner's own Offset Y. Down is a bit bigger than up because the
## standard pipe gap sits above the middle of the screen.
const VISURACT_UP := 260.0
const VISURACT_DOWN := 340.0

static var _scene_id := 0
## Pipes spawned this run. Roughly the score, so it's easy to reason about.
static var _pipes := 0
static var _last_height := 0.0


## Multiply pipe speed and ground speed by this.
static func speed_mult() -> float:
	return 1.0 + SPEED_PER_PIPE * _pipes


## The spawn timer's next wait. Faster pipes and closer spacing both make
## pipes arrive more often. min_spacing 1.0 keeps the level's own spacing.
static func spawn_wait(base_seconds: float, min_spacing := MIN_SPACING) -> float:
	var spacing := maxf(min_spacing, 1.0 / (1.0 + CLOSER_PER_PIPE * _pipes))
	return maxf(0.1, base_seconds * spacing / speed_mult())


## Kept so moving things can stay in step with a new run. Safe to call from
## many nodes every frame.
static func tick(tree: SceneTree, _delta: float) -> void:
	_check_new_run(tree)


## Call when a pipe spawns. Counts the pipe and returns the new gap height
## as -1 (highest) .. 1 (lowest).
static func next_height(tree: SceneTree) -> float:
	_check_new_run(tree)
	var reach := minf(1.0, START_HEIGHT + HEIGHT_PER_PIPE * _pipes)
	var step := minf(MAX_HEIGHT_STEP, START_HEIGHT_STEP + HEIGHT_STEP_PER_PIPE * _pipes)
	var h := randf_range(-reach, reach)
	h = clampf(h, _last_height - step, _last_height + step)
	_last_height = h
	_pipes += 1
	return h


## Height for a Visuract pipe, in pixels added to the spawner's Offset Y.
static func visuract_offset(tree: SceneTree) -> float:
	var h := next_height(tree)
	return h * (VISURACT_DOWN if h > 0.0 else VISURACT_UP)


static func _check_new_run(tree: SceneTree) -> void:
	if tree == null or tree.current_scene == null:
		return
	var id := tree.current_scene.get_instance_id()
	if id != _scene_id:
		_scene_id = id
		_pipes = 0
		_last_height = 0.0
