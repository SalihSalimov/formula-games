extends VehicleBody3D

## Formula 1 aracı: gövde, dört tekerlek, motor, fren ve direksiyon.
## Pedalları kim kullanacaksa (klavye ya da yapay zekâ sürücüsü) set_controls ile bildirir.
## Değerler 2026 Formula 1 aracına göre: yaklaşık 1000 beygir, 0-100 km/sa 2,6 sn,
## düzlükte 320 km/sa üstü, virajda 5 g'ye kadar yan kuvvet, frende 5 g'ye kadar yavaşlama.
@export var drive_force := 4000.0     # düşük hızda her arka tekere düşen en büyük itiş (N); hız arttıkça kanatlar tutuşu büyütür
@export var braking_force := 60.0     # düşük hızda her tekerin fren gücü; hız arttıkça kanatların bastırmasıyla büyür
@export var steer_limit := 0.48
@export var motor_gucu := 760000.0    # tekerlere ulaşan güç (W)
const DINGIL_ARASI := 3.4
const TEKER_TUTUSU := 2.85
const KANAT := 3.0         # kanatların yere bastırması: KANAT × hız² (N); 180 km/sa'te aracın ağırlığı kadar
const SURUKLEME := 0.75    # hava direnci: SURUKLEME × hız² (N)
const YAY_BASKISI := 1.7   # bastırmanın yaylara binen kısmı (gövde yere sürtmesin diye sınırlı); kalanı tutuşa eklenir
const YAY_SINIRI := 12500.0
const FREN_KANADI := 0.35  # kanat bastırmasının frene katkısı
@export var model_scene: PackedScene
@export var model_path := "res://modeller/SF26_Game.glb"

var throttle := 0.0
var pedal := 0.0
var turn := 0.0
var reverse := false
var graphics_ready := false
var surface_grip := 1.0
var _wheel_grip := PackedFloat32Array()
var _wheels: Array[VehicleWheel3D] = []
var _steering_wheel: Node3D
var _uprights: Array[Node3D] = []
var _front_hubs: Array[VehicleWheel3D] = []
var _rear_calipers: Array[Node3D] = []
var _rear_hubs: Array[VehicleWheel3D] = []

# Arms are independent nodes so exported cars also keep their neutral pose in
# generic viewers. This two-link solve keeps cuffs attached to the wheel in-game.
class ArmPose:
	var frame: Node3D
	var upper: Node3D
	var forearm: Node3D
	var target: Node3D
	var shoulder: Vector3
	var initial_upper: Vector3
	var initial_forearm: Vector3
	var upper_rotation: Quaternion
	var lower_rotation: Quaternion
	var pole: Vector3
	var upper_length: float
	var lower_length: float

	func _init(a: Node3D, b: Node3D, wrist: Node3D) -> void:
		upper = a
		forearm = b
		target = wrist
		frame = upper.get_parent_node_3d()
		shoulder = upper.position
		var end := frame.to_local(target.global_position)
		var axis := shoulder.direction_to(end)
		upper_length = shoulder.distance_to(forearm.position)
		lower_length = forearm.position.distance_to(end)
		initial_upper = shoulder.direction_to(forearm.position)
		initial_forearm = forearm.position.direction_to(end)
		pole = initial_upper.slide(axis).normalized()
		upper_rotation = upper.quaternion
		lower_rotation = forearm.quaternion

	func follow() -> void:
		var end := frame.to_local(target.global_position)
		var axis := shoulder.direction_to(end)
		var dist := maxf(.000001, shoulder.distance_to(end))
		var reach := maxf(1.0, dist / (upper_length + lower_length - .001))
		var a := upper_length * reach
		var b := lower_length * reach
		var along := clampf((a*a - b*b + dist*dist) / (2.0*dist), -a, a)
		var elbow_side := pole.slide(axis)
		if elbow_side.length_squared() < .00000001:
			elbow_side = Vector3.DOWN.slide(axis)
		var joint := shoulder + axis * along + elbow_side.normalized() * sqrt(maxf(0.0, a*a - along*along))
		upper.quaternion = Quaternion(initial_upper, shoulder.direction_to(joint)) * upper_rotation
		upper.scale.y = shoulder.distance_to(joint) / upper_length
		forearm.position = joint
		forearm.quaternion = Quaternion(initial_forearm, joint.direction_to(end)) * lower_rotation
		forearm.scale.y = joint.distance_to(end) / lower_length

var _arms: Array[ArmPose] = []

func _bind_driver_arms(model: Node3D) -> void:
	for side in ["L", "R"]:
		var a := model.find_child("DriverUpperArm_" + side, true, false) as Node3D
		var b := model.find_child("DriverForearm_" + side, true, false) as Node3D
		var wrist := model.find_child("DriverWrist_" + side, true, false) as Node3D
		if a and b and wrist and a.get_parent() == b.get_parent():
			_arms.append(ArmPose.new(a, b, wrist))

func _ready() -> void:
	var model := _load_graphics()
	if model == null:
		return
	$Visual.add_child(model)
	# Godot imports the glTF base metal and roughness. Restore the optional
	# clear coat on rendering backends that support this extra specular layer.
	var head := model.find_child("DriverHead",true,false)
	if head:
		for mesh: MeshInstance3D in head.find_children("*","MeshInstance3D",true,false):
			for surface in mesh.mesh.get_surface_count():
				var finish := mesh.get_active_material(surface) as StandardMaterial3D
				if finish and finish.get_meta("extras",{}).get("sealedShield",false):
					finish.clearcoat_enabled = true
					finish.clearcoat = .86
					finish.clearcoat_roughness = .095
	# Lastiğin yere basan yüzü modelde açık gri; güneşte beyaz benekli görünmesin diye koyulaştır.
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		for surface in mesh.mesh.get_surface_count():
			var rubber := mesh.get_active_material(surface) as StandardMaterial3D
			if rubber and rubber.resource_name.containsn("contact patch"):
				rubber.albedo_color = Color(.5,.5,.5)
	for suffix in ["FL", "FR", "RL", "RR"]:
		var wheel := model.find_child("Wheel_" + suffix, true, false) as Node3D
		var physics_wheel := get_node(suffix) as VehicleWheel3D
		_wheels.append(physics_wheel)
		_wheel_grip.append(physics_wheel.wheel_friction_slip)
		if wheel == null:
			push_error("Missing SF-26 wheel mesh: " + suffix)
			return
		# VehicleBody3D drives along local +Z. The artwork faces -Z.
		# Preserve the model's wheel basis and attach it at the simulated hub.
		if suffix.begins_with("F"):
			_uprights.append(wheel.get_parent_node_3d())
			_front_hubs.append(physics_wheel)
		else:
			var fixed_brake := model.find_child("BrakeFixed_" + suffix, true, false) as Node3D
			if fixed_brake:
				_rear_calipers.append(fixed_brake)
				_rear_hubs.append(physics_wheel)
		wheel.reparent(physics_wheel, true)
		wheel.position = Vector3.ZERO
	_steering_wheel = model.find_child("SteeringWheel", true, false) as Node3D
	graphics_ready = _steering_wheel != null
	_bind_driver_arms(model)

func _process(_delta: float) -> void:
	# Calipers and brake ducts follow the steering knuckle without spinning.
	for i in _uprights.size():
		_uprights[i].global_position = _front_hubs[i].global_position
		_uprights[i].rotation.y = steering
	for i in _rear_calipers.size():
		_rear_calipers[i].global_position = _rear_hubs[i].global_position

func _load_graphics() -> Node3D:
	if model_scene:
		return model_scene.instantiate() as Node3D
	# Model dosyası oyun açılırken modeller/ klasöründen okunur.
	var path := ProjectSettings.globalize_path(model_path)
	if not FileAccess.file_exists(path):
		push_error("Araç modeli bulunamadı: " + model_path)
		return null
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	if document.append_from_file(path, state) != OK:
		push_error("Araç modeli açılamadı: " + path)
		return null
	return document.generate_scene(state) as Node3D

func set_surface_grip(factor: float) -> void:
	surface_grip = clampf(factor,.3,1.3)

func set_controls(accelerator: float, foot_brake: float, steer_left: float, reversing := false) -> void:
	throttle = clampf(accelerator, 0.0, 1.0)
	pedal = clampf(foot_brake, 0.0, 1.0)
	turn = clampf(steer_left, -1.0, 1.0)
	reverse = reversing

func _physics_process(delta: float) -> void:
	var speed := linear_velocity.length()
	# Each rear wheel receives this force. Limit wheel torque at low speed and
	# delivered power at high speed; aerodynamic drag sets the terminal speed.
	var mechanical_grip := lerpf(1.24,1.0,smoothstep(4.0,24.0,speed))
	var agirlik := mass * 9.8
	var bastirma := KANAT * speed * speed
	var yayda := minf(speed * speed * YAY_BASKISI, YAY_SINIRI)
	var kanat_tutusu := (agirlik + bastirma) / (agirlik + yayda)
	var contacts := 0
	for i in _wheels.size():
		_wheels[i].wheel_friction_slip = _wheel_grip[i]*mechanical_grip*surface_grip*kanat_tutusu
		if _wheels[i].is_in_contact():
			contacts += 1
	if contacts >= 3 and global_basis.y.dot(Vector3.UP)>.65:
		var lateral := linear_velocity.dot(global_basis.x)
		var damping := (1.0-smoothstep(5.0,24.0,speed))*surface_grip
		apply_central_force(-global_basis.x * mass * clampf(lateral*3.0,-4.0,4.0)*damping)
	# İtiş: düşük hızda lastiğin kaldırdığı kadar (kanatlar bastırdıkça artar), yüksek hızda motor gücü kadar.
	var wheel_force := minf(drive_force * (agirlik + bastirma) / agirlik, motor_gucu * 0.5 / maxf(1.0, speed))
	if reverse:
		wheel_force = -drive_force*.6*clampf(1.0-speed/13.0,0.0,1.0)
	engine_force = throttle * (1.0-pedal) * wheel_force
	brake = pedal * braking_force * (1.0 + FREN_KANADI * bastirma / agirlik)
	# Direksiyon: tam basış, lastiklerin o hızda kaldırabileceği dönüşün biraz altını ister.
	# Böylece klavyeyle sürerken araç savrulmaz, hız arttıkça direksiyon kendiliğinden incelir.
	var sinir := direksiyon_siniri(speed)
	var hedef := turn * sinir
	var oran := maxf(sinir * 5.0, 0.3) * (1.7 if absf(hedef) < absf(steering) else 1.0)
	steering = move_toward(steering, hedef, delta * oran)
	if _steering_wheel:
		_steering_wheel.rotation.z = steering * 3.5
		for arm in _arms:
			arm.follow()
	if speed > 1.0:
		apply_central_force(-linear_velocity * speed * SURUKLEME)
		apply_central_force(-global_basis.y * yayda)

## O hızda tekerlerin en çok kaç radyan dönebileceği: lastik tutuşunun onda sekizini isteyen açı.
func direksiyon_siniri(speed: float) -> float:
	var yere_basma := 9.8 + KANAT * speed * speed / mass
	var kaldirir := 0.8 * TEKER_TUTUSU * surface_grip * yere_basma
	return minf(steer_limit, atan(DINGIL_ARASI * kaldirir / maxf(speed * speed, 1.0)))

func reset_at(pose: Transform3D) -> void:
	global_transform = pose
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	steering = 0.0
	engine_force = 0.0
	brake = 0.0
	set_controls(0.0, 0.0, 0.0)
	sleeping = false
