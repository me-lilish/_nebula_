# Junior Astronaut Mission

*by Team \_nebula\_*

A space-station game for children, made for **NASA Space Apps Challenge 2026** (Boumerdès, Algeria). You help Vulcan, a young astronaut, keep a Moon station alive: fix life support, air, dust and radiation systems through kid-friendly mini-games, learn a real space fact after each one, and survive the storm finale.

**▶ [Play it in your browser](https://me-lilish.github.io/_nebula_/)**

🎬 [Watch the demo video](media/game-demo.mp4)

## Features
- 19 stations, 17 station mini-games and 6 outdoor jobs on the Moon
- English and **Arabic** (right-to-left layout), English read-aloud for young players
- Saves progress, works on phones and tablets (big touch targets)
- Built with **LÖVE (Lua)**, plus a web build that runs in the browser
- Automated tests (`tests/`, 17 test files)

## Testing with children
We played the game with school classes of different ages. Younger children understood and navigated it fastest, while high-school students and older players were less engaged, so we focused the design on children up to high-school age.

## Team & how it was made
Our team is called **\_nebula\_**, which is where this repository's name comes from.

I assembled the team (Algeria + Bahrain) in under a week, led it during the hackathon and built the game with AI-assisted coding, based on my teammates' research. Character art uses LÖVE2D; some hackathon-time art was AI-generated and is being replaced with original artwork by our designer.

## Run it
- LÖVE 11: `love .` in this folder
- Tests: `lua5.1 tests/run_all.lua`
- Web build: `python tools/build_web.py`

## Project structure
| Path | What |
|---|---|
| `main.lua`, `conf.lua` | Game entry point and LÖVE settings (must stay in the root) |
| `src/` | Game code: stations, systems (air, dust, radiation, crew), mini-game puzzles, rendering, UI, Arabic/English text |
| `assets/` | Images, sounds and fonts |
| `tests/` | Automated tests (`lua5.1 tests/run_all.lua`) |
| `tools/` | Python scripts that build the assets and the web version |
| `media/` | Demo video and the QR code that opens the browser version |

