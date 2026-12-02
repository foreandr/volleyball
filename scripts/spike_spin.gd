extends RefCounted

enum { TOPSPIN, LEFT, RIGHT, FLOAT, BACKSPIN }
const LABELS := ["Topspin","Left spin","Right spin","Float","Backspin"]

static func cycle(current:int, direction:int) -> int:
	return posmod(current+direction,LABELS.size())

static func input_step(event:InputEvent) -> int:
	if not event.is_pressed() or event.is_echo(): return 0
	if event is InputEventJoypadButton:
		if event.button_index==JOY_BUTTON_DPAD_LEFT: return -1
		if event.button_index==JOY_BUTTON_DPAD_RIGHT: return 1
	elif event is InputEventKey:
		if event.physical_keycode==KEY_LEFT: return -1
		if event.physical_keycode==KEY_RIGHT: return 1
	return 0

static func curve(direction:Vector3,choice:int,strength:float) -> Vector3:
	var forward := direction.slide(Vector3.UP).normalized()
	match choice:
		LEFT: return (Vector3.DOWN*.8+forward.cross(Vector3.UP)*.6)*strength
		RIGHT: return (Vector3.DOWN*.8+Vector3.UP.cross(forward)*.6)*strength
		FLOAT: return Vector3.ZERO
		BACKSPIN: return Vector3.UP*strength
	return Vector3.DOWN*strength

static func rotation_axis(direction:Vector3,choice:int) -> Vector3:
	var top := Vector3.UP.cross(direction.slide(Vector3.UP)).normalized()
	match choice:
		LEFT: return (top*.8+Vector3.UP*.6).normalized()
		RIGHT: return (top*.8-Vector3.UP*.6).normalized()
		FLOAT: return Vector3.ZERO
		BACKSPIN: return -top
	return top
