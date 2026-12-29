extends SceneTree

func _ready() -> void:
	var config = ConfigFile.new()
	config.set_value("Web", "platform", "Web")
	config.set_value("Web", "export_path", "web_export/game.html")
	config.set_value("Web", "features", "")
	config.set_value("Web", "custom_template", "")
	config.set_value("Web", "version", "4.8.stable")
	config.save("res://export_presets.cfg")
	print("export_presets.cfg written by Godot")
	quit()
