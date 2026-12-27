// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// skyMap holds the sky seen from below: the zenith in the middle, the horizon
// in a circle, and a little under it
const float DOME = 0.90;
vec2 domeAt(vec3 d) { return d.xz / (1.0 + max(d.y, -0.09)) * DOME * 0.5 + 0.5; }
vec3 domeWay(vec2 uv)
{
	vec2 p = (uv * 2.0 - 1.0) / DOME;
	float r = dot(p, p);
	return vec3(2.0 * p.x, 1.0 - r, 2.0 * p.y) / (1.0 + r);
}
// Under the horizon, its colour: the glow by the sun stays up there, or it would run
// down to the feet in a strip. shut: 1 without that glow at all
vec3 domeLow(vec3 d, float lowest, float shut)
{
	if (d.y >= lowest && shut <= 0.0)
		return d;
	vec2 axis = normalize(prisma.sunDirection.xz + 1e-4);
	float turn = mix(acos(clamp(dot(normalize(d.xz + 1e-5), axis), -1.0, 1.0)), 1.5707963, 1.0 - smoothstep(-0.4, 0.0, d.y));
	turn = max(turn, shut * 1.5707963);
	float y = max(d.y, lowest);
	return vec3((axis * cos(turn) + vec2(-axis.y, axis.x) * sin(turn)) * sqrt(1.0 - y * y), y).xzy;
}
vec4 domeSee(vec3 d, float level) { return textureLod(skyMap, domeAt(d), level); }
