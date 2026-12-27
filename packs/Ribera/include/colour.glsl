// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
vec3 fromScreen(vec3 c) { return pow(max(c, 0.0), vec3(2.2)); }
vec3 toScreen(vec3 c) { return pow(max(c, 0.0), vec3(1.0 / 2.2)); }
float grey(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
float most(vec3 c) { return max(c.r, max(c.g, c.b)); }
