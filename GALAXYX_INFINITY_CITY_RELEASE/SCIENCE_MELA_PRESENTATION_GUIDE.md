# GALAXYX: INFINITY CITY — Science Mela Presentation & Live Demo Guide

**Tagline:** *One Universe. Four Heroes. Infinite Battles.*  
**Engine & Renderer:** Godot 4.7.2 Standard (GDScript) • Forward+ Vulkan Renderer  
**Target Hardware:** Intel(R) UHD Graphics 620 @ 1280×720

---

## 1. Project Overview for Visitors & Judges

**GALAXYX: INFINITY CITY** is an original third-person 3D sci-fi superhero action game engineered completely in GDScript without commercial gameplay templates or copyrighted superhero assets. It demonstrates real-time 3D rendering, modular spatial cell streaming, physics raycast weapons, multi-state enemy AI, local persistent JSON progression, and split-screen two-player combat running smoothly on standard integrated laptop graphics.

---

## 2. Five-to-Seven Minute Live Science Mela Demo Flow

### Minute 0:00 – 1:00 | 3D Hero Main Menu & Project Vision
- Start at the cinematic **Main Menu** (`MainMenu`) featuring a live 3D Infinity City skyline backdrop, animated full-body 3D hero podium, and subtle sci-fi ambient audio.
- Highlight the live Player Profile badge (`Callsign`, `Level`, `XP Progress Bar`), **PREVIEW NEXT HERO** cycler, and clean keyboard/mouse sci-fi UI.
- Open **Credits** (`CreditsScreen`) briefly to note open CC0/MIT attributions and original design, then click **< BACK TO MAIN MENU**.

### Minute 1:00 – 2:15 | Asymmetric Superhero Roster & 3D Customization
- Click **CHARACTER SELECTION**.
- Spin the **3D Turntable Showcase** across all **4 Original Heroes**:
  1. **HeroNova** — Tactical balanced energy hero (*Energy Blast* `[Q]`).
  2. **Volt Striker** — Agile 12.6 m/s speedster (*Thunder Strike* radial AoE).
  3. **Frost Guardian** — High-HP Cryo tank (*Frost Shield* 65% mitigation).
  4. **Shadow X** — Stealth infiltrator (*Shadow Cloak* optical invisibility).
- Switch suit variants/presets and point out that cosmetic suits preserve fair competitive balance while unlocking through gameplay milestones.

### Minute 2:15 – 3:45 | Infinity City Streaming & Open-World Systems
- Click **PLAY GAME** -> **ENTER INFINITY CITY** (or **CONTINUE CAMPAIGN**).
- Walk from **Central Plaza** across modular neon streets toward **Quantum Industrial Docks**:
  - Point out **CityCell World Streaming**: nearby city blocks load detailed buildings/props while distant blocks render lightweight horizon proxies (~200 MB VRAM total).
  - Point out **Ambient City Life**: pooled hovercar traffic (collision-avoidant) and animated sidewalk pedestrians.
  - Point out **Minimap & Objectives** in the top-right HUD.
  - Switch weapons (`1`–`4`), fire at drones, trigger `[Q]` power, and show enemy shield/attack AI.

### Minute 3:45 – 4:45 | Integrated GPU Optimization Demo (`Esc -> Settings`)
- Press **`Esc`** to freeze gameplay cleanly in the **Pause Menu**.
- Open **SETTINGS (IN-GAME)**: toggle **Graphics Quality** from **Medium** (`2X MSAA`, `1.0` scale, shadows ON) to **Low** (`MSAA Off`, `0.85x` resolution scaling, reduced streaming radius, shadows OFF) and hit **APPLY LIVE** — without reloading the city!
- Highlight the measured hardware benchmark improvement on Intel UHD Graphics 620: switching to Low boosts Quantum Docks frame rate from **28.8 FPS -> 67.0 FPS**.

### Minute 4:45 – 6:30 | Interactive Finale — 2P Guardian Showdown or Survival
- Press `Esc` -> **RETURN TO MODE SELECT**.
- Invite two visitors/judges to test **GUARDIAN SHOWDOWN — 2P SPLIT-SCREEN**:
  - Player 1 uses Mouse + `WASD` (left viewport).
  - Player 2 uses USB Gamepad *or* `Arrow Keys + J/L/K/O/P` on the same keyboard (right viewport).
  - First hero to 5 eliminations brings up the **Match Result Summary**, XP earned, and one-click **REMATCH** button!

---

## 3. Key Technical Talking Points (Judge Q&A)

- **How does a large city run on integrated laptop graphics (`Intel UHD 620`)?**
  - **CityCell Distance Streaming** swaps distant blocks into single-mesh LOD proxies (`full_load_radius`: 75–110 m).
  - **Pooled NPCs & Traffic** cap world instances cleanly (12 vehicles, 16 pedestrians) using squared-distance culling.
  - **AI Line-of-Sight Throttling** caches wall raycasts across 0.14s intervals instead of raycasting every frame.
  - **In-Game Dynamic Resolution & MSAA** (`Low` drops viewport render scale to `0.85` and disables MSAA).
- **How are saves protected against crashes or corruption?**
  - `ProgressionManager` stores `user://player_progression.json` with a mirrored `.bak` backup and schema migration; corrupt primary JSON falls back cleanly to backup data without losing player XP, suits, or achievements.
- **How does fair 2P balance work when PvE upgrades are unlocked?**
  - Ability upgrades in the Arsenal apply only in PvE modes (`Story Campaign` / `Free Roam` / `Survival`) and are strictly disabled (`is_pvp_match = true`) in `Guardian Showdown`.
