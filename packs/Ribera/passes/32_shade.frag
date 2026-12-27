// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
#prisma target shade

// How much of what is around a point hides it from the sky
void main()
{
	float depth = texture(depthTex, texcoord).r;
	vec3 p = playerPosition(texcoord, depth);
	float far = length(p);
	if (isSky(depth) || far > 90.0) {
		fragColor = vec4(1.0, 900.0, 0.0, 1.0);
		return;
	}
	vec2 t = prisma.texelSize * 1.5;
	vec3 r = playerPosition(texcoord + vec2(t.x, 0.0), texture(depthTex, texcoord + vec2(t.x, 0.0)).r) - p;
	vec3 l = p - playerPosition(texcoord - vec2(t.x, 0.0), texture(depthTex, texcoord - vec2(t.x, 0.0)).r);
	vec3 u = playerPosition(texcoord + vec2(0.0, t.y), texture(depthTex, texcoord + vec2(0.0, t.y)).r) - p;
	vec3 d = p - playerPosition(texcoord - vec2(0.0, t.y), texture(depthTex, texcoord - vec2(0.0, t.y)).r);
	vec3 n = normalize(cross(dot(u, u) < dot(d, d) ? u : d, dot(r, r) < dot(l, l) ? r : l));
	n *= dot(n, p) > 0.0 ? -1.0 : 1.0;
	float turn = 6.2831853 * fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(0.06711056, 0.00583715))));
	const int N = 8;
	const float WIDE = 1.1;
	vec2 reach = WIDE * 0.5 * vec2(prisma.projectionMatrix[0][0], abs(prisma.projectionMatrix[1][1])) / max(far, 1.2);
	float hidden = 0.0;
	for (int i = 0; i < N; i++) {
		float k = (float(i) + 0.6) / float(N), a = turn + float(i) * 2.3999632;
		vec2 uv = texcoord + vec2(cos(a), sin(a)) * reach * k;
		vec3 v = playerPosition(uv, texture(depthTex, uv).r) - p;
		float q = dot(v, v);
		hidden += max(dot(v, n) - 0.02 - far * 0.0015, 0.0) / (q + 0.05) * smoothstep(WIDE * WIDE * 1.6, 0.0, q);
	}
	fragColor = vec4(clamp(1.0 - hidden * 1.5 / float(N), 0.0, 1.0), far, 0.0, 1.0);
}
