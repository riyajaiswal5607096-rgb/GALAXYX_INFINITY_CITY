======================================================================
  GALAXYX: INFINITY CITY — One Universe. Four Heroes. Infinite Battles.
  Windows Release Package Guide (Version 1.0)
======================================================================

SYSTEM REQUIREMENTS
-------------------
* OS: Windows 10 / Windows 11 (64-bit)
* Graphics: Intel(R) UHD Graphics 620 or newer with Vulkan 1.3 support
* Display: 1280 x 720 (Recommended primary resolution)
* Storage: ~150 MB free disk space

INCLUDED FEATURES
-----------------
* 4 Original Playable Superheroes:
  - HeroNova (Balanced Tactical Energy Specialist - Energy Blast)
  - Volt Striker (High-Speed Sprinter - Thunder Strike AoE)
  - Frost Guardian (Heavy Tank Defender - Frost Shield 65% Mitigation)
  - Shadow X (Stealth Assassin - Shadow Cloak Invisibility)
* 4 Complete Playable Modes + Training Arena:
  - Six-Crystal Story Campaign (6 Connected Missions across 2 Districts)
  - City Free Roam (Central Plaza, Quantum Industrial Docks, Boss Arena)
  - Alien Invasion Survival (Escalating Enemy & Boss Waves)
  - Guardian Showdown 2P (Local Split-Screen 1v1 PvP)
  - Hero Training Arena
* Progression, Suits, Arsenal & Offline Leaderboards:
  - XP & Leveling system, 20 Hero Suits, 12 Weapon Skins, 8 PvE Upgrades
  - 6 Energy Crystals, 10 Achievements, Top-10 Offline Leaderboards
  - Resilient atomic save system with automatic backup recovery

EXPORT & LAUNCH INSTRUCTIONS
----------------------------
1. Running with Godot 4.7.2 + Exported Pack (.pck):
   - Launch Godot_v4.7.2-stable_win64.exe --main-pack GALAXYX_INFINITY_CITY.pck
   - Or run PLAY_GALAXYX.bat (if present alongside Godot 4.7.2 runtime).
2. Generating a Standalone Single-Folder Windows .exe:
   - Godot 4.7.2 Standard export templates must be installed at:
     %APPDATA%\Godot\export_templates\4.7.2.stable\
   - Open project.godot in Godot 4.7.2 -> Project -> Export -> Windows Desktop
     -> Export Project (or CLI: --export-release "Windows Desktop").

GRAPHICS TIPS FOR INTEL UHD GRAPHICS 620
----------------------------------------
* Medium Quality (Default): 1280x720, MSAA 2X, Orthogonal Shadows (~28.8-39.2 FPS).
* Low Quality (Max FPS): Disables MSAA & shadows and uses 0.85x render scale
  for up to ~67.0 FPS on integrated GPUs. Toggle live anytime via Esc -> Settings.

SAVE FILE LOCATION
------------------
Local saves, settings, progression, and leaderboards are stored at:
%APPDATA%\Godot\app_userdata\GALAXYX INFINITY CITY\
