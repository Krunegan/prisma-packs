// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// noiseMap: 254 texels that repeat, with one more on each side
vec4 drift2(vec2 p) { return textureLod(noiseMap, (fract(p) * 254.0 + 1.0) / 256.0, 0.0); }

float drift3(vec3 p)
{
	float z = floor(p.y);
	vec2 uv = p.xz / 32.0;
	return mix(drift2(uv + z * vec2(0.317, 0.719)).x, drift2(uv + (z + 1.0) * vec2(0.317, 0.719)).x, smoothstep(0.0, 1.0, p.y - z));
}
