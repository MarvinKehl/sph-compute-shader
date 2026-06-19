shader_type particles;

uniform sampler2D particle_data;
uniform float scale = 1.;
uniform vec4 color : source_color;
uniform int color_mode;
uniform sampler2D heading_map;
uniform sampler2D friend_map;
uniform float max_density = 10.;
uniform sampler2D detection_map;
uniform int observed_particle = 0;
uniform uint NUM_ACTIVE_PARTICLES = 0;

void process() {
	ivec2 pos_image_size = textureSize(particle_data, 0);

	//ivec2 texel_pos = ivec2(int(mod(float(INDEX), float(pos_image_size.x))),
	//						int(float(INDEX)/float(pos_image_size.y)));
	ivec2 texel_pos = ivec2((int(INDEX) % int(pos_image_size.x)),
							int(int(INDEX)/int(pos_image_size.x)));

	ivec2 texel_vel = ivec2((int(INDEX) % int(pos_image_size.x)),
							(pos_image_size.x+(int(INDEX)/int(pos_image_size.x))));

	//ivec2 texel_pos = ivec2(int(float(INDEX)/float(pos_image_size.x)),
	//						int(mod(float(INDEX), float(pos_image_size.x))));

	vec4 particle_pos_pressure = texelFetch(particle_data, texel_pos, 0);
	vec4 particle_vel_active = texelFetch(particle_data, texel_vel, 0);

	TRANSFORM[3].xyz = vec3(particle_pos_pressure.x, particle_pos_pressure.y, particle_pos_pressure.z);
	//COLOR.a = particle_vel_active.a;

	if(INDEX < NUM_ACTIVE_PARTICLES){
		COLOR.a = particle_vel_active.a;
		switch(color_mode)
		{	case 0:
				COLOR.rgb = color.rgb;
				break;
			case 1:
				COLOR.rgb = vec3(particle_vel_active.a);
				break;
			case 2:
				COLOR.rgb = texture(friend_map, vec2(0,clamp(particle_pos_pressure.a / float(max_density), 0.01, 0.999))).rgb;
				break;
			case 3:
				COLOR.rgb = texture(friend_map, vec2(0,clamp(particle_pos_pressure.a / float(max_density), 0.01, 0.99))).rgb;
				if(int(INDEX) == observed_particle){
					COLOR.a = 1.;
				} else{
					COLOR.a = 0.05;
				}
				//COLOR.a = 0.0;
				break;
			default:
				break;
		}
	} else{
		COLOR.rgb = texture(friend_map, vec2(0,clamp(particle_pos_pressure.a / float(max_density), 0.01, 0.99))).rgb;
		COLOR.a = 0.2;

	}

}