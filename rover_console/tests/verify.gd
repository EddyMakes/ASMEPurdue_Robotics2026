extends SceneTree


func _initialize() -> void:
	call_deferred("verify")


func verify() -> void:
	var app: Control = load("res://console.tscn").instantiate()
	root.add_child(app)
	await app.run_smoke_test()
