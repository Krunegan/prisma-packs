// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// The buffer cloudMap (02_clouds.comp): the clouds in each direction, light and
// how much they hide. Three skies: two whole ones, and the next, of which each
// frame does a 64th. One turns into the other, so nobody sees it being made
#ifndef LITE_CLOUDMAP
#define LITE_CLOUDMAP
#include "maps.glsl"

const int CLOUD_SIDE = 768, CLOUD_TURN = 64;
const float CLOUD_LOW = 190.0, CLOUD_THICK = 160.0, CLOUD_MIDDLE = 235.0;
const float CLOUD_SCALE = 1.0 / 3.0;

vec2 cloudPlace(vec3 dir) { return dir.xz / (1.0 + max(dir.y, 0.0)) * 0.5 + 0.5; }

vec3 cloudDirection(vec2 at)
{
	vec2 p = at * 2.0 - 1.0;
	float r = dot(p, p);
	return vec3(2.0 * p.x, max(1.0 - r, 0.0), 2.0 * p.y) / (1.0 + r);
}

// The eye among the clouds, wind and all. It never gets up to them
vec3 cloudEye()
{
	vec4 c = stateAt(CLOUD);
	vec2 wind = c.rg * 256.0 + c.ba / 8.0 + stateAt(REST).rg;
	vec3 eye = prisma.cameraPosition * CLOUD_SCALE;
	return vec3(eye.x + wind.x, clamp(eye.y, -100.0, CLOUD_LOW - 40.0), eye.z + wind.y);
}

vec3 cloudAnchor(int sky)
{
	vec4 at = stateAt(ANCHOR + sky);
	return vec3(at.r * 64.0 + at.g, stateAt(HEIGHTS)[sky], at.b * 64.0 + at.a);
}

vec4 cloudsIn(int sky, vec3 dir, vec3 eye)
{
	vec3 from = cloudAnchor(sky);
	vec3 to = eye + dir * ((CLOUD_MIDDLE - eye.y) / max(dir.y, 0.01)) - from;
	vec2 at = clamp(cloudPlace(normalize(to)), 1.0 / float(CLOUD_SIDE), 1.0 - 1.0 / float(CLOUD_SIDE));
	return textureLod(cloudMap, vec2(at.x, (at.y + float(sky)) / 3.0), 0.0);
}

vec4 cloudsTowards(vec3 dir)
{
	if (!options.clouds && options.northern_lights <= 0.0 || dir.y <= 0.0)
		return vec4(0.0);
	int turn = prisma.frameCounter / CLOUD_TURN;
	vec3 eye = cloudEye();
	vec4 c = mix(cloudsIn((turn + 1) % 3, dir, eye), cloudsIn((turn + 2) % 3, dir, eye),
		float(prisma.frameCounter % CLOUD_TURN) / float(CLOUD_TURN));
	// Firmer edges than the map's texels give
	float whole = mix(c.a, smoothstep(0.1, 0.9, c.a), 0.8 * smoothstep(0.06, 0.3, dir.y));
	return vec4(c.rgb * (whole / max(c.a, 1e-3)), whole);
}
#endif
