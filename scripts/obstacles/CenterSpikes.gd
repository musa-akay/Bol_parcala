class_name CenterSpikes
extends ObstacleBase
## Ortada diken bloğu: bir yanından geç ya da bölünüp iki yanından geç.

const COVER := 0.30


func build(width: float) -> void:
	add_solid(width * (0.5 - COVER * 0.5), width * (0.5 + COVER * 0.5))
	safe_xs = [width * (0.5 - COVER * 0.5) * 0.5, width - width * (0.5 - COVER * 0.5) * 0.5]
