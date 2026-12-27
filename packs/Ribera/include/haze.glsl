// SPDX-FileCopyrightText: 2026 Flay Krunegan
// SPDX-License-Identifier: GPL-3.0-or-later
// What the air in front of things takes its colour from: no clouds, which are behind them
vec3 hazeSee(vec3 d) { return textureLod(bareMap, domeAt(d), 0.0).rgb; }
