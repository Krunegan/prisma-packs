// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// The air, the glow and Aurora's image: ACES per channel, vibrance, a soft S and a warm and cool split
#include "common.glsl"
#include "air.glsl"
#include <prisma/color.glsl>
#include <prisma/noise.glsl>

vec3 aces(vec3 c)
{
	c = mat3(0.59719, 0.07600, 0.02840, 0.35458, 0.90834, 0.13383, 0.04823, 0.01566, 0.83777) * c;
	c = (c * (c + 0.0245786) - 0.000090537) / (c * (0.983729 * c + 0.4329510) + 0.238081);
	return clamp(mat3(1.60475, -0.10208, -0.00327, -0.53108, 1.10813, -0.07276, -0.07367, -0.00605, 1.07602) * c, 0.0, 1.0);
}

void main()
{
	vec4 scene = texture(colorTex, texcoord);
	vec3 c = toLight(scene.rgb);
	float depth = texture(depthTex, texcoord).r;
	bool rim = isSky(depth);
	// Smooth edges mix what is far with the sky: they need its air too
	for (int k = 0; rim && isSky(depth) && k < 4; k++)
		depth = texture(depthTex, texcoord + (k < 2 ? vec2(k * 2 - 1, 0) : vec2(0, k * 2 - 5)) / prisma.viewSize).r;
	if (!isSky(depth)) {
		vec3 place = playerPosition(texcoord, depth);
		float sky = rim ? 1.0 : smoothstep(0.0, 0.5, scene.a);
		// Water and creatures don't tell it: down in a cave the grid does
		if (sky > 0.0 && stateAt(EYE).g < 0.95)
			sky = min(sky, skyThere(place + prisma.cameraPosition - normalize(place) * 0.7));
		vec4 air = airTo(place, sky);
		c = c * air.a + air.rgb;
	}
	c = c * (1.0 - options.bloom) + texture(glow1, texcoord).rgb;
	c = prismaToSrgb(aces(c * exp2(options.exposure + 0.5 + (options.auto_exposure ? stateAt(EYE).r : 0.0))));
	float amount = options.vividness, grey = greyOf(c);
	c = clamp(mix(vec3(grey), c, 1.0 + 0.45 * amount * (1.0 - smoothstep(0.0, 0.6, mostOf(c) - leastOf(c)))), 0.0, 1.0);
	c = mix(c, c * c * (3.0 - 2.0 * c), 0.35 * amount);
	c *= mix(vec3(1.0), mix(vec3(0.975, 1.0, 1.04), vec3(1.03, 1.0, 0.965), smoothstep(0.15, 0.85, greyOf(c))), amount);
	c = (c - 0.45) * options.contrast + 0.45;
	c = clamp(mix(vec3(greyOf(c)), c, options.saturation), 0.0, 1.0);
	vec2 off = (texcoord - 0.5) * vec2(prisma.viewSize.x / prisma.viewSize.y, 1.0);
	c *= mix(1.0, smoothstep(1.2, 0.15, dot(off, off)), options.vignette);
	fragColor = vec4(c + (prismaIGN(gl_FragCoord.xy) - 0.5) / 255.0, 1.0);
}
