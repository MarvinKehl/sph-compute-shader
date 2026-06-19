layout(rgba16f, binding = 0) uniform image2D particle_data;

layout(set = 0, binding = 1, std430) restrict buffer Params{
	float num_particles;
	float image_size;
	float space;
	float gravity;
	float viscosity;
	float h;
	float h2;
	float h3;
	float smoothingkernelpoly6;
	float spikykernelpow2;
	float spikykernelpow3;
	float derivativespikypow2;
	float derivativespikypow3;
	float K;
	float density_0;
	float m;
	float r;
	float wall_damping;
} params;

layout(set = 0, binding = 2, std430) restrict buffer Variables{
	float delta_time;
	float active_particles;
} variables;

layout(set = 0, binding = 3, std430) restrict buffer Alive{
 	int data[];
} alive;

layout(set = 0, binding = 4, std430) restrict buffer Density{
 	float data[];
} density;

layout(set = 0, binding = 5, std430) restrict buffer Pressure{
 	float data[];
} pressure;

layout(set = 0, binding = 6, std430) restrict buffer Near_Density{
 	float data[];
} near_density;

layout(set = 0, binding = 7, std430) restrict buffer Near_Pressure{
 	float data[];
} near_pressure;

layout(set = 0, binding = 20, std430) restrict buffer Position_x{
 	float data[];
} particle_pos_x;

layout(set = 0, binding = 21, std430) restrict buffer Position_y{
 	float data[];
} particle_pos_y;

layout(set = 0, binding = 22, std430) restrict buffer Position_z{
 	float data[];
} particle_pos_z;

layout(set = 0, binding = 23, std430) restrict buffer Velocity_x{
 	float data[];
} particle_vel_x;

layout(set = 0, binding = 24, std430) restrict buffer Velocity_y{
 	float data[];
} particle_vel_y;

layout(set = 0, binding = 25, std430) restrict buffer Velocity_z{
 	float data[];
} particle_vel_z;
