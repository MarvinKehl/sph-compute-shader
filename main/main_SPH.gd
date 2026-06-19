extends Node

var NUM_PARTICLES : int = 29791#9261#int(pow(27,2))#16129#int(pow(10,2))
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
var particle_pressure = []
var particle_density = []
var particle_near_pressure = []
var particle_near_density = []

var output_data_value = 8 #number of output values needed for the result
var emitting = true
var sph = true

var IMAGE_SIZE = int(ceil(sqrt(NUM_PARTICLES)))
var image_blocks = int(ceil(output_data_value/4.))

var particle_data : Image
var particle_data_texture : ImageTexture
var velocity_data : Image
var velocity_data_texture : ImageTexture

@export_category("Particle Settings")
var h : float = 0.8 #smoothing_radius_parameter
var r : float = 0.2 #Radius of the particles
var K : float = 63.0 #Pressure_constant_parameter
var density_0 : float = 1000. #reference_density_parameter
var m : float = density_0*(2*r)*(2*r)*(2*r) #particle_mass 
var SmoothingKernelPoly6 : float = 315./(64.*PI*pow(h,9))
var SpikyKernelPow2 : float = 15./(2.*PI*pow(h,5))
var SpikyKernelPow3 : float = 15./(PI*pow(h,6))
var DerivativeSpikyPow2 : float = -15./(PI*pow(h,5))
var DerivativeSpikyPow3 : float = -45./(PI*pow(h,6))

var grid = 2*r 
var wall_damping = 0.2
var start_pressure = 30
var spawn_time = 0.04

var gravity = -9.81
var viscosity = 0.018

var fixed_delta : float = 1/60.
var TIME = 0

@export var particle : Node

#@export_range(0, 50) var friend_radius = 10.0
#@export_range(0, 50) var avoid_radius = 5.0
#@export_range(0, 100) var min_vel = 10.0
#@export_range(0, 100) var max_vel = 15.0
#@export_range(0, 100) var alignment_factor = 10.0
#@export_range(0, 100) var cohesion_factor = 1.5
#@export_range(0, 100) var separation_factor = 2.0

@export_category("Rendering")
enum ParticleColorMode {SOLID, VELOCITY, DENSITY, FOLLOWPARTICLE}

@export var particle_color = Color(Color.WHITE):
	set(new_color):
		particle_color = new_color
		if is_inside_tree():
			particle.process_material.set_shader_parameter("color", particle_color)

@export_range(.1, 1.0) var particle_scale = .5:
	set(new_scale):
		particle_scale = new_scale
		if is_inside_tree():
			particle.process_material.set_shader_parameter("scale", particle_scale)
			
@export var particle_color_mode : ParticleColorMode:
	set(new_color_mode):
		particle_color_mode = new_color_mode
		if is_inside_tree():
			print(particle_color_mode)
			particle.process_material.set_shader_parameter("color_mode", particle_color_mode)

@export var particle_max_density = 1000.:
	set(new_max_density):
		particle_max_density = new_max_density
		if is_inside_tree():
			particle.process_material.set_shader_parameter("max_density", particle_max_density)

@export var observed_particle : int = 0:
	set(new_observed_particle):
		observed_particle = new_observed_particle
		if is_inside_tree():
			particle.process_material.set_shader_parameter("observed_particle", observed_particle)


@export var active_particles = 0
	#set(new_active_particles):
	#	active_particles = new_active_particles
	#	if is_inside_tree():
	#		particle.process_material.set_shader_parameter("active_particles", 100)
			

#GPU Variables
var rd:= RenderingServer.create_local_rendering_device()

var SPH_alive_shader: RID
var SPH_alive_pipeline: RID
var SPH_density_evaluation_shader: RID
var SPH_density_evaluation_pipeline: RID
var SPH_force_computation_shader: RID
var SPH_force_computation_pipeline: RID

var bindings: Array
var uniform_set_density: RID
var uniform_set_force: RID
var uniform_set: RID

var particle_data_output_buffer: RID
var params_buffer: RID
var variables_buffer :RID
var particle_alive_buffer: RID
var particle_density_buffer: RID
var particle_pressure_buffer: RID
var particle_near_density_buffer: RID
var particle_near_pressure_buffer: RID
var particle_pos_x_buffer: RID
var particle_pos_y_buffer: RID
var particle_pos_z_buffer: RID
var particle_vel_x_buffer: RID
var particle_vel_y_buffer: RID
var particle_vel_z_buffer: RID

var DEBUG = false
var time = 0
var time_step: float = 1./60.
var min_time_step: float = 1./60.
var max_time = 5
var sum_frames_per_second = 0
var frame_count = 0

func _ready() -> void:
	#print(IMAGE_SIZE)
	#print(image_blocks)

	particle_data = Image.create(IMAGE_SIZE, image_blocks*IMAGE_SIZE, false, Image.FORMAT_RGBAH)
	particle_data_texture = ImageTexture.create_from_image(particle_data)

	particle_color = particle_color
	particle_scale = particle_scale

	for i in range(0,NUM_PARTICLES):
		particle_friends.append(1)
	
	_generate_particles()

	if particle.name == "particle_billboard":
		particle.draw_pass_1.size = Vector2(2*r,2*r)
	if particle.name == "particle_sphere":
		particle.draw_pass_1.radius = r
		particle.draw_pass_1.height = 2*r
	particle.amount = NUM_PARTICLES
	particle.process_material.set_shader_parameter("particle_data", particle_data_texture)
	particle.process_material.set_shader_parameter("color_mode", particle_color_mode)
	particle.process_material.set_shader_parameter("max_density", particle_max_density)
	particle.process_material.set_shader_parameter("observed_particle", int(NUM_PARTICLES/2.))
	particle.visible = true
	$space.scale = Vector3(SPACE, SPACE, SPACE)
	$UI/VBoxContainer/pos.custom_minimum_size = Vector2(250, image_blocks*250) 
	$UI/VBoxContainer/pos.texture = particle_data_texture
	_setup_compute_shader()

func _process(delta):
	get_window().title = "Particles: " + str(active_particles) + "/" +str(NUM_PARTICLES) + " / FPS: " + str(Engine.get_frames_per_second())

	_execute_compute_shader()

	_update_data_texture()

	_update_variables(delta)


func _generate_particles():
	var x = 0
	var y = 0
	var z = 0
	#var phi = PI/8
	for i in NUM_PARTICLES:
		if sph:
			if emitting:
				#particle_pos.append(Vector3(randf_range(-.5, .5)*SPACE, randf_range(-.5, .5)*SPACE, randf_range(-.5, .5)*SPACE))
				#particle_vel.append(Vector3(0., 0., 0.))
				z = i%5
				y = int(i/5.)%5
				#x = int(i/25)
				#y = int(int(i/3)/3)
				#var radius = 0.5
				#print( x, y, z)

				#print(str(x)+ ", " +  str(y)+", " + str(z))

			#	particle_pos_x.append(SPACE*0.4)
			#	particle_pos_y.append(z*2*radius+SPACE/4.)
			#	particle_pos_z.append(y*2*radius)

				particle_pos_x.append(SPACE*0.4)
				#particle_pos_x.append(x*2*radius)
				particle_pos_y.append(y*grid+SPACE/4.)#+SPACE/4.)
				particle_pos_z.append(z*grid)
				#print(x*2*radius)

				#print(Vector3(x*2*radius, y*2*radius, z*2*radius))

				#particle_pos_x.append(0.)
				#particle_pos_y.append(i*1.5)
				#particle_pos_z.append(0.)
				#print(particle_pos_y)

				#particle_pos_x.append(sin(i*phi)*4*radius)
				#particle_pos_y.append(SPACE*0.45)
				#particle_pos_z.append(cos(i*phi)*4*radius)
				particle_vel_x.append(-start_pressure)
				particle_vel_y.append(0.0)
				particle_vel_z.append(0.0)
				particle_alive.append(0)
				#particle_pressure.append(K*p_0)
				#particle_density.append(p_0)

			else:
				#r = pow((m/p_0),1./3.)
				#grid = 5*r
				var particles_per_line = int(ceil(pow(NUM_PARTICLES,1/3.)))
				print(particles_per_line)
				#print("radius:")
				#print( r)
				#print(" ")
				
				z = i%particles_per_line
				x = int(float(i)/particles_per_line)%particles_per_line
				y = int(float(i)/(pow(particles_per_line,2)))
				
				particle_pos_x.append(x*grid-((particles_per_line-1)/2.*grid))
				particle_pos_y.append(y*grid-((particles_per_line-1)/2.*grid))
				particle_pos_z.append(z*grid-((particles_per_line-1)/2.*grid))

				#particle_pos_x.append(randf_range(-.4, .4)*SPACE)
				#particle_pos_y.append(randf_range(-.4, .4)*SPACE)
				#particle_pos_z.append(randf_range(-.4, .4)*SPACE)
				particle_vel_x.append(0.)
				particle_vel_y.append(0.)
				particle_vel_z.append(0.)
				particle_alive.append(1)
				active_particles = NUM_PARTICLES

			particle_pressure.append(0)
			particle_density.append(density_0)
			particle_near_pressure.append(0)
			particle_near_density.append(0)


func _update_data_texture(): 
	var particle_data_image_data := rd.texture_get_data(particle_data_output_buffer, 0)
	particle_data.set_data(IMAGE_SIZE, image_blocks*IMAGE_SIZE, false, Image.FORMAT_RGBAH, particle_data_image_data)
	particle_data_texture.update(particle_data)
		
func _setup_compute_shader() -> void:
	var shader_file = load("res://compute_shaders/SPH/SPH_density_evaluation.glsl")
	var shader_spirv : RDShaderSPIRV = shader_file.get_spirv()
	SPH_density_evaluation_shader = rd.shader_create_from_spirv(shader_spirv)
	SPH_density_evaluation_pipeline = rd.compute_pipeline_create(SPH_density_evaluation_shader)

	shader_file = load("res://compute_shaders/SPH/SPH_acceleration_computation.glsl")
	shader_spirv = shader_file.get_spirv()
	SPH_force_computation_shader = rd.shader_create_from_spirv(shader_spirv)
	SPH_force_computation_pipeline = rd.compute_pipeline_create(SPH_force_computation_shader)

	var fmt := RDTextureFormat.new()
	fmt.width = IMAGE_SIZE
	fmt.height = image_blocks*IMAGE_SIZE
	fmt.format = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
	fmt.usage_bits = 	RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | \
						RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | \
						RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT

	var view := RDTextureView.new()
	particle_data_output_buffer = rd.texture_create(fmt, view, [particle_data.get_data()])
	var particle_data_buffer_uniform = _generate_uniform(particle_data_output_buffer, RenderingDevice.UNIFORM_TYPE_IMAGE, 0)

	params_buffer = _generate_parameter_buffer()
	var params_uniform = _generate_uniform(params_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 1)
	
	var variables_buffer_bytes = _generate_variables_buffer(0)
	variables_buffer = rd.storage_buffer_create(variables_buffer_bytes.size(), variables_buffer_bytes)
	var variables_uniform = _generate_uniform(variables_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 2)

	particle_alive_buffer = _generate_int_buffer(particle_alive)
	var particle_alive_uniform = _generate_uniform(particle_alive_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 3)

	particle_density_buffer = _generate_float_buffer(particle_density)
	var particle_density_uniform = _generate_uniform(particle_density_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 4)

	particle_pressure_buffer = _generate_float_buffer(particle_pressure)
	var particle_pressure_uniform = _generate_uniform(particle_pressure_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 5)

	particle_near_density_buffer = _generate_float_buffer(particle_near_density)
	var particle_near_density_uniform = _generate_uniform(particle_near_density_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 6)

	particle_near_pressure_buffer = _generate_float_buffer(particle_near_pressure)
	var particle_near_pressure_uniform = _generate_uniform(particle_near_pressure_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 7)

	particle_pos_x_buffer = _generate_float_buffer(particle_pos_x)
	var particle_pos_x_uniform = _generate_uniform(particle_pos_x_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 20)
	
	particle_pos_y_buffer = _generate_float_buffer(particle_pos_y)
	var particle_pos_y_uniform = _generate_uniform(particle_pos_y_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 21)
	
	particle_pos_z_buffer = _generate_float_buffer(particle_pos_z)
	var particle_pos_z_uniform = _generate_uniform(particle_pos_z_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 22)
	
	particle_vel_x_buffer = _generate_float_buffer(particle_vel_x)
	var particle_vel_x_uniform = _generate_uniform(particle_vel_x_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 23)
	
	particle_vel_y_buffer = _generate_float_buffer(particle_vel_y)
	var particle_vel_y_uniform = _generate_uniform(particle_vel_y_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 24)
	
	particle_vel_z_buffer = _generate_float_buffer(particle_vel_z)
	var particle_vel_z_uniform = _generate_uniform(particle_vel_z_buffer, RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER, 25)
	
	bindings = [particle_data_buffer_uniform, \
				params_uniform, \
				variables_uniform, \
				particle_alive_uniform, \
				particle_pressure_uniform, \
				particle_density_uniform, \
				particle_near_pressure_uniform, \
				particle_near_density_uniform, \
				particle_pos_x_uniform, \
				particle_pos_y_uniform, \
				particle_pos_z_uniform, \
				particle_vel_x_uniform, \
				particle_vel_y_uniform, \
				particle_vel_z_uniform]
	
	#uniform_set_density = rd.uniform_set_create(bindings, SPH_density_evaluation_shader, 0)
	#uniform_set_force = rd.uniform_set_create(bindings, SPH_force_computation_shader, 0)
	uniform_set = rd.uniform_set_create(bindings, SPH_force_computation_shader, 0)

func _generate_float_buffer(data):
	var data_buffer_bytes := PackedFloat32Array(data).to_byte_array()
	#print(data_buffer_bytes)
	#print(data_buffer_bytes.size())
	#print(data_buffer_bytes.hex_encode())
	return rd.storage_buffer_create(data_buffer_bytes.size(), data_buffer_bytes)

func _generate_int_buffer(data):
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
	
func _generate_parameter_buffer():
	print(SmoothingKernelPoly6)
	print(pow(h,2))
	print(SpikyKernelPow3)
	print(m)
	var params_buffer_bytes := PackedFloat32Array(
		[NUM_PARTICLES,
		IMAGE_SIZE,
		SPACE,
		gravity,
		viscosity,
		h,
		h*h,
		h*h*h,
		SmoothingKernelPoly6,
		SpikyKernelPow2,
		SpikyKernelPow3,
		DerivativeSpikyPow2,
		DerivativeSpikyPow3,
		K,
		density_0,
		m,
		r,
		wall_damping]).to_byte_array() 
	return rd.storage_buffer_create(params_buffer_bytes.size(), params_buffer_bytes)

func _generate_variables_buffer(delta):
	time_step = min_time_step
	if delta < min_time_step:
		time_step = delta
	var variables_buffer_bytes := PackedFloat32Array(
		[time_step,
		active_particles]).to_byte_array()
	return variables_buffer_bytes#rd.storage_buffer_create(variables_buffer_bytes.size(), variables_buffer_bytes)
	
func _update_variables(delta):
	var test_bytes := rd.buffer_get_data(particle_pressure_buffer)
	var output := test_bytes.to_float32_array()
	#print(output[observed_particle])
	#print(output)
	#print(" ")

	
	TIME += time_step
	if TIME/spawn_time >= int(float(active_particles)/25.) and active_particles < NUM_PARTICLES:
		active_particles = min(NUM_PARTICLES, active_particles+25)
	var variables_buffer_bytes = _generate_variables_buffer(delta)

	rd.buffer_update(variables_buffer, 0, variables_buffer_bytes.size(), variables_buffer_bytes)


func _run_compute_shader(pipeline, u_set):
	var compute_list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(compute_list, pipeline)
	rd.compute_list_bind_uniform_set(compute_list, u_set, 0)
	rd.compute_list_dispatch(compute_list, ceil(NUM_PARTICLES/1024.), 1, 1)
	rd.compute_list_end()
	rd.submit()
	rd.sync()


func _execute_compute_shader():
	_run_compute_shader(SPH_density_evaluation_pipeline, uniform_set)
	_run_compute_shader(SPH_force_computation_pipeline, uniform_set)
	
func _exit_tree() -> void:
	_execute_compute_shader()
	#rd.free_rid(uniform_set_density)
	#rd.free_rid(uniform_set_force)
	rd.free_rid(uniform_set)
	rd.free_rid(particle_data_output_buffer)
	rd.free_rid(params_buffer)
	rd.free_rid(variables_buffer)
	rd.free_rid(particle_alive_buffer)
	rd.free_rid(particle_pressure_buffer)
	rd.free_rid(particle_density_buffer)
	rd.free_rid(particle_near_pressure_buffer)
	rd.free_rid(particle_near_density_buffer)
	rd.free_rid(particle_pos_x_buffer)
	rd.free_rid(particle_pos_y_buffer)
	rd.free_rid(particle_pos_z_buffer)
	rd.free_rid(particle_vel_x_buffer)
	rd.free_rid(particle_vel_y_buffer)
	rd.free_rid(particle_vel_z_buffer)
	rd.free_rid(SPH_density_evaluation_pipeline)
	rd.free_rid(SPH_force_computation_pipeline)
	rd.free_rid(SPH_density_evaluation_shader)
	rd.free_rid(SPH_force_computation_shader)
	rd.free()
	queue_free()
