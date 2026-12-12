extends Node
## Sürüş: klavyeyi aracın pedallarına ve direksiyonuna bağlar.
## W gaz · S fren · A/D direksiyon · X geri vites · R ızgaraya dön

var oyun: Node3D

func _physics_process(_delta: float) -> void:
	var a: VehicleBody3D = oyun.arac
	if a == null:
		return
	if oyun.kilit:
		a.set_controls(0.0, 1.0, 0.0)
		return
	var sol := Input.is_physical_key_pressed(KEY_A) or Input.is_action_pressed("ui_left")
	var sag := Input.is_physical_key_pressed(KEY_D) or Input.is_action_pressed("ui_right")
	var gaz := Input.is_physical_key_pressed(KEY_W) or Input.is_action_pressed("ui_up")
	var fren := Input.is_physical_key_pressed(KEY_S) or Input.is_action_pressed("ui_down")
	var geri := Input.is_physical_key_pressed(KEY_X)
	a.set_controls(float(gaz or geri), float(fren), float(sol) - float(sag), geri)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R:
		oyun.bastan()
