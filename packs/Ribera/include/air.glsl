// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// The atmosphere: lengths in km
const float GROUND = 6360.0;
const vec3 RAYLEIGH = vec3(5.8, 13.5, 33.1) * 1e-3;
const vec3 OZONE = vec3(0.65, 1.88, 0.085) * 1e-3;
const vec3 SUNLIGHT = vec3(1.0, 0.97, 0.92) * 3.14159;

float chapman(float x, float mu)
{
	float c = sqrt(1.5707963 * x);
	float up = c / ((c - 1.0) * abs(mu) + 1.0);
	if (mu >= 0.0)
		return up;
	float x0 = sqrt(1.0 - mu * mu) * x;
	return 2.0 * sqrt(1.5707963 * x0) * exp(min(x - x0, 40.0)) - up;
}

vec3 lightThrough(float h, float mu, float dust)
{
	float r = 8.0 * exp(-h / 8.0) * chapman((GROUND + h) / 8.0, mu);
	float m = 1.2 * exp(-h / 1.2) * chapman((GROUND + h) / 1.2, mu);
	return exp(-min(RAYLEIGH * r + dust * m + OZONE * r * 1.7, vec3(40.0)));
}

vec3 clearSky(vec3 d, vec3 sun, float dust)
{
	if (sun.y < -0.30)
		return vec3(0.0);
	float mu = max(d.y, 0.012);
	float far = sqrt(GROUND * GROUND * mu * mu + 2.0 * GROUND * 70.0 + 4900.0) - GROUND * mu;
	float c = dot(d, sun);
	float pr = 0.0596831 * (1.0 + c * c);
	const float g = 0.76;
	float pm = 0.1193662 * (1.0 - g * g) * (1.0 + c * c) / ((2.0 + g * g) * pow(1.0 + g * g - 2.0 * g * c, 1.5));
	vec3 light = vec3(0.0), gone = vec3(0.0);
	float before = 0.0;
	for (int i = 1; i <= 10; i++) {
		float t = float(i) / 10.0;
		t = far * t * t * t;
		float s = (t + before) * 0.5, step_ = t - before;
		before = t;
		float h = max(sqrt(GROUND * GROUND + s * s + 2.0 * GROUND * mu * s) - GROUND, 0.0);
		vec2 there = vec2(exp(-h / 8.0), exp(-h / 1.2)) * step_;
		vec3 loss = RAYLEIGH * there.x + dust * there.y + OZONE * there.x;
		vec3 seen = exp(-gone - loss * 0.5);
		float mus = (sun.y * (GROUND + h) + c * s - 0.0) / (GROUND + h);
		mus = mix(sun.y, mus, 0.5);
		vec3 lit = lightThrough(h, mus, dust);
		light += seen * (lit * (RAYLEIGH * there.x * pr + dust * there.y * pm)
			+ (0.10 * sqrt(lit) * smoothstep(-0.12, 0.25, sun.y)) * (RAYLEIGH * there.x + dust * there.y));
		gone += loss;
	}
	return light * SUNLIGHT;
}
