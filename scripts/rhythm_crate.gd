class_name RhythmCrate
extends RefCounted
## Klopf-Kiste: 4 Candy-Pads, Sequenz nachklopfen (Simon). Falscher Ton setzt zurück.

const CHOICES := 4

var seq: Array = []
var progress: int = 0

func setup(data: Dictionary) -> void:
	var r: Dictionary = data["rhythm"]
	seq = (r["seq"] as Array).duplicate()
	progress = 0

func push(choice: int) -> Dictionary:
	## choice: 0..3 -> {"correct": bool, "done": bool, "reset": bool}
	if seq.is_empty():
		return {"correct": false, "done": false, "reset": false}
	if int(seq[progress]) == choice:
		progress += 1
		var done := progress >= seq.size()
		return {"correct": true, "done": done, "reset": false}
	progress = 0
	return {"correct": false, "done": false, "reset": true}

func is_solved() -> bool:
	return not seq.is_empty() and progress >= seq.size()

func progress_ratio() -> float:
	return float(progress) / float(maxi(1, seq.size()))
