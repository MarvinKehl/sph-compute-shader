extends WorldEnvironment

@export var camera_1 : Node
@export var camera_2 : Node
@export var camera_3 : Node

var cameras = []
var num = 0


func _ready() -> void:
	cameras = [camera_1, camera_2, camera_3]

func _physics_process(_delta: float) -> void:
	#$rot.play("rotate_camera")
	if Input.is_action_just_pressed("left"):
		if num < 2:
			num += 1
		else:
			num = 0
		
		for i in [0, 1, 2]:
			if i == num:
				cameras[i].current = true
			else:
				cameras[i].current = false
	
	if Input.is_action_just_pressed("right"):
		if num > 0:
			num -= 1
		else:
			num = 2
		
		for i in [0, 1, 2]:
			if i == num:
				cameras[i].current = true
			else:
				cameras[i].current = false
		
