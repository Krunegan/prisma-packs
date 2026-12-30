# Verdigris

Verdigris is a shader pack for Prisma (API 1) set in an endless night. Whatever the time in the game, the world lies in darkness under low clouds that glow green, with a pale moon shining through the gaps. Lamps cast hot pools of warm light, with a wide bloom and halos in the green haze. The ground is wet, and mirror-like puddles reflect the lights. Contrast is high, and the shadows take on the colour of the sky.

It shares its effects with Vesper:

* volumetric clouds, lit green from below;
* volumetric fog with moonbeams and lamp halos;
* soft moon shadows (PCSS), contact shadows and cloud shadows;
* ambient occlusion;
* dynamic weather with rain, rippling puddles, lightning and sound (rain, wind, and near and distant thunder);
* water with waves, refraction, reflections (including land that's off screen) and glinting moonlight;
* underwater fog, light shafts and caustics;
* eye adaptation, bloom, AgX tone mapping, lens fringing, film grain, motion blur and cinematic bars.

Shadows follow Prisma's light source, so the moon moves across the sky with the time in the game, but the light and the sky always stay the same.

How it stays night: Luanti draws each pixel as its texture multiplied by a light level that depends on the time of day. Prisma's G-buffer stores the underlying light values, which don't change with the time, so the pack removes Luanti's lighting and lights the bare surfaces with its own.

Sounds: rain.ogg, thunder_near.ogg and thunder_far.ogg are recordings by Flay Krunegan, also used in Vesper (CC-BY-4.0). wind_storm.ogg is CC0 (see sounds/LICENSE.txt).

Requirements: Prisma 1.0 or later and Luanti 5.17. The sky is always verdigris green, but you can adjust its brightness, the clouds, lights, wet ground, haze and overall look in the settings.

The pack format and GLSL API are documented in docs/shaderpacks.md, included with every Prisma release. To check that the passes compile, run prisma_check Verdigris.
