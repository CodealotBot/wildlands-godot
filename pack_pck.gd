extends SceneTree

var initialized = false

func _process(_delta: float) -> bool:
	if initialized:
		return true
	initialized = true
	var packer = PCKPacker.new()
	packer.pck_start("res://game.pck", 4096)
	packer.add_file("res://project.godot", "project.godot")
	packer.add_file("res://Main.gd", "Main.gd")
	packer.add_file("res://Main.tscn", "Main.tscn")
	packer.add_file("res://terrain.gdshader", "terrain.gdshader")
	packer.add_file("res://assets/models/pine.glb", "assets/models/pine.glb")
	packer.add_file("res://assets/models/oak.glb", "assets/models/oak.glb")
	packer.add_file("res://assets/models/birch.glb", "assets/models/birch.glb")
	packer.add_file("res://assets/models/spruce.glb", "assets/models/spruce.glb")
	packer.flush()
	print("PCK created successfully")
	quit()
	return true
