// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// The light on nodes and things, as Aurora has it. Needs link.glsl and shadow.glsl

// Where the grid's light is ready to be used
float gridUse(vec3 world)
{
	return options.colored_light ? worldFade(world) * smoothstep(40.0, 65.0, prisma.worldAge) : 0.0;
}

float flicker(vec3 world)
{
	float t = prisma.frameTimeCounter, seed = fract(dot(floor(world.xz / 6.0), vec2(0.7548, 0.5698))) * 50.0;
	return 1.0 + (vnoise2(vec2(t * 1.3 + seed, seed)) * 0.6 + vnoise2(vec2(t * 7.0 + seed * 3.0, seed + 9.0)) * 0.4 - 0.5) * 0.09;
}

// `use`: gridUse()
vec3 lampsOn(vec3 world, vec3 normal, float use)
{
	float bank = banks.y;
	if (bank < 0.0005)
		return vec3(0.0);
	// Luanti's, falling with the distance as the grid's does
	vec3 light = mix(vec3(1.0), evenly(TORCH), options.torch_warmth) * (bank * (0.12 + 1.1 * bank * bank));
	if (use > 0.0) {
		vec4 near = worldSample(lampField, world + normal * 0.5);
		vec3 own = near.rgb / max(near.a, 0.05);
		// The grid's reaches further than Luanti's: gone, little by little, where that ends
		float grey = greyOf(own), known = smoothstep(0.0001, 0.001, grey) * use * smoothstep(0.0, 0.45, sqrt(bank));
		if (known > 0.0) {
			float ahead = 0.0;
			if (options.profile > PROFILE_LOW && dot(normal, normal) > 0.5) {
				// Where it grows away from the face, it comes from the front
				vec4 front = worldSample(lampField, world + normal * 1.5);
				float next = greyOf(front.rgb) / max(front.a, 0.05);
				ahead = (next - grey) / (next + grey + 1e-3) * front.a;
			}
			// The eye makes less of big differences in light than there are
			own *= pow(grey + 0.004, -0.33) * (0.9 + 0.5 * tanh(2.6 * ahead)) * 0.6;
			light = mix(light, own * mix(0.55, 1.0, smoothstep(0.1, 1.0, near.a)), known);
		}
	}
	return light * options.torch_brightness * flicker(world);
}

// The dye of the glass between a place and the sun
vec3 sunDye(vec3 world, float faces, float use)
{
	if (use <= 0.0)
		return vec3(1.0);
	vec3 there = worldSample(sunField, world + prisma.lightDirection * min(0.48 / max(faces, 0.05), 1.5)).rgb;
	float most = mostOf(there);
	if (most < 0.02) {
		// At the rim of a patch of sun the nodes say there is none: nearer the glass
		there = worldSample(sunField, world + prisma.lightDirection * 2.0).rgb;
		most = mostOf(there);
	}
	return mix(vec3(1.0), there / max(most, 1e-3), use * smoothstep(0.002, 0.02, most));
}

// In the sun the eye hardly notices lamps; in the shade it does
vec3 withSky(vec3 sky, vec3 lamps)
{
	return sky + lamps / (1.0 + 0.6 * greyOf(sky) / (greyOf(lamps) + 1e-4));
}

// `thin`: leaves and plants; `glass`: lit from both sides; `flows`: lava
vec3 lightOn(vec3 albedo, vec3 place, vec3 normal, vec3 view, bool thin, bool glass, bool flows)
{
	vec3 world = place + prisma.cameraPosition, to = prisma.lightDirection;
	bool flat_ = dot(normal, normal) > 0.01;
	float use = gridUse(world), bank = banks.x, open = greyOf(textureLight(vec3(bank)));
	float cosine = flat_ ? dot(normal, to) : 0.6;
	if (glass)
		cosine = abs(cosine);
	vec4 sunlit = stateAt(SUNLIT);
	float faces = smoothstep(-0.02, 0.22, cosine) * smoothstep(0.0, 0.08, cosine), sun = 0.0;
	vec3 dye = vec3(1.0);
	if (bank > 0.02 && sunlit.a > 0.0 && (faces > 0.0 || thin)) {
		sun = sunReaches(place, glass || (thin && faces <= 0.0) ? vec3(0.0) : normal, max(cosine, 0.05), bank);
		if (sun > 0.0)
			sun *= cloudShade(place);
		if (sun > 0.0)
			dye = sunDye(world + normal * 0.02, max(cosine, 0.3), use);
	}
	vec3 light = sunlit.rgb * mix(vec3(open), dye * (sun * faces), sunlit.a);
	light += mix(stateAt(FILL_DOWN).rgb, stateAt(FILL_UP).rgb, flat_ ? normal.y * 0.5 + 0.5 : 0.75) * open;
	if (flat_)
		light *= dot(normal * normal, vec3(0.415, normal.y < 0.0 ? 0.26 : 1.0, 0.675));
	if (thin && sun > 0.0) {
		// Leaves let the sun through when seen against it
		float against = max(dot(view, to), 0.0);
		light += sunlit.rgb * dye * vec3(1.02, 1.05, 0.85) * (sun * 0.7 * (0.12 + against * against * against * 1.4) * options.foliage);
	}
	vec3 lamps = lampsOn(world, normal, use);
	vec3 seen = albedo * withSky(light, lamps);
	// What shines keeps its own colour
	vec3 shown = sqrt(albedo);
	float most = mostOf(shown), own = flows ? 1.0 : smoothstep(0.6, 0.95, most) * smoothstep(0.6, 0.95, banks.y) *
		smoothstep(0.1, 0.4, (most - leastOf(shown)) / max(most, 1e-3) + 0.15) * (1.0 - open * stateAt(FILL_UP).a);
	return mix(seen, albedo * 1.15, own);
}
