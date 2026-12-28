// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
/*
	Relights Luanti's colour, split with the G-buffer into sky light and
	torch light:
	  * sun or moon: most of the daylight, through soft, cloud and contact
	    shadows, with the surface's terminator;
	  * sky: blue fill in the shade, with ambient occlusion;
	  * torches: warm, pooling around the flame; lamps, in their own colour;
	  * stained glass dyes both, and sunlit walls light the shade (grid.glsl);
	  * light through leaves and grass, caustics under water;
	  * satin finish: a soft sun and sky sheen on sunlit blocks only.
	Luanti's fog is undone here; 40_fog_apply.frag adds the pack's.
*/
#ifndef AURORA_LIGHT
#define AURORA_LIGHT

#include "clouds.glsl"
#include "shadows.glsl"
#include "grid.glsl"

// ---- Ambient occlusion ------------------------------------------------------------

// 16_ao.frag's occlusion, smoothed with neighbours at a similar distance
float occlusionAt(vec2 uv, float dist)
{
#if AO_SLICES == 0
	return 1.0;
#else
	if (!options.ao || options.ambient_occlusion <= 0.0)
		return 1.0;
	vec2 size = vec2(textureSize(ao, 0));
	vec2 base = uv * size - 0.5;
	float sum = 0.0;
	float weight = 0.0;
	for (int x = -1; x <= 2; x++)
		for (int y = -1; y <= 2; y++) {
			ivec2 c = clamp(ivec2(floor(base)) + ivec2(x, y), ivec2(0), ivec2(size) - 1);
			vec2 s = texelFetch(ao, c, 0).rg;
			vec2 off = vec2(c) - base;
			float w = exp(-dot(off, off) * 0.6) * (1.0 - smoothstep(0.0, 0.05 * dist + 0.15, abs(s.g - dist)));
			sum += s.r * w;
			weight += w;
		}
	float occ = weight > 0.01 ? sum / weight : 1.0;
	return pow(occ, options.ambient_occlusion);
#endif
}

// How bright the grid's lamps are
const float LAMP_LEVEL = 0.6;

// ---- Torches ----------------------------------------------------------------------

float torchFlicker(vec3 world)
{
	if (options.torch_flicker <= 0.0)
		return 1.0;
	float t = prisma.frameTimeCounter;
	// Each patch flickers on its own: slow breathing, quick sputters
	vec2 cell = floor(world.xz / 6.0);
	float seed = hash12(cell) * 50.0;
	float slow = vnoise2(vec2(t * 1.3 + seed, seed));
	float fast = vnoise2(vec2(t * 7.0 + seed * 3.0, seed + 9.0));
	return 1.0 + (slow * 0.6 + fast * 0.4 - 0.5) * 0.45 * options.torch_flicker;
}

// ---- Satin finish ---------------------------------------------------------------------
/*
	Satin finish: a rough GGX sun lobe and a Fresnel sky sheen, white, like
	a clear coat. Direct light only: the shade stays matte.
*/
float satinGgx(float nh, float roughness)
{
	float a2 = roughness * roughness;
	a2 *= a2;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	return a2 / (PI * d * d);
}

// Schlick's Fresnel for a rough surface (Lagarde's fit, roughness 0.55)
float satinFresnel(float cosT)
{
	return 0.04 + (0.45 - 0.04) * pow(1.0 - cosT, 5.0);
}

// The sun's highlight on `n` seen along `v`, without light or shadow
float satinSun(vec3 v, vec3 n, vec3 L)
{
	float nl = dot(n, L);
	if (nl <= 0.0)
		return 0.0;
	vec3 h = normalize(L - v);
	float nh = max(dot(n, h), 0.0);
	float nv = max(dot(n, -v), 1e-3);
	// Smith masking (Schlick-GGX): rough surfaces hide their highlight at grazing angles
	const float k = 0.55 * 0.55 * 0.5;
	float vis = 1.0 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k) * 4.0);
	float spec = satinGgx(nh, 0.55) * satinFresnel(max(dot(h, -v), 0.0)) * vis * nl;
	return spec * smoothstep(0.0, 0.1, nl);
}

// The sky's sheen on normal `n` seen along `v`
vec3 satinSky(Atmos a, vec3 v, vec3 n)
{
	vec3 r = reflect(v, n);
	r.y = max(r.y, 0.02);
	// Rough: the sky's average light around r
	vec3 sky = mix(skyDome(a, normalize(r)), a.ambient, 0.5);
	return sky * (satinFresnel(max(dot(n, -v), 0.0)) - 0.04) * 0.3;
}

// ---- Relief ---------------------------------------------------------------------------

struct Relief {
	vec3 normal;
	float open; // less in the hollows
};

// How deep the relief of what is at `uv` is: a crack in rock, a wave in sand
float reliefDepth(vec2 uv)
{
#ifdef AURORA_LAYERS
	switch (gbufferSurface(uv)) {
	case PRISMA_SURFACE_STONE: return 1.0;
	case PRISMA_SURFACE_WOOD: return 0.8;
	case PRISMA_SURFACE_METAL: return 0.6;
	case PRISMA_SURFACE_GEM: return 0.5;
	case PRISMA_SURFACE_EARTH: return 0.45;
	case PRISMA_SURFACE_CLOTH: return 0.5;
	case PRISMA_SURFACE_SAND:
	case PRISMA_SURFACE_SNOW: return 0.6;
	case PRISMA_SURFACE_GRASS: return 0.4;
	case PRISMA_SURFACE_ICE:
	case PRISMA_SURFACE_FOLIAGE: return 0.3;
	case PRISMA_SURFACE_GLASS: return 0.0;
	}
	return 0.7;
#else
	return 0.0;
#endif
}

Relief reliefAt(vec2 uv, vec3 normal)
{
#ifdef AURORA_LAYERS
	if (options.relief > 0.0 && dot(normal, normal) > 0.5) {
		float deep = reliefDepth(uv) * options.relief;
		return Relief(normalize(mix(normal, gbufferReliefNormal(uv), deep)), clamp(mix(1.0, gbufferReliefOpen(uv), deep), 0.0, 1.0));
	}
#endif
	return Relief(normal, 1.0);
}

// The light that comes from `from`, against that on a flat face
float reliefShade(vec3 normal, vec3 tilted, vec3 from)
{
	return clamp((dot(tilted, from) + 0.3) / (max(dot(normal, from), 0.0) + 0.3), 0.15, 1.9);
}

// ---- The End ---------------------------------------------------------------------------

#ifdef PRISMA_PLACES

// The lamps of the grid, or Luanti's light where it knows none
vec3 lampsLight(vec3 world, vec3 normal, float blockLevel, float occlusion, GridLight grid)
{
	float level = max(blockLevel, 1e-3);
	float falloff = pow(level, 1.0 + 1.6 * options.torch_falloff) / level;
	vec3 torch = mix(vec3(1.0), normalizeLum(TORCH), options.torch_warmth) * falloff * toLinear(vec3(blockLevel));
	vec3 lamps = mix(torch, grid.lamps * LAMP_LEVEL, grid.use * grid.known);
	return lamps * options.torch_brightness * torchFlicker(world) * mix(0.6, 1.0, occlusion);
}

// End stone is yellow in these games: here it is nearly white
vec3 paleStone(vec3 albedo)
{
	float yellow = (min(albedo.r, albedo.g) - albedo.b) / max(maxOf(albedo), 1e-3);
	float even = 1.0 - smoothstep(0.12, 0.35, abs(albedo.r - albedo.g) / max(maxOf(albedo), 1e-3));
	float pale = smoothstep(0.08, 0.3, yellow) * even * smoothstep(0.03, 0.15, albedo.g);
	return mix(albedo, luminance(albedo) * vec3(1.06, 1.0, 1.0), pale * 0.9);
}

// As lightWorld(), under the light of the storm's eye (end.glsl)
vec3 lightEnd(vec3 color, vec2 uv, float depth, Atmos a, bool layer)
{
	vec3 player = playerPosition(uv, depth);
	float dist = length(player);
	vec3 dir = player / max(dist, 1e-4);
	vec3 world = player + prisma.cameraPosition, p = endPoint(world);
	float clarity = prismaLuantiFogClarity(dist);
	vec3 behind = endSky(dir);
	if (clarity < 0.002)
		return behind;
	vec3 oldFog = prismaLuantiFogTint(prisma.fogColor, clarity);
	vec3 original = toLinear(layer ? color : max((color - (1.0 - clarity) * oldFog) / clarity, vec3(0.0)));
	int kind = gbufferMaterial(uv);
	vec3 normal = gbufferNormal(uv);
	bool hasNormal = dot(normal, normal) > 0.0, known = gbufferCovered(uv) && kind != PRISMA_MAT_NONE;
	float blockLevel = gbufferBlockLight(uv);
	vec3 albedo = known ? surfaceColorAt(uv, world, normal, dist, original)
		: min(original / max(toLinear(prisma.dayLight * 0.8), vec3(0.05)), vec3(1.0));

	// Potato knows no materials past 64 nodes (gbuffer_distance): there, by the colour
	bool byColour = PROFILE == PROFILE_POTATO && kind == PRISMA_MAT_NONE && dist > 60.0;
	if ((kind == PRISMA_MAT_SOLID && gbufferSurface(uv) != PRISMA_SURFACE_METAL) || byColour)
		albedo = paleStone(albedo);
	Relief relief = reliefAt(uv, normal);
	float occlusion = occlusionAt(uv, dist) * relief.open;
	vec3 to = vec3(0.0, EYE_HEIGHT, 0.0) - p;
	to /= max(length(to), 1.0);
	vec3 direct = vec3(0.0);
	float faces = hasNormal ? dot(normal, to) : 0.6;
	if (faces > 0.0) {
		direct = eyeLightAt(player, normal);
		if (hasNormal)
			direct *= max(dot(relief.normal, to), 0.0);
		else
			direct *= faces;
	}
	vec3 light = direct * 2.6 * options.sun_intensity;
	light += endAmbient(p, hasNormal ? relief.normal : normal) * occlusion;
	float outer = 1.0 - nearStorm(p);
	if (outer > 0.0)
		light += lightningOn(p, relief.normal, endPoint(prisma.cameraPosition)) * outer * mix(0.5, 1.0, occlusion);
	GridLight grid = gridLight(world, normal);
	vec3 lamps = lampsLight(world, normal, blockLevel, occlusion, grid);
#if defined(PRISMA_LAMP_SHADOWS) && defined(AURORA_GRID)
	if (prisma.lampShadowCount > 0)
		lamps *= pastEntities(world, normal);
#endif
	vec3 base = albedo * (light + lamps);

	// What shines: lamps, and the crystals on the towers
	float m = maxOf(color), saturation = (m - min(color.r, min(color.g, color.b))) / max(m, 1e-3);
	float emissive = smoothstep(0.6, 0.95, m) * smoothstep(0.6, 0.95, blockLevel) * smoothstep(0.1, 0.4, saturation + 0.15);
	if (kind == PRISMA_MAT_LIQUID_OPAQUE)
		emissive = 1.0;
	base = mix(base, original * 1.6, emissive);
	bool crystal = kind == PRISMA_MAT_ENTITY || (byColour ? albedo.r > albedo.g * 1.5 : kind == PRISMA_MAT_NONE);
	if (crystal && onTower(p))
		base = mix(base, (0.25 + albedo) * vec3(3.4, 0.62, 0.07), smoothstep(0.03, 0.12, maxOf(albedo)));
	return mix(behind, base, clarity);
}
#endif

// ---- The light ------------------------------------------------------------------------

// The level of the water over what is lit, if it is seen through its surface
float waterLevel = -1e6;

// Lights a pixel of the world: sRGB in (Luanti's colour), linear out.
// `layer`: it is behind glass or water, and has no fog
vec3 lightWorld(vec3 color, vec2 uv, float depth, Atmos a, bool layer)
{
#ifdef PRISMA_PLACES
	if (inEnd() && !underwater())
		return lightEnd(color, uv, depth, a, layer);
#endif
	vec3 view = viewPosition(uv, depth);
	vec3 player = (prisma.viewMatrixInverse * vec4(view, 1.0)).xyz;
	float dist = length(view);
	vec3 dir = player / max(dist, 1e-4);
	vec3 world = player + prisma.cameraPosition;

	// Undo Luanti's fog; past its end only sky (fog.glsl continues the ray)
	float clarity = prismaLuantiFogClarity(dist);
	vec3 behind = background(a, dir);
	if (clarity < 0.002)
		return behind;
	vec3 oldFog = prismaLuantiFogTint(prisma.fogColor, clarity);
	vec3 base = toLinear(layer ? color : max((color - (1.0 - clarity) * oldFog) / clarity, vec3(0.0)));
	// Underwater Luanti tints everything blue; the pack's water gives the colour
	if (underwater())
		base = mix(vec3(luminance(base)), base, 0.35);
	vec3 original = base;

	bool liquid = !layer && waterSurface(uv);
	int kind = liquid ? PRISMA_MAT_LIQUID : gbufferMaterial(uv);
	// A liquid's face from the depth buffer, turned up when seen from below
	vec3 normal = liquid ? depthFaceNormal(uv) : gbufferNormal(uv);
	if (liquid && normal.y < -0.7)
		normal = -normal;
	// Past gbuffer_distance (Potato): no normal, the face is lit whole
	bool hasNormal = dot(normal, normal) > 0.0;
	float natural = liquid ? 1.0 : 1.0 - pow(max(0.0, 1.0 - gbufferSunlight(uv)), 0.6);
	float blockLevel = gbufferBlockLight(uv);

	// Light sources keep their own colour and brightness
	float m = maxOf(color);
	float saturation = (m - min(color.r, min(color.g, color.b))) / max(m, 1e-3);
	float emissive = smoothstep(0.6, 0.95, m) * smoothstep(0.6, 0.95, blockLevel) * (1.0 - natural * a.day) *
		smoothstep(0.1, 0.4, saturation + 0.15);
	if (kind == PRISMA_MAT_LIQUID_OPAQUE) // lava
		emissive = 1.0;
	float receives = 1.0 - emissive;

	// ---- Sun or moon
	vec3 L = a.lightDir;
	// Under a hidden sky: the horizon glow, when Prisma draws its shadows
	float strength = prisma.sunAvailable ? prismaLuantiShadowStrength(1.0)
		: (prisma.skyHidden && prisma.shadowAvailable ? 1.0 : 0.0);
	float share = a.directShare * saturate(strength * 2.0);
	float vis = 1.0;
	vec3 lit = vec3(0.0);
	vec3 dye = vec3(1.0);
	if (share > 0.001) {
		float sunSize = (0.004 + 0.008 * options.shadow_softness) * (1.0 + 2.5 * a.overcast);
		vis = softShadow(player, normal, sunSize);
		if (vis > 0.0)
			vis *= cloudShadow(world, L, CLOUD_SHADOW_OCTAVES);
#if CONTACT_SHADOWS
		if (vis > 0.0 && dist < 48.0 && !liquid)
			vis *= mix(contactShadow(view, L, ign(gl_FragCoord.xy)), 1.0, smoothstep(24.0, 48.0, dist));
#endif
		float terminator = hasNormal ? smoothstep(-0.02, 0.22, dot(normal, L)) : 1.0;
		if (vis > 0.0 && terminator > 0.0 && natural > 0.0)
			dye = sunDye(world + normal * 0.02, hasNormal ? dot(normal, L) : 0.5);
		lit = vis * terminator * dye;
	}
	// Shadows fade at sunrise and sunset, as the light switches body
	// (a wall along the sun's way gets none of it, only noise)
	vec3 sunlight = share > 0.001 ? lit * (hasNormal ? smoothstep(0.0, 0.08, dot(normal, L)) : 1.0) : vec3(1.0);
	Relief relief = reliefAt(uv, normal);
	if (hasNormal && share > 0.001) {
		float edge = reliefShade(normal, relief.normal, L) * mix(1.0, relief.open, 0.7);
		sunlight *= edge;
		lit *= edge;
	}
	vec3 reached = lit;
	lit = mix(vec3(1.0), lit, strength);

	// ---- Sky: the blue of the sky above fills the shade
	float occlusion = liquid ? 1.0 : occlusionAt(uv, dist) * relief.open;
	float up = hasNormal ? normal.y * 0.5 + 0.5 : 0.75;
	if (hasNormal)
		occlusion *= clamp(1.0 + 0.55 * (relief.normal.y - normal.y), 0.5, 1.4);
	vec3 skyTint = normalizeLum(mix(a.horizon, a.zenith, up) + vec3(1e-4));
	skyTint = mix(vec3(1.0), skyTint, 0.4);

	vec3 direct = normalizeLum(a.directLight + vec3(1e-5)) * 1.2;
	float fillGain = mix(0.5, 0.85, a.day);
	vec3 mulNatural = direct * directGain(a) * share * lit +
		skyTint * (1.0 - share) * occlusion * options.sky_light * fillGain;
	mulNatural *= dayTint(a);

	// ---- Torches and lanterns, each in its own colour
	GridLight grid = gridLight(world, normal);
	float level = max(blockLevel, 1e-3);
	float falloff = pow(level, 1.0 + 1.6 * options.torch_falloff) / level;
	vec3 torchColor = mix(vec3(1.0), normalizeLum(TORCH), options.torch_warmth);
	torchColor = mix(torchColor, grid.hue, grid.use * grid.known);
	vec3 mulTorch = torchColor * options.torch_brightness * falloff * torchFlicker(world) * mix(0.85, 1.0, occlusion);
	// Under a hidden sky a faint glow of the place's colour fills the shade
	if (prisma.skyHidden)
		mulTorch += normalizeLum(placeColour() + vec3(1e-4)) * HIDDEN_SKY_GLOW * occlusion;

	base *= mix(vec3(1.0), mix(mulTorch, mulNatural, natural), receives);
	// Under a hidden sky the shadow map alone says what the glow reaches
	if (prisma.skyHidden)
		base += original * normalizeLum(a.directLight + vec3(1e-5)) * maxOf(a.directLight) * 2.4 * share * lit * receives;

	// ---- Near the camera, the light of the world grid: smooth, in the colour
	// of each lamp, and with the sunlight that the ground and walls give back.
	// In the open it is the same as above
	if (grid.use > 0.0 && !liquid && kind != PRISMA_MAT_ENTITY && kind != PRISMA_MAT_NONE &&
		kind != PRISMA_MAT_LIQUID_OPAQUE) {
		// The grid has holes where nobody has looked yet, and light comes in by
		// them. Where Luanti has none at all there is none, or not much near
		// daylight (02_maps.frag)
		float sure = stateAt(LOOK_TEXEL).g;
		float known = saturate(luantiLevel(uv, world, normal, sure) * 6.0);
		known = max(known, min(0.12 * sure / max(grid.sky, 1e-4), 1.0));
		grid.sky *= known;
		grid.bounce *= known;
		sunlight *= known;
		vec3 albedo = surfaceColorAt(uv, world, normal, dist, original);
		vec3 day;
		if (prisma.sunAvailable) {
			// Without shadows, or while they fade, the sun is where the sky is
			bool shadowed = prisma.shadowAvailable && options.shadows;
			vec3 sun = mix(vec3(grid.sky), shadowed ? sunlight * smoothstep(0.0, 0.02, grid.sky) : sunlight * grid.sky, strength);
			day = direct * directGain(a) * share * sun +
				skyTint * (1.0 - share) * occlusion * options.sky_light * fillGain * grid.sky;
			day *= dayTint(a) * toLinear(min(prisma.dayLight, vec3(1.0)) * faceShade(normal));
			// It is for the shade: in the sun it hardly shows
			float shade = 1.0 - 0.7 * saturate(luminance(sun) * strength);
			// and under the open sky, the sky already lights it
			shade *= mix(1.0, 0.35, smoothstep(0.15, 0.6, grid.sky));
			day += grid.bounce * (options.bounce * shade * occlusion);
		} else {
			day = mulNatural * toLinear(gbufferSkyLight(uv) * prisma.dayLight);
		}
		// Lamps that the grid doesn't know: Luanti's light
		vec3 lamps = mix(mulTorch * toLinear(vec3(blockLevel)), grid.lamps * options.torch_brightness * LAMP_LEVEL *
			torchFlicker(world) * mix(0.6, 1.0, occlusion), grid.known);
		if (relief.normal != normal && luminance(lamps) > 1e-4)
			lamps *= reliefShade(normal, relief.normal, lampsFrom(world, normal));
#if defined(PRISMA_LAMP_SHADOWS) && defined(AURORA_GRID)
		if (prisma.lampShadowCount > 0)
			lamps *= pastEntities(world, normal);
#endif
		base = mix(base, mix(original, albedo * withSky(day, lamps), receives), grid.use);
	}

	// ---- Leaves and grass let the sun through when seen against it
	if ((kind == PRISMA_MAT_LEAVES || kind == PRISMA_MAT_PLANTS) && options.foliage > 0.0) {
		float against = pow(saturate(dot(dir, L)), 3.0);
		vec3 through = vis * dye * share * natural * (0.12 + against * 1.4);
		// Light through a leaf: a deeper, warmer green
		vec3 leaf = original * mix(vec3(1.0), vec3(1.05, 1.1, 0.7), 0.5);
		base += leaf * direct * through * options.foliage * mix(1.0, 0.8, a.overcast);
	}

	// ---- Satin finish: direct light only; not on light sources, liquids or plants
	// (`reached`: a fading shadow still hides the sun)
	float sunlit = luminance(reached) * smoothstep(0.0, 0.3, share) * natural;
	if (options.satin > 0.0 && sunlit > 0.001 && hasNormal && !liquid && kind != PRISMA_MAT_LEAVES &&
		kind != PRISMA_MAT_PLANTS) {
		vec3 sun = a.directLight * satinSun(dir, relief.normal, L) * reached * share;
		// The sky's sheen too, where the sky is seen
		vec3 sky = satinSky(a, dir, relief.normal) * occlusion * smoothstep(0.2, 0.9, gbufferSkyLight(uv)) * sunlit;
		float satin = options.satin;
#ifdef PRISMA_SURFACES
		if (gbufferSurface(uv) == PRISMA_SURFACE_CLOTH)
			satin = 0.0;
#endif
		base += (sun + sky) * satin * receives;
	}

	// ---- Under the water: caustics where the sun reaches
	if ((underwater() || waterLevel > world.y) && hasNormal && options.caustics > 0.0) {
		vec2 p = world.xz - L.xz / max(L.y, 0.2) * world.y;
		float sunk = underwater() ? 1.0 : smoothstep(0.0, 0.6, waterLevel - world.y);
		vec3 here = lit * share * natural * max(dot(normal, L), 0.0) * (1.0 - smoothstep(6.0, 32.0, dist));
		base *= 1.0 + caustics(p, prisma.frameTimeCounter) * options.caustics * 2.5 * sunk * here;
	}

	return mix(behind, base, clarity);
}

#ifdef AURORA_LAYERS
// The light on glass or water at `player` (linear). `banks`: Luanti's, of
// the sky and of lamps
vec3 layerLight(Atmos a, vec3 player, vec3 normal, vec2 banks, GridLight grid)
{
	vec3 world = player + prisma.cameraPosition;
	vec3 day = vec3(0.0);
	float level = banks.x / faceShade(normal);
	if (prisma.sunAvailable && level > 0.0) {
		float strength = prismaLuantiShadowStrength(1.0);
		float share = a.directShare * saturate(strength * 2.0);
		// (the light comes through from the other side too)
		float sun = smoothstep(0.0, 0.5, abs(dot(normal, a.lightDir))) * hardShadow(player + normal * 0.05) *
			cloudShadow(world, a.lightDir, 1);
		sun = mix(level, sun * smoothstep(0.0, 0.2, level), strength);
		vec3 sky = mix(vec3(1.0), normalizeLum(mix(a.horizon, a.zenith, normal.y * 0.5 + 0.5) + vec3(1e-4)), 0.4);
		day = normalizeLum(a.directLight + vec3(1e-5)) * 1.2 * directGain(a) * share * sun +
			sky * (1.0 - share) * options.sky_light * mix(0.5, 0.85, a.day) * level;
		day *= dayTint(a) * toLinear(min(prisma.dayLight, vec3(1.0)));
	} else if (inEnd()) {
		vec3 to = normalize(vec3(0.0, EYE_HEIGHT, 0.0) - endPoint(world));
		day = eyeLightAt(player, vec3(0.0)) * abs(dot(normal, to)) * 2.0 + endAmbient(endPoint(world), normal);
	} else {
		day = toLinear(banks.x * prisma.dayLight);
	}
	vec3 lamps = mix(vec3(1.0), normalizeLum(TORCH), options.torch_warmth) * toLinear(vec3(banks.y)) * options.torch_brightness;
	lamps = mix(lamps, grid.lamps * options.torch_brightness * LAMP_LEVEL, grid.use * grid.known);
	return withSky(day, lamps);
}
#endif

#endif
