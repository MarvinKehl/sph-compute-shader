#[compute]
#version 450

layout(local_size_x = 1024, local_size_y = 1, local_size_z = 1) in;

#include "SPH_shared_data.glsl"

void main()
{	
	//params.TIME = params.TIME+1./60.;
	float dens= 0.;
	float near_dens = 0.;
	//float r = 0;
	float r = 0;
	float half_time_step = variables.delta_time/2.;
	int my_index = int(gl_GlobalInvocationID.x);
	vec3 my_pos = vec3(particle_pos_x.data[my_index],particle_pos_y.data[my_index],particle_pos_z.data[my_index]);
	vec3 my_vel = vec3(particle_vel_x.data[my_index],particle_vel_y.data[my_index],particle_vel_z.data[my_index]);

	vec3 my_predicted_pos = my_pos+(my_vel+vec3(0.,params.gravity, 0.)*half_time_step)*half_time_step;

	//if(my_index >= int(variables.active_particles) || my_index >= int(params.num_particles)) return;
	if(my_index >= int(variables.active_particles)) return;

	for(int i = 0; i < int(variables.active_particles); i++)
	{
		///// Pressure Calculation //////
	 	// if(i != my_index)
	 	// {
		// 	vec3 other_pos = vec3(particle_pos_x.data[i],particle_pos_y.data[i],particle_pos_z.data[i]);
	 	// 	r = distance(my_pos, other_pos);
		// 	//vec3 r = other_pos-my_pos;
		// 	//r2 = pow(r,2);
		// 	//r2 = dot(r,r);
		// }else
		// {
		// 	r = 0;
		// }

		vec3 other_pos = vec3(particle_pos_x.data[i],particle_pos_y.data[i],particle_pos_z.data[i]);
		vec3 other_vel = vec3(particle_vel_x.data[i],particle_vel_y.data[i],particle_vel_z.data[i]);
		vec3 other_predicted_pos = other_pos+(other_vel+vec3(0.,params.gravity, 0.)*half_time_step)*half_time_step;
	 	r = distance(my_predicted_pos, other_predicted_pos);
		
		if(r < params.h)
		{
			//float v2 = params.h2-r*r;
			//float W = params.smoothingkernelpoly6*v2*v2*v2;
			float v = params.h-r;
			float W = params.spikykernelpow2*(v*v);
			dens +=  params.m * W;

			float near_W = params.spikykernelpow3*(v*v*v);
			near_dens +=  params.m * near_W;

		}
	}
	
	//density = max(dens, params.density_0);
	//p = max(p, 0.99*params.p_0);

	density.data[my_index] = dens;
	near_density.data[my_index] = near_dens;
	pressure.data[my_index] = params.K*(dens-params.density_0);
	near_pressure.data[my_index] = params.K*(near_dens-params.density_0);
}