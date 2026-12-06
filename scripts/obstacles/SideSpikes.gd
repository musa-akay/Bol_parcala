class_name SideSpikes
extends ObstacleBase
## Bir kenardan uzanan diken duvarı: boş tarafa kaç.

const COVER := 0.55

var from_left := true


func build(width: float) -> void:
	if from_left:
		add_solid(-40.0, width * COVER)
		safe_xs = [width * (1.0 + COVER) * 0.5]
	else:
		add_solid(width * (1.0 - COVER), width + 40.0)
		safe_xs = [width * (1.0 - COVER) * 0.5]
