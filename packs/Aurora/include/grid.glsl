// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	Coloured light on the surfaces and in the air, from the fields that
	03_sun.comp, 04_lamps.comp and 05_day.comp keep in the world grid. Where
	there is none (far away, or Prisma 1.0, which has no grid: AURORA_GRID,
	defined by each pass) the light is as Luanti has it.
*/
#ifndef AURORA_GRID_LIGHT
#define AURORA_GRID_LIGHT

#include "common.glsl"

struct GridLight {
	float use;     // how much of all this to use: 0 = the grid doesn't get there
	vec3 lamps;    // the lamps' light (linear)
	float known;   // 0 = the grid knows no lamp near here
	vec3 hue;      // their colour, about as bright as white, and times what
	               // glass leaves of it: for what keeps Luanti's light
	float sky;     // how much of the sky's light gets there
	vec3 bounce;   // sunlight given back by the ground and walls (linear)
};

/*
	Luanti darkens the sides of nodes by the way they look; its light without
	that says how much of it gets to a place.
*/
float faceShade(vec3 normal)
{
	vec3 n = normal * normal;
	if (n.x + n.y + n.z < 0.01)
		return 1.0;
	return dot(n, vec3(0.67082, normal.y < 0.0 ? 0.447213 : 1.0, 0.83666));
}

// The light Luanti put on a surface (sRGB), as its nodes_shader does
vec3 luantiLight(vec2 uv)
{
	float share = gbufferSunlight(uv);
	float level = share > 0.002 ? gbufferSkyLight(uv) : gbufferBlockLight(uv);
	vec3 c = level * mix(vec3(1.04), prisma.dayLight, share);
	float mean = (c.r + c.g + c.b) / 3.0;
	c.b += max(0.0, 0.021 - abs(0.2 * mean - 0.021) + 0.07 * mean);
	return min(c, vec3(1.0));
}

// Luanti's light at a pixel, of the sky or of lamps, without its shading of
// faces. Beside a lamp Luanti gives no light of the sky, even by day: `lamps`
// is how much they count, for a closed cave with a lamp is still closed
float levelAt(vec2 uv, vec3 normal, float lamps)
{
	return max(gbufferSkyLight(uv), gbufferBlockLight(uv) * lamps) / faceShade(normal);
}

/*
	The same, smooth between the nodes when it is little: Luanti may have one
	light for each node ("smooth lighting" off), and what ends where its light
	ends would do it in steps. The nodes beside it are looked for on screen.
*/
float luantiLevel(vec2 uv, vec3 world, vec3 normal, float lamps)
{
	float own = levelAt(uv, normal, lamps);
	vec3 way = abs(normal);
	if (own > 0.5 || max(way.x, max(way.y, way.z)) < 0.99)
		return own;
	vec3 off = world - floor(world + 0.5);
	vec3 to = mix(vec3(-1.0), vec3(1.0), greaterThanEqual(off, vec3(0.0)));
	vec3 u = way.x > 0.5 ? vec3(0.0, 1.0, 0.0) : vec3(1.0, 0.0, 0.0);
	vec3 v = way.z > 0.5 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0);
	// The middle of its face of the node, and of those of the three beside it
	vec3 middle = world - u * dot(off, u) - v * dot(off, v) - prisma.cameraPosition;
	float fu = abs(dot(off, u)), fv = abs(dot(off, v));
	u *= dot(to, u);
	v *= dot(to, v);
	float level[3] = float[3](own, own, own);
	for (int i = 0; i < 3; i++) {
		vec3 at = middle + (i == 1 ? vec3(0.0) : u) + (i == 0 ? vec3(0.0) : v);
		vec4 clip = prisma.projectionMatrix * (prisma.viewMatrix * vec4(at, 1.0));
		vec2 there = clip.xy / max(clip.w, 1e-4) * 0.5 + 0.5;
		if (clip.w <= 0.0 || !onScreenUv(there))
			continue;
		// Is it that face, or something in front of it?
		vec3 seen = playerPosition(there, texture(depthTex, there).r) - at;
		if (dot(gbufferNormal(there), normal) > 0.9 && abs(dot(seen, normal)) < 0.1)
			level[i] = levelAt(there, normal, lamps);
	}
	return mix(mix(own, level[0], fu), mix(level[1], level[2], fu), fv);
}

const GridLight NO_GRID_LIGHT = GridLight(0.0, vec3(0.0), 0.0, vec3(1.0), 1.0, vec3(0.0));

// The sky's light and the lamps' together. In the sun the eye hardly notices
// lamps; in the shade it does.
vec3 withSky(vec3 sky, vec3 lamps)
{
	return sky + lamps / (1.0 + 0.6 * luminance(sky) / (luminance(lamps) + 1e-4));
}

#ifdef AURORA_GRID
#include "nodes.glsl"

// 0 while the light is still on its way, just after the world appears
float gridReady()
{
	return smoothstep(40.0, 65.0, prisma.worldAge);
}

// A colour of about the same brightness for the eye as white. Pure blue has
// little luminance: with that of white, it would blind.
vec3 evenColor(vec3 c)
{
	// (and no lamp is of one colour alone)
	c += 0.05 * maxOf(c);
	float l = luminance(c), m = 0.25 * maxOf(c);
	return c / max(sqrt(l * l + m * m), 1e-6) * 1.05;
}

// The texel of a cell near one whose texel is known: around the edge of the
// texture, without a division
ivec3 texelBy(ivec3 texel)
{
	ivec3 size = ivec3(prisma.worldSize);
	return texel + size * (ivec3(lessThan(texel, ivec3(0))) - ivec3(greaterThanEqual(texel, size)));
}

/*
	The fields in front of a surface that looks towards `normal` (zero: every
	way), smooth between the four nodes around on the plane of its face (the
	ground's if it is not that of a node). Walls hold nothing, and a node
	behind two walls (a corner) is another place.
*/
void fieldsAt(vec3 world, vec3 normal, out vec4 lamps, out vec4 day)
{
	vec3 way = abs(normal), at = world + normal * 0.5;
	vec3 own = floor(at + 0.5);
	// Within a node (slabs, plants...), what is in it
	if (maxOf(way) < 0.99 || abs(dot(at - own, normal)) > 0.1) {
		at = world + normal * 0.25;
		own = floor(at + 0.5);
	}
	vec3 off = at - own;
	ivec3 to = ivec3(mix(vec3(-1.0), vec3(1.0), greaterThanEqual(off, vec3(0.0))));
	off = abs(off);
	bool x = way.x > 0.7, z = way.z > 0.7;
	ivec3 u = x ? ivec3(0, to.y, 0) : ivec3(to.x, 0, 0);
	ivec3 v = z ? ivec3(0, to.y, 0) : ivec3(0, 0, to.z);
	float fu = x ? off.y : off.x, fv = z ? off.y : off.z;
	ivec3 t0 = worldTexel(ivec3(own)), t1 = texelBy(t0 + u), t2 = texelBy(t0 + v), t3 = texelBy(t1 + v);
	vec4 d0 = texelFetch(dayField, t0, 0), d1 = texelFetch(dayField, t1, 0);
	vec4 d2 = texelFetch(dayField, t2, 0), d3 = texelFetch(dayField, t3, 0);
	vec4 open = step(0.5, vec4(d0.a, d1.a, d2.a, d3.a));
	vec4 share = vec4((1.0 - fu) * (1.0 - fv), fu * (1.0 - fv), (1.0 - fu) * fv, fu * fv) * open;
	bool corner = open.x > 0.5 && open.y + open.z < 0.5;
	if (corner)
		share = vec4(1.0, 0.0, 0.0, 0.0);
	float sum = 1.0 / max(dot(share, vec4(1.0)), 1e-4);
	day = (d0 * share.x + d1 * share.y + d2 * share.z + d3 * share.w) * sum;
	// (the same four, filtered: solid nodes hold nothing)
	vec3 plane = x ? vec3(1.0, 0.0, 0.0) : z ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	lamps = worldSample(lampField, corner ? own : mix(at, own, plane)) * sum;
	lamps.a = max(lamps.a - 1.0, 0.0) / UNDYED;
	day.a = max(day.a - 1.0, 0.0) / UNDYED;
}

GridLight gridLight(vec3 world, vec3 normal)
{
	GridLight g = NO_GRID_LIGHT;
	if (!options.colored_light)
		return g;
	g.use = worldFade(world) * gridReady();
	if (g.use <= 0.0)
		return g;
	vec4 lamps, day;
	fieldsAt(world, normal, lamps, day);
	float grey = luminance(lamps.rgb);
	g.known = smoothstep(0.0001, 0.001, lamps.a);
	g.hue = evenColor(lamps.rgb + vec3(1e-6)) * saturate(grey / max(lamps.a, 1e-5));
	// Where the light grows away from the face, it comes from the front
	vec4 front = worldSample(lampField, world + normal * 1.5);
	float open = min(front.a, 1.0), next = luminance(front.rgb) / max(open, 0.05);
	float ahead = (next - grey) / (next + grey + 1e-3) * open;
	// The eye makes less of big differences in light than there are: far from
	// a lamp there is more to see, near it less
	float seen = pow(grey + 0.004, -mix(0.5, 0.16, options.torch_falloff));
	g.lamps = lamps.rgb * (seen * (0.9 + 0.5 * tanh(2.6 * ahead)));
	g.sky = min(day.a * 1.08, 1.0);
	g.bounce = day.rgb;
	return g;
}

/*
	The colour of a surface (linear) without light on it. `original`: as
	Luanti drew it, which is that times the light it put there. In the dark
	that says little: there it is `dark`, from the grid. `mean`: of the node.
*/
vec3 surfaceColor(vec3 original, vec3 light, vec3 mean, vec3 dark, bool known)
{
	vec3 seen = min(original / max(light, vec3(1e-3)), vec3(1.0));
	float bright = luminance(light);
	if (!known)
		return seen * smoothstep(0.0, 0.004, bright);
	return mix(dark, min(seen, max(mean, dark) * 2.0 + 0.03), smoothstep(0.0005, 0.008, bright));
}

vec3 surfaceColorAt(vec2 uv, vec3 world, vec3 normal, float dist, vec3 original)
{
	int kind;
	// (a bit towards the camera: at the foot of a wall the pixel's middle may
	// be past it, in a node that nobody sees)
	vec3 nearer = world + (prisma.cameraPosition - world) * min(0.003, 0.05 / max(dist, 1e-3));
	ivec3 cell = ivec3(floor(nearer - normal * 0.3 + 0.5));
	vec3 mean = worldColor(cell, kind);
	for (int i = 0; i < 4 && kind == PRISMA_CELL_EMPTY && maxOf(abs(normal)) > 0.99; i++) {
		vec3 aside = i < 2 ? normal.yzx : normal.zxy;
		cell = ivec3(floor(nearer - normal * 0.3 + aside * (i % 2 == 0 ? 0.2 : -0.2) + 0.5));
		mean = worldColor(cell, kind);
	}
	bool known = kind == PRISMA_CELL_SOLID || kind == PRISMA_CELL_SLAB;
	vec3 own = luantiLight(uv), dark = mean;
	float slant = max(abs(dot(normal, world - prisma.cameraPosition)) / max(dist, 1e-3), 0.05);
	vec3 inside = 0.5 - abs(fract(world + 0.5) - 0.5) + abs(normal);
	bool edge = known && dist < 40.0 &&
		min(inside.x, min(inside.y, inside.z)) < dist * 2.0 * prisma.texelSize.y / slant;
#ifdef PRISMA_SURFACES
	// The texture itself. `texels`: how many of it are in a pixel
	if (kind != PRISMA_CELL_EMPTY && kind != PRISMA_CELL_LIQUID && (edge || luminance(toLinear(own)) < 0.008)) {
		known = true;
		float texels = 32.0 * dist * prisma.texelSize.y / (prisma.projectionMatrix[1][1] * sqrt(slant));
		vec4 texel = worldTexture(cell, normal, nearer, log2(max(texels, 1.0)));
		if (texel.a > 0.5)
			dark = texel.rgb;
	}
#endif
	vec3 best = surfaceColor(original, toLinear(own), mean, dark, known);
	// On the edge of a node the pixel may have the light of the next one, or
	// half of each (antialiasing): that which gives the likeliest colour
	if (edge) {
		bool differs = false;
		for (int i = 0; i < 4; i++) {
			vec2 side = vec2(i < 2 ? i * 2 - 1 : 0, i < 2 ? 0 : i * 2 - 5) * prisma.texelSize;
			vec3 next = luantiLight(uv + side);
			if (distance(next, own) < 0.004)
				continue;
			differs = true;
			for (int k = 0; k < 2; k++) {
				vec3 other = surfaceColor(original, toLinear(k == 0 ? next : (next + own) * 0.5), mean, dark, known);
				if (distance(other, dark) < distance(best, dark))
					best = other;
			}
		}
		if (differs) {
			float free = mix(0.15, 0.03, smoothstep(8.0, 24.0, dist));
			best = clamp(best, dark * (1.0 - free), dark * (1.0 + free));
		}
	}
	return best;
}

/*
	The dye of the glass between a place and the sun. `faces`: how much the
	surface looks at it. The first nodes of the way are followed for every
	pixel, so that the edges of panes are sharp on what is near them; the
	rest is in sunField, soft.
*/
vec3 sunDye(vec3 world, float faces)
{
	if (!options.colored_light || !prisma.sunAvailable)
		return vec3(1.0);
	float use = worldFade(world) * gridReady();
	if (use <= 0.0)
		return vec3(1.0);
	vec3 L = prisma.lightDirection;
	// The same ray where it passes between the centres of the nodes in front.
	// Panes are a node wide: with none on the four, there is none between them
	vec4 around = worldSample(sunField, world + L * min(0.48 / max(faces, 0.05), 1.5));
	if (around.a > 0.3 && min(around.r, min(around.g, around.b)) > 0.985 * around.a)
		return vec3(1.0);
	if (around.a <= 0.3) {
		// The rim of a pane's light: it is of the colour that is beside it
		vec3 u = abs(L.y) > 0.5 ? vec3(0.7, 0.0, 0.0) : vec3(0.0, 0.7, 0.0);
		vec3 at = world + L * 0.5, v = normalize(cross(L, u)) * 0.7;
		around += worldSample(sunField, at + u) + worldSample(sunField, at - u) + worldSample(sunField, at + v) +
			worldSample(sunField, at - v);
	}
	vec3 soft = around.a > 1e-4 ? around.rgb / around.a : vec3(1.0);
#if GLASS_NODES > 0
	bool left;
	vec4 way = lightAlong(world, L, float(GLASS_NODES), true, left);
	if (way.a > 0.0) {
		soft = way.rgb;
		vec3 end = world + L * float(GLASS_NODES);
		if (!left && worldInside(ivec3(floor(end + 0.5)))) {
			vec4 beyond = worldSample(sunField, end);
			soft *= beyond.a > 1e-4 ? beyond.rgb / beyond.a : vec3(1.0);
		}
	}
#endif
	return mix(vec3(1.0), soft, use);
}

// The same for a point in the air, always soft. a: how much sun gets there
vec4 airDye(vec3 world)
{
	if (!options.colored_light || !prisma.sunAvailable)
		return vec4(1.0);
	float use = worldFade(world) * gridReady();
	vec4 around = use > 0.0 ? worldSample(sunField, world) : vec4(0.0);
	return vec4(around.a > 1e-4 ? mix(vec3(1.0), around.rgb / around.a, use) : vec3(1.0), min(around.a * 1.3, 1.0));
}

// 1 for the air of a room, where little of the sky's light comes in
float airIndoors(vec3 world)
{
	if (!options.colored_light)
		return 0.0;
	float use = worldFade(world) * gridReady();
	if (use <= 0.0)
		return 0.0;
	float sky = max(worldSample(dayField, world).a - 1.0, 0.0) / UNDYED;
	return use * (1.0 - smoothstep(0.1, 0.5, sky));
}

#else
GridLight gridLight(vec3 world, vec3 normal) { return NO_GRID_LIGHT; }
vec3 surfaceColorAt(vec2 uv, vec3 world, vec3 normal, float dist, vec3 original) { return vec3(0.0); }
vec3 sunDye(vec3 world, float faces) { return vec3(1.0); }
vec4 airDye(vec3 world) { return vec4(1.0); }
float airIndoors(vec3 world) { return 0.0; }
#endif

#endif
