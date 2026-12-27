// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#include "wet.glsl"
#include "colour.glsl"
#include "noise.glsl"
#include "hour.glsl"
#include "dome.glsl"
#include "haze.glsl"

void main()
{
	vec4 seen = texture(colorTex, texcoord);
	vec3 c = fromScreen(seen.rgb);
	float depth = texture(depthTex, texcoord).r;
	vec3 d = eyeDirection(texcoord);
	bool sky = isSky(depth);
	if (!sky && !isWater(texcoord)) {
		float hid = 0.0, all_ = 0.0, far = length(playerPosition(texcoord, depth));
		for (int i = 0; i < 4; i++) {
			vec2 s = texture(shade, texcoord + (vec2(i & 1, i >> 1) * 2.0 - 1.0) * 1.5 * prisma.texelSize).rg;
			float w = 1.0 / (0.02 + abs(s.g - far) / far);
			hid += s.r * w;
			all_ += w;
		}
		c *= mix(1.0, hid / all_, smoothstep(90.0, 60.0, far) * 0.9);
	}
	if (prisma.liquidColor.a > 0.0) {
		float far = sky ? 60.0 : length(playerPosition(texcoord, depth));
		vec3 deep = vec3(0.075, 0.090, 0.045) * grey(hourAbove() + hourSun() * 0.4) * hourScale();
		fragColor = vec4(toScreen(mix(deep, c * vec3(0.75, 0.85, 0.6), exp(-far * 0.11))), 1.0);
		return;
	}
	if (prisma.skyHidden) {
		fragColor = vec4(toScreen(c), 1.0);
		return;
	}
	float lit = 0.0, all_ = 0.0, far = sky ? 400.0 : length(playerPosition(texcoord, depth));
	for (int y = -1; y <= 1; y++)
		for (int x = -1; x <= 1; x++) {
			vec2 s = texture(shafts, texcoord + vec2(x, y) * 4.0 * prisma.texelSize).rg;
			float w = 1.0 / (0.05 + abs(s.g - far) / far);
			lit += s.r * w;
			all_ += w;
		}
	lit /= all_;

	const float TALL = 26.0;
	float y0 = max(prisma.cameraPosition.y, -20.0), slope = abs(d.y) < 1e-3 ? 1e-3 : d.y;
	float reach = sky ? 2500.0 : far;
	float thick = 0.0060 * hourMist() * exp(-max(y0 - 2.0, 0.0) / TALL) * TALL / slope * (1.0 - exp(-clamp(reach * slope / TALL, -12.0, 60.0)));
	thick += 0.0007 * hourMist() * (sky ? min(900.0, 70.0 / max(d.y, 0.01)) : min(reach, 900.0));
	vec3 keep = exp(-thick * vec3(0.92, 1.0, 1.12));
	float shut = sky ? 0.0 : mix(hourShut(), 1.0, smoothstep(-0.01, 0.03, d.y));
	vec3 low = domeLow(d, 0.05, shut);
	vec3 haze = hazeSee(low) * 0.92 + hourAbove() * 0.10;
	float high = smoothstep(0.08, 0.35, prisma.lightDirection.y);
	haze = mix(haze, grey(haze) * vec3(1.05, 1.02, 0.90), 0.55 * high);
	float c0 = dot(d, prisma.lightDirection);
	const float g = 0.68;
	float phase = 0.0796 * (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * c0, 1.5);
	phase *= 1.0 - shut * (1.0 - high);
	haze = haze * mix(0.55, 1.0, lit) + hourSun() * (min(phase, 0.55) * mix(0.12, 1.5, high) + 0.02) * lit * lit * vec3(1.03, 1.0, 0.90);
	float open_ = sky ? 1.0 : isWater(texcoord) ? gbufferSkyLight(texcoord) : seen.a;
	open_ = max(open_, hourOpen() * smoothstep(2.0, 12.0, far));
	haze *= smoothstep(0.0, 0.45, open_);
	c = mix(haze * hourScale(), c, keep);
	if (!sky) {
		float end = far / max(prisma.fogDistance, 1.0);
		c = mix(c, hazeSee(low) * hourScale(), smoothstep(0.62, 0.97, end));
		c = mix(c, hazeSee(domeLow(d, 0.05, 0.0)) * hourScale(), smoothstep(0.90, 1.0, end)); // what loads there is not seen to come
	}
	fragColor = vec4(toScreen(c), 1.0);
}
