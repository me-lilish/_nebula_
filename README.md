# Junior Astronaut Mission

*by Team \_nebula\_*

A space-station game for children, made for **NASA Space Apps Challenge 2026** (Boumerdès, Algeria). You help Vulcan, a young astronaut, keep a Moon station alive: fix life support, air, dust and radiation systems through kid-friendly mini-games, learn a real space fact after each one, and survive the storm finale.

**▶ [Play it in your browser](https://me-lilish.github.io/_nebula_/)**

**⬇ [Download for Windows or Android](https://github.com/me-lilish/_nebula_/releases/latest)**

🎬 [Watch the 30-second video](media/game-demo.mp4)

## Features
- 8 days on the Moon, one life-support system each: human needs, dust, water, food, waste, air, power and radiation
- A realistic astronaut's day: meals, a lesson, free time and bed at set times, with surprise repairs
- 20 stations, 17 station mini-games and 6 outdoor jobs on the Moon
- Low-gravity jumps, 12 Moon rocks to find, 8 stickers and endless free play after Day 8
- Original music for every place and mood, and a sound for every action
- English and **Arabic** (right-to-left layout), English read-aloud for young players
- Saves progress, works on phones and tablets (big touch targets)
- Built with **LÖVE (Lua)** for Windows, Android and iOS, plus a web build that runs in the browser
- Automated tests (`tests/`, 22 test files)

## Testing with children
We played the game with school classes of different ages. Younger children understood and navigated it fastest, while high-school students and older players were less engaged, so we focused the design on children up to high-school age.

## Team & how it was made
Our team is called **\_nebula\_**, which is where this repository's name comes from.

I assembled the team (Algeria + Bahrain) in under a week, led it during the hackathon and built the game with AI-assisted coding, based on my teammates' research. Character art uses LÖVE2D; some hackathon-time art was AI-generated and is being replaced with original artwork by our designer.

## Run it
- LÖVE 11: `love .` in this folder
- Tests: `lua5.1 tests/run_all.lua`
- Web build: `python tools/build_web.py`
- Android build: `python tools/build_android.py` (see below)

## Project structure
| Path | What |
|---|---|
| `main.lua`, `conf.lua` | Game entry point and LÖVE settings (must stay in the root) |
| `src/` | Game code: stations, systems (air, dust, radiation, crew), mini-game puzzles, rendering, UI, Arabic/English text |
| `assets/` | Images, sounds and fonts |
| `tests/` | Automated tests (`lua5.1 tests/run_all.lua`) |
| `tools/` | Scripts that build the assets, the web version and the Android app |
| `media/` | 30-second game video and the QR code that opens the browser version |
| `.github/workflows/` | Automatic tests, and the iPhone / iPad build that plays every mini-game |

## Phone apps (Android and iPhone)

The phone apps are the same LÖVE game as on the PC, running on LÖVE's official
native engine for Android and iOS (not a web page). Same code, art, sound and
saves; touch controls are on from the start, Read Aloud is PC & web only.

**Android** (`.apk`), built on Windows:

    python tools/build_android.py build/JuniorAstronaut.apk

Needs Java, Android SDK build-tools 34, LÖVE's `love-11.5-android-embed-norecording.apk`
and apktool (paths at the top of the script). Signed with a local test key;
a release needs its own key (`NEBULA_KEYSTORE`, `NEBULA_KEY_PASS`).

**iPhone / iPad**: built on a GitHub cloud Mac by `.github/workflows/ios.yml`
(run it from the Actions tab). It builds for the iPhone simulator, runs the
game there and saves screenshots. Installing on real iPhones or the App Store
needs an Apple Developer account for signing.
