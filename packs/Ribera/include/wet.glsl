// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// The G-buffer has little more than liquids: also those behind trees and hills
bool isWater(vec2 uv)
{
	if (!gbufferLiquid(uv))
		return false;
	vec3 seen = playerPosition(uv, texture(depthTex, uv).r), water = playerPosition(uv, texture(gbufferDepthTex, uv).r);
	return abs(seen.y - water.y) < 0.06 || distance(seen, water) < 0.15 + length(water) * 0.01;
}
