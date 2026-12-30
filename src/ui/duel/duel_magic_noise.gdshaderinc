float hash(vec3 p) {
	p = fract(p * vec3(0.1031,0.11369,0.13787));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}
float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f *= f * (3.0 - 2.0*f);
	vec3 x = vec3(1.,0.,0.);
	vec3 y = x.zxy;
	vec3 z = x.yzx;
	return mix(mix(mix(hash(i),hash(i+x),f.x),mix(hash(i+y),hash(i+y+x),f.x),f.y),
		mix(mix(hash(i+z),hash(i+z+x),f.x),mix(hash(i+z+y),hash(i+z+y+x),f.x),f.y),f.z);
}
