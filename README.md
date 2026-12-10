# Junior Astronaut Mission

A space-station game for children, made for **NASA Space Apps Challenge 2026** (Boumerdès, Algeria). You help Vulcan, a young astronaut, keep a Moon station alive: fix life support, air, dust and radiation systems through kid-friendly mini-games, learn a real space fact after each one, and survive the storm finale.

**▶ [Play it in your browser](https://me-lilish.github.io/_nebula_/)**

## Features
- 19 stations, 17 station mini-games and 6 outdoor jobs on the Moon
- English and **Arabic** (right-to-left layout), English read-aloud for young players
- Saves progress, works on phones and tablets (big touch targets)
- Two versions: the original **LÖVE (Lua)** game + web build, and a native **Godot 4** port for Android/iOS that must match the Lua game exactly
- Automated tests for both versions run on every push (GitHub Actions)

## Testing with children
We played the game with school classes of different ages. Younger children understood and navigated it fastest, while high-school students and older players were less engaged, so we focused the design on children up to high-school age.

## Team & how it was made
I assembled the team (Algeria + Bahrain) in under a week, led it during the hackathon and built the game with AI-assisted coding, based on my teammates' research. Character art uses LÖVE2D; some hackathon-time art was AI-generated and is being replaced with original artwork by our designer.

## Run it
- LÖVE 11: `love .` in this folder
- Tests: `lua5.1 tests/run_all.lua`
- Native version: see `native/README.md`
