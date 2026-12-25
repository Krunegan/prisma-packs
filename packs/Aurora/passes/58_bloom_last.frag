// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// Bloom: enlarge the last level, which is in `maps`, onto bloom4, as
// prismaBloomUp() does with a buffer (<prisma/bloom.glsl>)
#prisma target bloom4
#include "maps.glsl"

vec3 last(vec2 texel)
{
	vec2 size = vec2(bloomTexels());
	return texture(maps, (vec2(BLOOM_AT) + clamp(texel, vec2(0.5), size - 0.5)) / MAPS_SIZE).rgb;
}

void main()
{
	vec2 at = texcoord * vec2(bloomTexels());
	vec3 up = vec3(0.0);
	for (int x = -1; x <= 1; x++)
		for (int y = -1; y <= 1; y++)
			up += last(at + vec2(float(x), float(y))) * float((2 - abs(x)) * (2 - abs(y))) / 16.0;
	fragColor = vec4(max(texelFetch(bloom4, ivec2(gl_FragCoord.xy), 0).rgb + up, vec3(1e-4)), 1.0);
}
