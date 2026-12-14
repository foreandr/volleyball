extends SceneTree

func _initialize() -> void:
	check_notices.call_deferred()

func check_notices() -> void:
	var game=load("res://scripts/volleyball_match.gd")
	var penalties:=0
	for key in game.GRADE_PLAYS:
		var notice:String=game.GRADE_PLAYS[key]
		var negative:=notice.begins_with("\u2212 ")
		if negative: penalties+=1
		if not (negative or notice.begins_with("+ ")) or notice.contains("\ufffd"):
			push_error("Invalid teammate grade text for "+key+": "+notice)
			quit(1)
			return
	print("Checked ",game.GRADE_PLAYS.size()," grade notices including ",penalties," penalties")
	quit()
