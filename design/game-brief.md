# Game Brief: Tegola

## In your words

"A chill game you can play to relax. Fix rooftops and kill robots."
First-person, single-player, arcade, stylized and cartoon-like — then made
isometric, in a pixel-art style like a cozy autumn cottage diorama. Then:
1920x1080, no avatar for the player, played with the mouse; a start screen and
a settings screen with everything a desktop game needs.

Later: hand-drawn cartoon style throughout ("Ink & lantern"), a finished and
polished feel, and controller support (2026-12-23).

Then, from the RoofBot page in Notion: add the scraps mechanic, and redesign to
its feel and setting (always night, pastel colours, lighting first, a small
wrench cursor, hot-spots that flash yellow, scraps that glow purple,
recognisable enemies). Name stays Tegola.

**Pitch:** A quiet night of fixing roofs and bonking robots.

## Look and references

Hand-drawn ink illustration of a floating village, always at night: navy sky
with stars and a sleeping moon, a warm lantern on every roof, glowing windows.
Terracotta tegole, cream plaster, mint grass. Wobbly ink outlines, flat washes,
hatched shadows, paper grain. Menus are sheets of paper with inked edges.
Broken roofs (hot-spots) flash yellow; scraps glow purple; robots have a red
eye. A music-box lullaby in A minor, crickets, and small wooden and glass sounds.

## First minute

The title screen sits over the slowly drifting village. Press Play: the pointer
becomes a wrench. Yellow hot-spots flash on the roofs. You have no scraps,
so you bonk a robot: it pops into purple scraps, you sweep over them, then hold
on a hot-spot until it patches in mint. Paper notes say which button does each
thing, one step at a time, on the first night only.

## Challenge

Light: keep enough scraps coming in (robots, crates) while robots pry new holes.
No damage, no timer. *(guessed)*

## Core loop

Bonk robots / smash crates → sweep up scraps → hold on a hot-spot to fix it
(3 scraps) → new robot drops in.

## Goal & fail state

Goal: fix every roof. Then the night ends: the robots fly home, the view pulls
back, and a postcard offers the next village, staying a while, or the title. Each
night in a row starts with one more broken roof, up to nine. No fail state: robots
never hurt you. Scraps reset every night; totals are only counted, never spent.

## Features

- The mouse pointer, or a controller's left stick, is the wrench; no avatar
- Controller: aim help settles the wrench on targets, the D-pad hops between
  them, vibration, prompts for Xbox, PlayStation and Nintendo pads
- Camera: right-drag, WASD/arrows, screen edges; wheel zoom
- Scraps: dropped by robots (Scuttler 2, Pryer 4, Bruiser 8) and crates (2);
  picked up by sweeping the cursor over them; a repair costs 3
- Hot-spots: hold the button ~1.2 s to fix; flashing shader (steady with
  Reduce flashing)
- Robots: three kinds (1, 2, 4 bonks), drop in, wander, pry new holes,
  knockback off edges
- Crates on roofs: 2 taps, respawn after 40 s
- Start screen, pause menu, settings (display, sound, controls, accessibility)
- HUD: scrap gems, a tile per roof, robot count, wrench tag, toasts, comic words,
  arrows to roofs out of view
- Ambient life: smoke, blossom, bunnies, fireflies, stars, lanterns; crickets

## Your systems

Camera, wrench picking, controller aiming, scraps, holes and patches, crates, robot kinds and
behaviour, spawning, menus and settings, HUD, night flow and progress, audio. All tuning in
`assets/data/tuning.tres`.

## Keep

The calm, no-pressure feel. The hand-drawn look at night.

## Avoid

Health, damage, timers, fail screens.

## Out of scope

Multiplayer, story, unlocks, a walking avatar, touch controls.

## Build order

1. Village and holes *(done)*
2. Mouse tool and camera *(done)*
3. Robots and spawning *(done)*
4. Start screen, pause, settings, HUD, audio, ambient life *(done)*
5. Scraps, crates, robot kinds, night redesign *(done)*
6. Night endings, next village, controller, hand-drawn art and UI, new sound
   *(done, version 1.1)*
7. Next: playtest tuning with real players
