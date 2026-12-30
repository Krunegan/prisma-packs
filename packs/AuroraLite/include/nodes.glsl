// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// What nodes do to the light that goes through Prisma's world grid
#include "common.glsl"

const float LAMP_REACH = 8.0; // nodes in which it falls to 1/e, besides spreading out

// What a node with this colour and level gives off
vec3 emitted(vec4 stored)
{
	float level = stored.a * 15.0;
	if (level < 0.5)
		return vec3(0.0);
	vec3 c = stored.rgb * stored.rgb;
	c /= max(mostOf(c), 1e-3);
	c = max(mix(vec3(greyOf(c)), c, 1.35), 0.0);
	// Yellow lamps are flames: warm, not lemon
	float yellow = unit(min(c.r, c.g) - c.b);
	c.g *= 1.0 - 0.45 * yellow * min(options.torch_warmth, 1.5);
	c = max(mix(mix(vec3(1.0), TORCH, options.torch_warmth), c, options.lamp_color), 0.0);
	return c * (4.5 * pow(level / 14.0, 2.0));
}

// `ray`: straight through. Light that spreads crosses the glass several times
vec3 glassDye(vec3 color, bool ray)
{
	vec3 dye = color / max(mostOf(color), 1e-3);
	return (ray ? dye * dye : dye) * 0.92 + 0.03;
}

// Light that comes to `from` (absolute) from the direction `dir`: rgb: the dye
// of the glass on its way, a: how much gets through
vec4 lightAlong(vec3 from, vec3 dir, float far)
{
	ivec3 size = ivec3(prisma.worldSize), start = worldTexel(ivec3(prisma.worldOrigin));
	vec3 at = from + 0.5 - prisma.worldOrigin;
	ivec3 cell = ivec3(floor(at)), way = ivec3(sign(dir));
	vec3 each = 1.0 / max(abs(dir), vec3(1e-4)), within = at - vec3(cell);
	vec3 next = mix(within, 1.0 - within, greaterThan(dir, vec3(0.0))) * each;
	int level = cell.y;
	vec4 light = vec4(1.0), last = vec4(0.0);
	int most = int(prisma.worldSize.x) * 2; // unknown to the compiler, which would unroll it
	for (int i = 0; i < most; i++) {
		float gone = min(next.x, min(next.y, next.z));
		if (gone >= far)
			break;
		bvec3 side = lessThanEqual(next, vec3(gone));
		cell += ivec3(side) * way;
		next += vec3(side) * each;
		if (any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, size)))
			break;
		ivec3 texel = cell + start;
		texel -= size * ivec3(greaterThanEqual(texel, size));
		vec4 node = texelFetch(worldTex, texel, 0);
		int kind = worldKindOf(node);
		bool same = node == last; // one thick pane
		last = node;
		if (kind == PRISMA_CELL_SOLID || (kind == PRISMA_CELL_SLAB && cell.y != level))
			return vec4(light.rgb, 0.0);
		if (kind == PRISMA_CELL_TRANSLUCENT && !same)
			light.rgb *= glassDye(node.rgb * node.rgb, true);
		else if (kind == PRISMA_CELL_LEAVES)
			light.a *= 0.5;
		if (light.a < 0.1)
			return vec4(light.rgb, 0.0);
	}
	return light;
}
