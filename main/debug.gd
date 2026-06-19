extends WorldEnvironment

var DEBUG = true
var GPU = false
var time = 0
var max_time = 5
var sum_frames_per_second = 0
var frame_count = 0
var particles = 10
var data_fps = []
var data_particles = []


var main = preload("res://main/main.tscn")
var scene

func _ready() -> void:
	#if scene: queue_free(scene)
	scene = main.instantiate()
	scene.NUM_PARTICLES = particles
	scene.SIMULATE_GPU = GPU
	add_child(scene)

func _process(delta: float) -> void:
	if DEBUG:
		if time < max_time:
			frame_count += 1
			sum_frames_per_second += Engine.get_frames_per_second()
			time += delta
			#print(time)
		else:
			#print("here")
			#print(sum_frames_per_second/frame_count)
			data_fps += [sum_frames_per_second/frame_count]
			data_particles += [particles]
			if sum_frames_per_second/frame_count < 25 or GPU == true:
				print("End of stress test")
				print(data_fps)
				print(data_particles)
				frame_count = 0
				sum_frames_per_second = 0
				time = 0
				_exit_tree()
			else:
				#print("now")
				frame_count = 0
				sum_frames_per_second = 0
				time = 0
				particles +=20
				print(particles)
				#$main.NUM_PARTICLES *= 2
				if is_instance_valid(scene): 
					print(scene)
					scene._exit_tree()
					scene = null
				print(get_child_count())
				scene = main.instantiate()
				scene.NUM_PARTICLES = particles
				scene.SIMULATE_GPU = GPU
				add_child(scene)
