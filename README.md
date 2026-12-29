# PomodoroRingPiP

A standalone **iPadOS / iOS Picture-in-Picture (PiP) segmented Pomodoro timer** (`.ipa`) — **compiles on Linux in ~45 seconds** (`arm64`, zero SpringBoard crash risk, zero respring!).

## Features
- **Live Picture-in-Picture floating window** (`AVPictureInPictureController` + `AVSampleBufferDisplayLayer`) that floats over Readest, GoodNotes, Notability, Safari, and any other app.
- **Native PiP controls:** Play/Pause right on the floating window, pinch to resize, drag to any corner, or swipe off-screen to tuck it away.
- **Same full customization as [PomodoroRing](https://github.com/cod-md/PomodoroRing):**
  - 1–16 segments with custom **name**, **color** (swatches, RGB sliders, `#HEX`), **study time**, and **break time**.
  - **Custom proportion/weight** per part (auto-match duration or custom arc size), **clockwise reorder** (`▲ / ▼`), **start rotation** (`0°–360°`), **gap**, **ring thickness**, **fill opacity**, and **study/break visual split**.
- **Adaptive iPad layout** (Split View, Slide Over, Stage Manager, landscape split / portrait stacked).
- **Audio session mixes with other apps** (`AVAudioSessionCategoryOptionMixWithOthers`) so your lectures/music never pause.

## Install
1. Download `PomodoroRingPiP-v1.0.0.ipa` from **[Releases](https://github.com/cod-md/PomodoroRingPiP/releases)**.
2. Install via **TrollStore**, **AppSync Unified (Dopamine)**, **SideStore**, **AltStore**, or **Sideloadly**.
3. Open **PomodoroRing**, customize your circle, tap **Start**, then tap **Float in PiP**!

> Want a **transparent / click-through Apple Pencil overlay** instead? See the companion SpringBoard tweak repo: **[cod-md/PomodoroRing](https://github.com/cod-md/PomodoroRing)**.
