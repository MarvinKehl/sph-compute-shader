extends Node

@export var NUM_PARTICLES = int(3000)#int(pow(27,2))#16129#int(pow(10,2))
var SPACE = 25
var particle_pos := PackedVector3Array()
var particle_pos_x = []
var particle_pos_y = []
var particle_pos_z = []
var particle_vel := PackedVector3Array()
var particle_vel_x = []
var particle_vel_y = []
var particle_vel_z = []
var particle_friends = []
var particle_alive = []
var simulation_time = 0
@export var SIMULATE_GPU = true

var output_data_value = 8 # number of output values needed for the result
var gravity_test =  false
var emitting = true
var sph = true

#var IMAGE_SIZE = int(ceil(sqrt(ceil(output_data_value/4.)*NUM_PARTICLES)))

var IMAGE_SIZE = int(ceil(sqrt(NUM_PARTICLES)))
var image_blocks = int(ceil(output_data_value/4.))

var particle_data : Image
var particle_data_texture : ImageTexture
var velocity_data : Image
var velocity_data_texture : ImageTexture

@export_category("Particle Settings")
@export_range(0, 50) var friend_radius = 10.0
@export_range(0, 50) var avoid_radius = 5.0
@export_range(0, 100) var min_vel = 10.0
@export_range(0, 100) var max_vel = 15.0
@export_range(0, 100) var alignment_factor = 10.0
@export_range(0, 100) var cohesion_factor = 1.5
@export_range(0, 100) var separation_factor = 2.0

@export_category("Rendering")
enum ParticleColorMode {SOLID, HEADING, FRIENDS, BIN, DETECTION}

@export var particle_color = Color(Color.WHITE):
	set(new_color):
		particle_color = new_color
		if is_inside_tree():
			$particle.process_material.set_shader_parameter("color", particle_color)

@export_range(.1, 1.0) var particle_scale = .5:
	set(new_scale):
		particle_scale = new_scale
		if is_inside_tree():
			$particle.process_material.set_shader_parameter("scale", particle_scale)
			
@export var particle_color_mode : ParticleColorMode:
	set(new_color_mode):
		particle_color_mode = new_color_mode
		if is_inside_tree():
			$particle.process_material.set_shader_parameter("color_mode", particle_color_mode)

@export var particle_max_friends = 10:
	set(new_max_friends):
		particle_max_friends = new_max_friends
		if is_inside_tree():
			$particle.process_material.set_shader_parameter("max_friends", particle_max_friends)

@export var active_particles = 0
	#set(new_active_particles):
	#	active_particles = new_active_particles
	#	if is_inside_tree():
	#		$particle.process_material.set_shader_parameter("active_particles", 100)
			

#GPU Variables
var rd:= RenderingServer.create_local_rendering_device()#RenderingDevice
var particle_compute_shader: RID
var pipeline: RID
var bindings: Array
var uniform_set: RID

var particle_pos_buffer_x: RID
var particle_pos_buffer_y: RID
var particle_pos_buffer_z: RID
var particle_vel_buffer_x: RID
var particle_vel_buffer_y: RID
var particle_vel_buffer_z: RID
var particle_alive_buffer: RID
var internal_data_buffer: RID
var params_buffer: RID
var params_uniform: RDUniform
var particle_data_buffer: RID
#var velocity_data_buffer: RID


var DEBUG = true
var time = 0
var max_time = 5
var sum_frames_per_second = 0
var frame_count = 0
#var data = []


func _ready() -> void:
	print(IMAGE_SIZE)
	print(image_blocks)
	particle_data = Image.create(IMAGE_SIZE, image_blocks*IMAGE_SIZE, false, Image.FORMAT_RGBAH)
	particle_data_texture = ImageTexture.create_from_image(particle_data)

	particle_color = particle_color
	particle_scale = particle_scale
	for i in range(0,NUM_PARTICLES):
		particle_friends.append(1)
	_generate_particles()
	#_update_data_texture()
	$particle.amount = NUM_PARTICLES
	$particle.process_material.set_shader_parameter("particle_data", particle_data_texture)
	#print("now")
	$particle.process_material.set_shader_parameter("color_mode", particle_color_mode)
	$particle.process_material.set_shader_parameter("max_friends", particle_max_friends)
	$particle.visible = true
	$space.scale = Vector3(SPACE, SPACE, SPACE)
	$UI/VBoxContainer/pos.custom_minimum_size = Vector2(250, image_blocks*250) 
	$UI/VBoxContainer/pos.texture = particle_data_texture
	#$UI/VBoxContainer/vel.texture = velocity_data_texture
	#$space.position = Vector3(SPACE/2, SPACE/2, SPACE/2)
	if SIMULATE_GPU:
		_setup_compute_shader()
		_update_particle_GPU(0)

func _process(delta):
	get_window().title = "Particles: " + str(active_particles) + "/" +str(NUM_PARTICLES) + " / FPS: " + str(Engine.get_frames_per_second())
	if SIMULATE_GPU:
		_sync_particle_GPU()
	#else:
	#	_particle_script_CPU(delta)
	_update_data_texture()
	
	if SIMULATE_GPU:
		_update_particle_GPU(delta)

	#if DEBUG:
	#	if time < max_time:
	#		frame_count += 1
	#		sum_frames_per_second += Engine.get_frames_per_second()
	#		time += delta
	#	else:
	#		print(sum_frames_per_second/frame_count)
	#		#data += [sum_frames_per_second/frame_count]
	#		if sum_frames_per_second/frame_count < 60:
	#			print("End of stress test")
	#			#print(data)
	#			frame_count = 0
	#			sum_frames_per_second = 0
	#			time = 0
	#			_exit_tree()
	#		else:
	#			frame_count = 0
	#			sum_frames_per_second = 0
	#			time = 0
	#			NUM_PARTICLES *= 2
	#			get_tree().reload_current_scene()



func _generate_particles():
	var x = 0
	var y = 0
	var z = 0
	var phi = PI/8
	for i in NUM_PARTICLES:
		if gravity_test or sph:
			if emitting:
				#particle_pos.append(Vector3(randf_range(-.5, .5)*SPACE, randf_range(-.5, .5)*SPACE, randf_range(-.5, .5)*SPACE))
				#particle_vel.append(Vector3(0., 0., 0.))
				z = i%3
				y = int(i/3)%3
				#y = int(int(i/3)/3)
				var radius = 0.5

				#print(str(x)+ ", " +  str(y)+", " + str(z))

				particle_pos_x.append(SPACE*0.45)
				particle_pos_y.append(z*2.05*radius+SPACE/4)
				particle_pos_z.append(y*2.05*radius)

				#particle_pos_x.append(0.)
				#particle_pos_y.append(i*1.5)
				#particle_pos_z.append(0.)
				#print(particle_pos_y)

				#particle_pos_x.append(sin(i*phi)*4*radius)
				#particle_pos_y.append(SPACE*0.45)
				#particle_pos_z.append(cos(i*phi)*4*radius)
				particle_vel_x.append(-10.)
				particle_vel_y.append(0.01)
				particle_vel_z.append(0.01)
				particle_alive.append(0)
			else:
				particle_pos_x.append(randf_range(-.4, .4)*SPACE)
				particle_pos_y.append(randf_range(-.4, .4)*SPACE)
				particle_pos_z.append(randf_range(-.4, .4)*SPACE)
				particle_vel_x.append(0.)
				particle_vel_y.append(0.)
				particle_vel_z.append(0.)
				particle_alive.append(0)


		else:
			particle_pos.append(Vector3(randf_range(-.5, .5)*SPACE, randf_range(-.5, .5)*SPACE, randf_range(-.5, .5)*SPACE))
			particle_vel.append(Vector3(randf_range(-1.0, 1.0)*max_vel, randf_range(-1.0, 1.0)*max_vel, randf_range(-1.0, 1.0)*max_vel))
			particle_pos_x.append(particle_pos[i].x)
			particle_pos_y.append(particle_pos[i].y)
			particle_pos_z.append(particle_pos[i].z)
			particle_vel_x.append(particle_vel[i].x)
			particle_vel_y.append(particle_vel[i].y)
			particle_vel_z.append(particle_vel[i].z)

func _update_data_texture(): 
	if SIMULATE_GPU:
		var particle_data_image_data := rd.texture_get_data(particle_data_buffer, 0)
		particle_data.set_data(IMAGE_SIZE, image_blocks*IMAGE_SIZE, false, Image.FORMAT_RGBAH, particle_data_image_data)
		#var velocity_data_image_data := rd.texture_get_data(velocity_data_buffer, 0)
		#velocity_data.set_data(IMAGE_SIZE, IMAGE_SIZE, false, Image.FORMAT_RGBAH, velocity_data_image_data)
		#particle_data_texture.update(particle_data)
	else:
		for i in NUM_PARTICLES:
			var pixel_pos = Vector2(int(i% (IMAGE_SIZE)), int(i / (IMAGE_SIZE)))
			particle_data.set_pixel(pixel_pos.x, pixel_pos.y, Color(particle_pos_x[i], particle_pos_y[i], particle_pos_z[i], particle_friends[i]))
			particle_data.set_pixel(pixel_pos.x, pixel_pos.y+int(IMAGE_SIZE/2), Color(particle_vel_x[i], particle_vel_y[i], particle_vel_z[i], 1))
	#print(particle_vel_x[0])
	particle_data_texture.update(particle_data)
	#print(particle_data.get_pixel(0,17))
	#$UI/VBoxContainer/pos.texture = particle_data_texture
	#$UI/VBoxContainer/vel.texture = velocity_data_texture

# func _particle_script_CPU(delta) -> void:
# 	for i in NUM_PARTICLES:
# 		var my_pos = Vector3(particle_pos_x[i], particle_pos_y[i], particle_pos_z[i])
# 		var my_vel = Vector3(particle_vel_x[i], particle_vel_y[i], particle_vel_z[i])
# 		var avg_vel = Vector3.ZERO
# 		var midpoint = Vector3.ZERO
# 		var separation_vec = Vector3.ZERO
# 		var num_friends = 0
# 		var num_avoids = 0
# 		for j in NUM_PARTICLES:
# 			if i != j:
# 				var other_pos = Vector3(particle_pos_x[j], particle_pos_y[j], particle_pos_z[j])
# 				var dist = my_pos.distance_to(other_pos)
# 				var other_vel = Vector3(particle_vel_x[j], particle_vel_y[j], particle_vel_z[j])
# 				if dist <= friend_radius:
# 					num_friends += 1
# 					avg_vel += other_vel
# 					midpoint += other_pos
# 					if dist < avoid_radius:
# 						num_avoids += 1
# 						separation_vec += my_pos-other_pos
# 		if num_friends > 0:
# 			avg_vel /= num_friends
# 			my_vel += avg_vel.normalized()*alignment_factor

# 			midpoint /= num_friends
# 			my_vel += (midpoint-my_pos).normalized()*cohesion_factor

# 			if num_avoids > 0:
# 				my_vel += separation_vec.normalized()*separation_factor
# 			particle_friends[i] = num_friends

# 		var vel_mag = my_vel.length()
# 		vel_mag = clamp(vel_mag, min_vel, max_vel)
# 		my_vel = my_vel.normalized()*vel_mag

# 		my_pos += my_vel * delta
		
# 		my_pos = Vector3(	wrapf(my_pos.x, -SPACE/2, SPACE/2),
# 							wrapf(my_pos.y, -SPACE/2, SPACE/2),
# 							wrapf(my_pos.z, -SPACE/2, SPACE/2))
		
# 		particle_vel_x[i] = my_vel.x
# 		particle_vel_y[i] = my_vel.y
# 		particle_vel_z[i] = my_vel.z
# 		particle_pos_x[i] = my_pos.x
# 		particle_pos_y[i] = my_pos.y
# 		particle_pos_z[i] = my_pos.z
		
func _setup_compute_shader() -> void:
	#rd = RenderingServer.create_local_rendering_device()
	var shader_file
	if sph:
		shader_file = load("res://compute_shaders/particle_simulation_sph_emitting.glsl")
	else:
		if gravity_test: 
			if emitting:
				shader_file = load("res://compute_shaders/particle_simulation_gravity_emitting.glsl")
			else:
				shader_file = load("res://compute_shaders/particle_simulation_gravity_fall.glsl")
		else:
			shader_file = load("res://compute_shaders/particle_simulation.glsl")
	var shader_spirv : RDShaderSPIRV = shader_file.get_spirv()
	particle_compute_shader = rd.shader_create_from_spirv(shader_spirv)
	pipeline = rd.compute_pipeline_create(particle_compute_shader)
	
	
	#particle_pos_buffer = _generate_vec3_buffer(particle_pos)
	#particle_pos_buffer = _generate_vec3_buffer_individual(particle_pos_x, particle_pos_y, particle_pos_z)
	#var particle_pos_uniform = _generate_uniform(particle_pos_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 0)
	
	#particle_vel_buffer = _generate_vec3_buffer(particle_vel)
	#var particle_vel_uniform = _generate_uniform(particle_vel_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 1)
	
	particle_alive_buffer = _generate_alive_buffer(particle_alive)
	var particle_alive_uniform = _generate_uniform(particle_alive_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 1)


	#internal_data_buffer = _generate_internal_data_buffer()
	#var internal_data_uniform = _generate_uniform(internal_data_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 4)
	
	params_buffer = _generate_parameter_buffer(0)
	params_uniform = _generate_uniform(params_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 2)
	

	var fmt := RDTextureFormat.new()
	fmt.width = IMAGE_SIZE
	fmt.height = image_blocks*IMAGE_SIZE
	fmt.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	fmt.usage_bits = 	RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | \
						RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | \
						RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	
	var view := RDTextureView.new()
	particle_data_buffer = rd.texture_create(fmt, view, [particle_data.get_data()])
	var particle_data_buffer_uniform = _generate_uniform(particle_data_buffer, RenderingDevice.UNIFORM_TYPE_IMAGE, 3)

	particle_pos_buffer_x = _generate_vec3_buffer_individual(particle_pos_x)
	var particle_pos_uniform_x = _generate_uniform(particle_pos_buffer_x, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 20)
	
	particle_pos_buffer_y = _generate_vec3_buffer_individual(particle_pos_y)
	var particle_pos_uniform_y = _generate_uniform(particle_pos_buffer_y, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 21)
	
	particle_pos_buffer_z = _generate_vec3_buffer_individual(particle_pos_z)
	var particle_pos_uniform_z = _generate_uniform(particle_pos_buffer_z, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 22)
	
	particle_vel_buffer_x = _generate_vec3_buffer_individual(particle_vel_x)
	var particle_vel_uniform_x = _generate_uniform(particle_vel_buffer_x, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 23)
	
	particle_vel_buffer_y = _generate_vec3_buffer_individual(particle_vel_y)
	var particle_vel_uniform_y = _generate_uniform(particle_vel_buffer_y, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 24)
	
	particle_vel_buffer_z = _generate_vec3_buffer_individual(particle_vel_z)
	var particle_vel_uniform_z = _generate_uniform(particle_vel_buffer_z, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 25)
	
	#bindings = [particle_pos_uniform, particle_vel_uniform, params_uniform, particle_data_buffer_uniform, \
	bindings = [particle_alive_uniform, params_uniform, particle_data_buffer_uniform,\
				#particle_pos_uniform, particle_vel_uniform]#, \
				particle_pos_uniform_x, particle_pos_uniform_y, particle_pos_uniform_z, \
				particle_vel_uniform_x, particle_vel_uniform_y, particle_vel_uniform_z]
	
	

func _generate_vec3_buffer(data):
	var data_buffer_bytes := PackedVector3Array(data).to_byte_array()
	var data_buffer = rd.storage_buffer_create(data_buffer_bytes.size(), data_buffer_bytes)
	return data_buffer

	
func _generate_vec3_buffer_individual(data):
	var data_buffer_bytes := PackedFloat32Array(data).to_byte_array()
	#print(data_buffer_bytes)
	#print(data_buffer_bytes.size())
	#print(data_buffer_bytes.hex_encode())
	return rd.storage_buffer_create(data_buffer_bytes.size(), data_buffer_bytes)

func _generate_alive_buffer(data):
	var data_buffer_bytes := PackedInt32Array(data).to_byte_array()
	#print(data_buffer_bytes)
	#print(data_buffer_bytes.size())
	#print(data_buffer_bytes.hex_encode())
	return rd.storage_buffer_create(data_buffer_bytes.size(), data_buffer_bytes)

func _generate_uniform(data_buffer, type, binding):
	var data_uniform = RDUniform.new()
	data_uniform.uniform_type = type
	data_uniform.binding = binding
	data_uniform.add_id(data_buffer)
	return data_uniform
	
func _generate_parameter_buffer(delta):
	var params_buffer_bytes := PackedFloat32Array(
		[NUM_PARTICLES,
		IMAGE_SIZE,
		friend_radius,
		avoid_radius,
		min_vel,
		max_vel,
		alignment_factor,
		cohesion_factor,
		separation_factor,
		SPACE,
		delta,
		active_particles]).to_byte_array()
	return rd.storage_buffer_create(params_buffer_bytes.size(), params_buffer_bytes)
	
#func _generate_internal_data_buffer():
#	var internal_data_buffer_bytes := PackedFloat32Array(
#		[0,
#		0]).to_byte_array()
#	return rd.storage_buffer_create(internal_data_buffer_bytes.size(), internal_data_buffer_bytes)
	

func _update_particle_GPU(delta):
	#if delta == delta:
	#	var test_bytes := rd.buffer_get_data(particle_vel_buffer_y)
	#	var output := test_bytes.to_float32_array()
	#	print(output)
	#	print(" ")
	simulation_time += delta
	if emitting:
		if simulation_time/0.15 >= int(float(active_particles)/9.) and active_particles < NUM_PARTICLES:
			active_particles += 9
		
		if active_particles >= NUM_PARTICLES:
			active_particles = NUM_PARTICLES
	else:
		active_particles = NUM_PARTICLES
	#print(active_particles)
	#else:
	#	active_particles = NUM_PARTICLES
	rd.free_rid(params_buffer)
	params_buffer = _generate_parameter_buffer(delta)
	params_uniform.clear_ids() 
	params_uniform.add_id(params_buffer)
	
	uniform_set = rd.uniform_set_create(bindings, particle_compute_shader, 0)
	
	var compute_list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(compute_list, pipeline)
	rd.compute_list_bind_uniform_set(compute_list, uniform_set, 0)
	rd.compute_list_dispatch(compute_list, int(ceil(NUM_PARTICLES/1024.)), 1, 1)
	rd.compute_list_end()	
	
func _sync_particle_GPU():
	rd.submit()
	rd.sync()
	
func _exit_tree() -> void:
	if SIMULATE_GPU:
		_sync_particle_GPU()
		rd.free_rid(uniform_set)
		rd.free_rid(particle_alive_buffer)
		rd.free_rid(particle_data_buffer)
		rd.free_rid(params_buffer)
		rd.free_rid(particle_pos_buffer_x)
		rd.free_rid(particle_pos_buffer_y)
		rd.free_rid(particle_pos_buffer_z)
		rd.free_rid(particle_vel_buffer_x)
		rd.free_rid(particle_vel_buffer_y)
		rd.free_rid(particle_vel_buffer_z)
		rd.free_rid(pipeline)
		rd.free_rid(particle_compute_shader)
		rd.free()
		queue_free()
	else:
		queue_free()
