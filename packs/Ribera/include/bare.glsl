// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// The sky without its clouds
vec3 bareSky(vec3 d, vec3 sun, float dust)
{
	return duskSky(clearSky(d, sun, dust) * 1.9, d, sun, duskNow(sun.y)) + nightSky(d, prisma.moonDirection, nightNow(sun.y));
}
