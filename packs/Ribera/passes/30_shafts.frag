// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma target shafts

void main()
{
	float depth = texture(depthTex, texcoord).r;
	vec3 end = isSky(depth) ? eyeDirection(texcoord) * 400.0 : playerPosition(texcoord, depth);
	float far = length(end), reach = min(far, prisma.shadowDistance * 0.9);
	int n = options.profile == PROFILE_LOW ? 6 : options.profile == PROFILE_MEDIUM ? 10 : 18;
	float off = fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
	vec3 L = prisma.lightDirection, side = normalize(vec3(L.z, 0.0, -L.x) + vec3(1e-4, 0.0, 0.0));
	float lit = 0.0;
	for (int i = 0; i < n; i++) {
		vec3 p = end / far * reach * (float(i) + off) / float(n);
		// Not in the shadow of the player, a smudge opposite the sun
		vec3 q = p - L * dot(p, L);
		if (dot(p, L) < 0.0 && dot(q, q) < 4.0)
			p += side * (dot(q, side) < 0.0 ? -2.0 : 2.0);
		vec3 s = shadowCoord(p);
		lit += prisma.shadowAvailable && all(greaterThan(s, vec3(0.0))) && all(lessThan(s, vec3(1.0))) ? prismaShadowTap(shadowTex, s.xy, s.z) : 1.0;
	}
	fragColor = vec4(lit / float(n), far, 0.0, 1.0);
}
