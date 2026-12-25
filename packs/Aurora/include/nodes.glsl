// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	What the nodes of Prisma's world grid do to light, and the fields of
	light kept in it (one cell per node, Prisma 1.1 or later):
	  lampField  the lamps' light. a: 0 in solid nodes; in the others 1 and,
	             times UNDYED, the light there would be if glass didn't dye it
	  sunField   the sun's way to each node. a: how much of it gets there, and
	             64 times less, how open the sky is; rgb: the dye of the glass
	             it went through, times a
	  dayField   sunlight given back by the ground and the walls. a: 0 in
	             solid nodes; in the others 1 and, times UNDYED, how much of
	             the sky's light gets there
*/
#ifndef AURORA_NODES
#define AURORA_NODES

const float UNDYED = 64.0;

// The dye of glass of this colour (linear). `ray`: straight through. Light
// that spreads goes in and out of the glass several times, and gets as much
// of its colour with less each time. No glass stops all of the other colours.
vec3 glassDye(vec3 color, bool ray)
{
	vec3 dye = color / max(prismaMaxOf(color), 1e-3);
	return (ray ? dye * dye : dye) * 0.92 + 0.03;
}

/*
	The way of light that comes to `from` (absolute, in nodes) from the
	direction `dir`, node by node for `far` nodes: rgb = the dye of the glass
	on it, a = how much gets through solid nodes, slabs and leaves. `sharp`:
	only the dye, leaves and slabs don't stop it (they are in the shadow map).
	`left`: it got out of the grid.
*/
vec4 lightAlong(vec3 from, vec3 dir, float far, bool sharp, out bool left)
{
	ivec3 size = ivec3(prisma.worldSize), start = worldTexel(ivec3(prisma.worldOrigin));
	vec3 at = from + 0.5 - prisma.worldOrigin;
	ivec3 cell = ivec3(floor(at)), way = ivec3(sign(dir));
	vec3 each = 1.0 / max(abs(dir), vec3(1e-4));
	vec3 within = at - vec3(cell);
	vec3 next = mix(within, 1.0 - within, greaterThan(dir, vec3(0.0))) * each;
	int level = cell.y;
	vec4 light = vec4(1.0);
	vec4 last = vec4(0.0);
	left = false;
	// A bound the compiler doesn't know: it would write the loop out, for seconds
	int most = int(prisma.worldSize.x) * 2;
	for (int i = 0; i < most; i++) {
		float gone = min(next.x, min(next.y, next.z));
		if (gone >= far)
			break;
		bvec3 side = lessThanEqual(next, vec3(gone));
		cell += ivec3(side) * way;
		next += vec3(side) * each;
		if (any(lessThan(cell, ivec3(0))) || any(greaterThanEqual(cell, size))) {
			left = true;
			break;
		}
		ivec3 texel = cell + start;
		texel -= size * ivec3(greaterThanEqual(texel, size));
		vec4 node = texelFetch(worldTex, texel, 0);
		int kind = worldKindOf(node);
		// Glass next to the same glass is one thick pane
		bool same = node == last;
		last = node;
		if (kind == PRISMA_CELL_SOLID) {
			light.a = 0.0;
			break;
		}
		if (kind == PRISMA_CELL_TRANSLUCENT) {
			if (!same)
				light.rgb *= glassDye(node.rgb * node.rgb, true);
		} else if (!sharp && kind == PRISMA_CELL_LEAVES) {
			light.a *= 0.5;
			if (light.a < 0.1) {
				light.a = 0.0;
				break;
			}
		} else if (!sharp && kind == PRISMA_CELL_SLAB && cell.y != level) {
			// (a floor of slabs doesn't shade itself)
			light.a = 0.0;
			break;
		}
	}
	return light;
}

#endif
