# The Concordance Protocols — Native Godot 4 Forward+ Edition

A dark *Blade Runner 2049* × *Gattaca* × *Half-Life 2* 3D noir adventure built for **Godot 4.3+ Forward+** (native Apple Metal / Vulkan).

## Quick Start on macOS (Apple Silicon / M-Series)
1. Download **Godot 4.3+** (Standard edition, ~100 MB, free & open-source) from [godotengine.org/download](https://godotengine.org/download).
2. Clone this repository:
   ```bash
   git clone https://github.com/yargnad/the-concordance-protocols-godot.git
   ```
3. Open Godot 4 → **Import** → select `project.godot` → press **Play (`Cmd+B` / `F5`)**.

## Key Features
- **Native Forward+ Rendering:** Real-time **SDFGI** Global Illumination, true **Screen-Space Reflections (SSR)** on wet 4th Street asphalt, **SSAO**, **SSIL**, **Volumetric Fog**, ACES Filmic Tonemap, Glow/Bloom, and GPU 3D rain (`GPUParticles3D`).
- **Ang Lee's *Hulk* Live 3-Panel Comic-Book Triptych Cutscenes** (`scripts/TriptychCompositor.gd` + `shaders/comic_triptych.gdshader`): Three live 3D `SubViewport` cameras slice across the screen in `0.1×` slow-motion with diagonal ink gutters, lens-flare slash pop, halftone shadows, and 3 distinct era color grades (triggered on Opening, picking up *The Ego Tunnel*, and unlocking Unit 2B's Time Capsule with code `1147`).
- **Seamless *Half-Life 2*-Style Open World:** Continuous connected District 04 — Jonas's 3F Apartment → Building 04 Hallway & Unit 2B Time Capsule → Open 4th Street Avenue → Bainbridge Books & Unlockable Secret Archive.
- **Hovering R2-D2 × Matrix Sentinel 3B-Model Harmonizer** (`scripts/Harmonizer3B.gd`): Real `CharacterBody3D` collision physics, weighted "weeble-wobble" gyroscopic hover tilt, rotating R2-D2 sensor dome, cyan repulsor ring, and multi-jointed robotic arms.
- **Full Modern Settings Suite (`[P]`):** `LOW`/`MEDIUM`/`HIGH`/`ULTRA` presets, real-time toggles for SDFGI/SSR/SSAO/Volumetric Fog/Bloom, **Invert Mouse Y/X**, **1st/3rd Person (`[V]`)** with wall-safe `SpringArm3D` & **Left/Center/Right Shoulder Offset (`[C]`)**, Evidence Ledger (`[L]`), and accurate live hardware Perf telemetry.
