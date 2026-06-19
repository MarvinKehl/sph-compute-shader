#[compute]
#version 450

layout(local_size_x = 1024, local_size_y = 1, local_size_z = 1) in;

#include "SPH_shared_data.glsl"

void main()
{	
	vec3 a = vec3(0., 0., 0.);
	vec3 g = vec3(0.,params.gravity, 0.);
	int my_index = int(gl_GlobalInvocationID.x);
	vec3 my_pos = vec3(particle_pos_x.data[my_index],particle_pos_y.data[my_index],particle_pos_z.data[my_index]);
	vec3 my_vel = vec3(particle_vel_x.data[my_index],particle_vel_y.data[my_index],particle_vel_z.data[my_index]);
	float half_time_step = variables.delta_time/2.;
	vec3 my_predicted_pos = my_pos+(my_vel+vec3(0.,params.gravity, 0.)*half_time_step)*half_time_step;

	//if(my_index >= int(variables.active_particles) || my_index >= int(params.num_particles)) return;
	if(my_index >= int(variables.active_particles)) return;

	for(int i = 0; i < int(variables.active_particles); i++)
	{
		if(i != my_index)
		{
			vec3 other_pos = vec3(particle_pos_x.data[i],particle_pos_y.data[i],particle_pos_z.data[i]);
			
			vec3 other_vel = vec3(particle_vel_x.data[i],particle_vel_y.data[i],particle_vel_z.data[i]);
			vec3 other_predicted_pos = other_pos+(other_vel+vec3(0.,params.gravity, 0.)*half_time_step)*half_time_step;
			float r = distance(my_predicted_pos, other_predicted_pos);
			vec3 r_n = vec3(0., 1., 0.);
			//vec3 diff = other_pos-my_pos;
			//float r = distance(my_pos, other_pos);

			//if(r > 0 && r < params.h)
			if(r < params.h)
			{	
				///// Pressure based acceleration //////
				
				
				if(r>0)
				{
					r_n = (other_predicted_pos-my_predicted_pos)/r;
				}
				

				//float W = params.spikykernelpow3*pow(params.h-r,2);
				//a += (pressure.data[my_index]+pressure.data[i]) \
				//		/(2.*density.data[my_index]*density.data[i]) \
				//		* W * r_n;
				
				if (density.data[i] != 0.) 
				{	
					float W = params.derivativespikypow2 * (params.h - r);
					a += (pressure.data[my_index]+pressure.data[i]) \
							/(2.*density.data[i]) \
							* W * r_n;

					float near_W = params.derivativespikypow3 * (params.h - r) * (params.h - r);
					a += (near_pressure.data[my_index]+near_pressure.data[i]) \
					 		/(2.*near_density.data[i]) \
					 		* near_W * r_n; 
				}


				/// Viscosity-based acceleration ////
				vec3 other_vel = vec3(particle_vel_x.data[i],particle_vel_y.data[i],particle_vel_z.data[i]);
				
				//float W_v = -pow(r,3)/(2*params.h3) + pow(r,2)/params.h2 + params.h/(2*r) - 1.;
				//float W_v = params.h-r;
				
				float v = params.h2 - r * r;
				float W_v = params.smoothingkernelpoly6 * v * v * v;
				
				a += (other_vel-my_vel)*W_v*params.viscosity *r_n;
				
				//a += params.viscosity*((my_vel-other_vel)/density.data[i])*(W_v)*r_n;
			}
		}
	}
	
	//my_vel += variables.delta_time * a;// (g+a);
	my_vel += variables.delta_time * (a+g);
	my_pos += variables.delta_time * my_vel;

 	
	float radius = params.r;
	float factor = params.wall_damping;
	if(my_pos.x <= -params.space/2+radius){
		my_vel.x *= -factor ;
		my_pos.x = -params.space/2+radius;
		}
 	if(my_pos.x >= params.space/2-radius){
		my_vel.x *= -factor ;
		my_pos.x = params.space/2-radius;
		}
 	//if(my_pos.y < -params.space/2+radius){my_pos.y = -params.space/2+radius;}
	if(my_pos.y <= -params.space/2+radius){
		my_vel.y *= -factor;//-0.2;
		//my_vel.x *= factor ;
		//my_vel.z *= factor ;
		my_pos.y = -params.space/2+radius;
		}
 	if(my_pos.y >= params.space/2-radius){
		my_vel.y *= -factor ; //0.8;
		my_pos.y = params.space/2-radius;
		}
 	if(my_pos.z <= -params.space/2+radius){
		my_vel.z *= -factor ;
		my_pos.z = -params.space/2+radius;
		}
 	if(my_pos.z >= params.space/2-radius){
		my_vel.z *= -factor ;
		my_pos.z = params.space/2-radius;
		}
	

 	particle_pos_x.data[my_index] = my_pos.x;
 	particle_pos_y.data[my_index] = my_pos.y;
 	particle_pos_z.data[my_index] = my_pos.z;
 	particle_vel_x.data[my_index] = my_vel.x;
 	particle_vel_y.data[my_index] = my_vel.y;
 	particle_vel_z.data[my_index] = my_vel.z;
	alive.data[my_index] = 1;

 	ivec2 pixel_pos = ivec2(my_index % int(params.image_size), int(my_index/int(params.image_size)));
 	ivec2 pixel_vel = ivec2(my_index % int(params.image_size), int((my_index)/int(params.image_size))+int(params.image_size));

 	imageStore(particle_data, pixel_pos, vec4(particle_pos_x.data[my_index], particle_pos_y.data[my_index], particle_pos_z.data[my_index], density.data[my_index]));//10*length(new_vel)));
 	imageStore(particle_data, pixel_vel, vec4(my_vel.x, my_vel.y, my_vel.z, alive.data[my_index]));
	
	//if (my_index == 3){
	//	imageStore(particle_data, ivec2(my_index % int(params.image_size), int(my_index/int(params.image_size))), vec4(1.0,1.0, 1., 1.));
	//}else{
	//	imageStore(particle_data, pixel_pos, vec4(my_index*0.1, my_index*0.1, 0., 1.));
	//}
}