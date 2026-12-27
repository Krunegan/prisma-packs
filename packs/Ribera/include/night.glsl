// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
const vec3 MOONLIGHT = vec3(0.40, 0.60, 1.0) * 0.012;

float nightNow(float sunY) { return smoothstep(-0.03, -0.19, sunY); }

vec3 nightSky(vec3 d, vec3 moon, float night)
{
	float up = max(d.y, 0.0), c = max(dot(d, moon), 0.0);
	vec3 dark = mix(vec3(0.13, 0.36, 1.0) * 0.00140, vec3(0.025, 0.105, 0.52) * 0.00140, pow(up, 0.55));
	dark += MOONLIGHT * (0.035 * c * c * c + 0.12 * pow(c, 40.0));
	return dark * night;
}
