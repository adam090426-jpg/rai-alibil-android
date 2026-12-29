class_name Sounds
extends RefCounted
## مخارج الصوت: PLACES (السوق والقرى والناس والخلا) و VEHICLES (الموتر والعربات). الباقي (المطر، الصفارة، الجرس) على المخرج الأساسي.
## المستويات من الإعدادات (GraphicsSettings): 1.0 = زي ما كانت.

const PLACES := "Places"
const VEHICLES := "Vehicles"

static func bus(n: String) -> StringName:
	if AudioServer.get_bus_index(n) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, n)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
		apply()
	return n

static func apply() -> void:
	AudioServer.set_bus_mute(0, GraphicsSettings.mute)
	for e: Array in [[PLACES, GraphicsSettings.people_vol], [VEHICLES, GraphicsSettings.vehicle_vol]]:
		var i := AudioServer.get_bus_index(e[0])
		if i < 0: continue
		var k: float = GraphicsSettings.LEVELS[e[1]]
		AudioServer.set_bus_mute(i, k <= 0.0)
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(k, 0.001)))
