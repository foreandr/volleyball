extends RefCounted

var buttons: Array[int] = []
var frozen_error := INF
var resume_shift := 0.

func clear() -> void:
	buttons.clear()
	frozen_error=INF
	resume_shift=0.

func press(index:int,live_error:float) -> void:
	if index in buttons: return
	if is_finite(frozen_error):
		resume_shift=live_error-frozen_error
		frozen_error=INF
	buttons.append(index)

func release(index:int,live_error:float) -> void:
	if not index in buttons: return
	buttons.erase(index)
	if buttons.is_empty(): frozen_error=live_error-resume_shift

func meter_error(live_error:float) -> float:
	return frozen_error if is_finite(frozen_error) else live_error-resume_shift
