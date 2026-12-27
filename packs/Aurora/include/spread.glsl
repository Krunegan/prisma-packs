// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	One step of light's way through the world, shared by the lamps' light
	(04_lamps.comp) and the day's (05_day.comp). In the end the light of a
	node is a little less than the mean of its six neighbours', plus its own.

	Nodes take turns like the squares of a chessboard: each step works out
	one colour from the other, in place, and goes past the result
	(over-relaxation), which gets there in tens of frames, not hundreds.

	The pass says which buffer it is (FIELD), in how many frames it goes
	through all of it (PARTS), and how far light gets (REACH, nodes in which
	it falls to 1/e, besides spreading out).
*/

const float KEPT = 1.0 - 1.0 / (6.0 * REACH * REACH);
const float OVER = 1.6;           // how far past the result each step goes

const ivec3 SIDES[6] = ivec3[6](ivec3(1, 0, 0), ivec3(-1, 0, 0), ivec3(0, 1, 0), ivec3(0, -1, 0), ivec3(0, 0, 1),
	ivec3(0, 0, -1));

// The texel next to another, around the edge of the texture
ivec3 beside(ivec3 texel, ivec3 side)
{
	ivec3 at = texel + side, size = ivec3(prisma.worldSize);
	return at + size * (ivec3(lessThan(at, ivec3(0))) - ivec3(greaterThanEqual(at, size)));
}

// What a wall gives back of the light next to it, dyed with its colour. More
// than it would really: most of that light goes past it, and dark ground
// would drink it all.
vec3 bounced(vec3 color)
{
	float most = maxOf(color);
	return (0.74 + 0.16 * most) * mix(vec3(1.0), color / max(most, 1e-3), 0.18);
}

/*
	rgb: the light, a: the same without the dye of glass (UNDYED).
	  begin    before anything else, for a node that isn't solid
	  fromWall what a wall next to the node gives it
	  ofNode   what the node adds to `light`, which has come to it
*/
void begin(ivec3 texel);
vec4 fromWall(ivec3 wall, ivec3 side, vec3 color);
vec4 ofNode(ivec3 texel, int kind, vec3 color, vec4 light);

void main()
{
	ivec3 size = ivec3(prisma.worldSize);
	ivec3 texel = prismaVoxel * ivec3(2, 1, 1);
	if (!options.colored_light || any(greaterThanEqual(texel, size)))
		return;
	ivec3 origin = ivec3(prisma.worldOrigin), before = ivec3(prisma.prevWorldOrigin);
	bool moved = origin != before;
	// A part of the grid each frame, unless something has to be cleared
	int parts = partsAt(texel, PARTS);
	if (!moved && ((texel.z >> 2) + prisma.frameCounter) % parts != 0)
		return;
	int turn = (texel.y + texel.z + prisma.frameCounter / parts) & 1;
	ivec3 other = texel + ivec3(1 - turn, 0, 0);
	texel.x += turn;

	ivec3 cell = worldCellOf(texel);
	// The camera moved on: what this texel held is of another place
	bool fresh = moved && (any(lessThan(cell, before)) || any(greaterThanEqual(cell, before + size)));
	if (fresh)
		imageStore(prismaImage, other, vec4(0.0));

	vec4 old = fresh ? vec4(0.0) : texelFetch(FIELD, texel, 0);
	vec4 node = texelFetch(worldTex, texel, 0);
	int kind = worldKindOf(node);
	if (kind == PRISMA_CELL_SOLID) {
		if (fresh || old.a > 0.0)
			imageStore(prismaImage, texel, vec4(0.0));
		return;
	}
	old.a = max(old.a - 1.0, 0.0) / UNDYED;
	begin(texel);

	vec3 dye = kind == PRISMA_CELL_TRANSLUCENT ? glassDye(node.rgb * node.rgb, false)
		: kind == PRISMA_CELL_LEAVES ? vec3(0.7, 0.78, 0.62)
		: kind == PRISMA_CELL_LIQUID ? vec3(0.72, 0.88, 0.94) : vec3(1.0);
	vec4 through = vec4(dye, kind == PRISMA_CELL_TRANSLUCENT ? 0.95 : luminance(dye));
	vec4 sum = vec4(0.0);
	for (int i = 0; i < 6; i++) {
		ivec3 next = cell + SIDES[i];
		if (any(lessThan(next, origin)) || any(greaterThanEqual(next, origin + size)))
			continue;
		if (moved && (any(lessThan(next, before)) || any(greaterThanEqual(next, before + size))))
			continue;
		ivec3 at = beside(texel, SIDES[i]);
		vec4 there = texelFetch(FIELD, at, 0);
		if (there.a > 0.5) {
			vec4 light = vec4(there.rgb, (there.a - 1.0) / UNDYED);
			// Within one pane of glass light is dyed when it comes in, not
			// again from node to node
			bool pane = kind == PRISMA_CELL_TRANSLUCENT && texelFetch(worldTex, at, 0) == node;
			sum += pane ? light : light * through;
			continue;
		}
		vec4 wall = texelFetch(worldTex, at, 0);
		if (worldKindOf(wall) != PRISMA_CELL_SOLID)
			continue;
		vec3 color = wall.rgb * wall.rgb;
		vec3 back = bounced(color);
		// What the wall gives back has been in this node already
		sum += old * vec4(back, luminance(back)) + fromWall(at, SIDES[i], color) * through;
	}
	vec4 light = ofNode(texel, kind, node.rgb * node.rgb, sum * (KEPT / 6.0));
	light = max(mix(old, light, OVER), 0.0);
	// Below what can be seen it is nothing, so that it doesn't linger
	light *= step(1e-4, light);
	imageStore(prismaImage, texel, vec4(light.rgb, 1.0 + light.a * UNDYED));
}
