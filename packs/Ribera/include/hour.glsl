// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// The light of the hour, worked out once a frame in passes/03_hour.frag
vec3 hourSun() { return texelFetch(hour, ivec2(0, 0), 0).rgb; }
vec3 hourAbove() { return texelFetch(hour, ivec2(1, 0), 0).rgb; }
vec3 hourAround() { return texelFetch(hour, ivec2(2, 0), 0).rgb; }
vec3 hourBelow() { return texelFetch(hour, ivec2(3, 0), 0).rgb; }
float hourScale() { return texelFetch(hour, ivec2(4, 0), 0).r; }
float hourEye() { return texelFetch(hour, ivec2(4, 0), 0).g; }
float hourOpen() { return texelFetch(hour, ivec2(4, 0), 0).a; } // the camera is in the open
float hourMist() { return texelFetch(hour, ivec2(4, 0), 0).b; }
float hourShut() { return texelFetch(hour, ivec2(0, 0), 0).a; } // trees and hills hide the horizon by the sun
vec4 hourClouds() { return texelFetch(hour, ivec2(7, 0), 0); } // where they start this time; a: frames since, up to 2
