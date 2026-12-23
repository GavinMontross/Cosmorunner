<div align="center">

# CosmoRunner

**A fast-paced 2D sci-fi action-roguelite extraction platformer built in Godot 4.**

![Godot 4](https://img.shields.io/badge/Engine-Godot_4-478CBF?style=flat-square&logo=godotengine&logoColor=white)
![GDScript](https://img.shields.io/badge/Language-GDScript-355570?style=flat-square)
![Genre](https://img.shields.io/badge/Genre-Action_Roguelite-00B4D8?style=flat-square)
![Platform](https://img.shields.io/badge/Platform-Windows_%7C_macOS-222222?style=flat-square)

*Created by **Gavin Montross***

</div>

---

## Download

Grab the latest standalone build from [GitHub Releases](https://github.com/GavinMontross/Cosmorunner/releases/latest):

| Platform | Architecture | Download |
| :--- | :--- | :--- |
| **Windows** | x86_64 | [**CosmoRunner-Windows.exe**](https://github.com/GavinMontross/Cosmorunner/releases/latest/download/CosmoRunner-Windows.exe) |
| **macOS** | Universal (Apple Silicon & Intel) | [**CosmoRunner-macOS.dmg**](https://github.com/GavinMontross/Cosmorunner/releases/latest/download/CosmoRunner-macOS.dmg) |

> **Auto-Update:** Starting from `v1.1.0`, you can check for and install future releases directly from the main menu.

<details>
<summary>First-launch notes (Windows SmartScreen &amp; macOS Gatekeeper)</summary>

Because these standalone indie builds are not signed with a paid Microsoft Authenticode or Apple Developer ID certificate, your OS may prompt you on first launch:

- **Windows:** Double-click `CosmoRunner-Windows.exe`. If Windows Defender SmartScreen appears, click **More info** → **Run anyway**.
- **macOS:** Open `CosmoRunner-macOS.dmg` and drag `CosmoRunner.app` into **Applications**. On first launch, right-click `CosmoRunner.app` → **Open** (or allow it under **System Settings → Privacy & Security → Open Anyway**). If macOS still reports the app as damaged due to quarantine flags, run:
  ```bash
  xattr -cr /Applications/CosmoRunner.app
  ```

</details>

## Overview

Drop from your starship onto hostile alien worlds, fight through procedurally generated sectors, stack game-changing relics, and deflect incoming fire with your Energy Parry. Defeat each planet's boss to make the call: **extract with your gold** to upgrade your ship, arsenal, and suits—or **push deeper** into escalating endless loops for higher multipliers and bigger bounties.

## Key Features

### 3 Planets & Procedural Generation
- **Aether Caverns** — Subterranean crystal and nebula caverns (9 biomes).
- **Verdant Frontier** — Overgrown forest plains, twilight woods, and underground mines (3 biomes) with unique forest enemies.
- **Helios Sci-Fi Lab** — Orbital research wings and reactor cores (2 biomes) with metallic catwalks and laser hazards.
- **Autotiled Sectors & Environmental Hazards** — Rooms are generated with neighbor-based 9-slice autotiling, breakable crates, falling stalactites, milestone Treasure/Armory choice rooms, and planet-specific boss arenas.

### Fast-Paced Combat & Energy Parry
- **Responsive Mobility** — Tight platforming with jetpack boosts, wall-slides, directional dashes, and drop-through one-way platforms.
- **Energy Parry** — Time a right-click deflect to reflect enemy projectiles back at `2.2×` speed (piercing shields), stagger melee attackers, refund your dash, and negate 100% of incoming damage.
- **Combo Streak & Critical Hits** — Chain kills and parries to climb the live `D → SS` combat combo rank alongside a cracking-heart Revita-style HUD, crisp hitstop, and slow-mo ragdoll mission debriefs on death.

### Arsenal, Relics & Synergy Evolutions
- **4 Unlockable Primary Weapons** — *Pulse Blaster*, *Nova Scattergun*, *Volt Rail-Lance*, and *Hyper-Viper SMG*.
- **16 Stackable Relics (with Visible Gear)** — Claimed relics visibly attach to your astronaut sprite and span four rarities (`Common`, `Rare`, `Epic`, `Legendary`), including *Tesla Coil*, *Prism Splitter*, *Railgun Core*, *Mirror Lens*, *Seeker Chip*, *Nova Rounds*, *Soul Leech*, *Deadeye Visor*, *Bloodlust Core*, and the auto-firing *Sentinel Drone*.
- **4 Synergy Evolutions** — Pair key relics to unlock transformative evolutions:
  - **Swarm Matrix** (*Prism Splitter* + *Seeker Chip*) — Extra homing missiles & hyper tracking.
  - **Storm Nova** (*Tesla Coil* + *Nova Rounds*) — Explosions arc chain lightning.
  - **Prism Rail** (*Railgun Core* + *Mirror Lens*) — Wall bounces deal +50% damage.
  - **Immortal Vanguard** (*Soul Leech* + *Kinetic Capacitor*) — Parries emit shockwaves & boost combo.

### Bosses, Extraction & Endless Loops
- Randomized boss encounters featuring **Void Titan**, **Spirit Boxer**, and themed boss variants with arena-aware movement.
- After defeating a boss, choose to **Extract** and bank 100% of your run gold or **Keep Going** into the next loop with tougher enemies and higher reward multipliers.
- Falling in combat triggers a run debrief and salvages **25%** of your unbanked gold back to the ship vault.

### Upgradeable Starship Hub & Meta-Progression
- **Expandable Ship Hull (`MK-I` → `MK-II` → `MK-III`)** — Upgrade the hub vessel itself with framed space viewports, engine plumes, a dedicated Warp Rift console, and an interactive **Astrogation Holotable** featuring a holographic planet preview and hyperspace jump animation.
- **6 Permanent Upgrades** — *Calibrated Barrel*, *Reflex Capacitor*, *Kinetic Boots*, *Cargo Magnet*, *Aegis Defiance* (once-per-run revive at 50% HP), and *Drop-Pod Armory* (start runs with free relics).
- **5 Bespoke Suit Variants** — *Standard EVA*, *Crimson Vanguard*, *Obsidian Stealth*, *Emerald Void*, and *Solar Prestige*, each with its own custom spritesheet, matching HUD visor portrait, and thruster/blaster palette.
- **Pilot XP & Bounty Contracts** — Persistent account leveling and auto-refilling combat bounties for steady rewards every run.

## Controls

| Action | Binding |
| :--- | :--- |
| Move Left / Right | `A` / `D` |
| Jump / Jetpack Boost | `Space` |
| Drop Through Platform | `S` / `↓` |
| Dash | `Shift` |
| Fire Weapon | `Left Mouse Button` |
| Energy Parry | `Right Mouse Button` |
| Interact (Terminals, Chests, Warp) | `E` |
| Pause / Settings | `Esc` |

## Project Structure

```text
CosmoRunner/
├── Assets/        # Sprites, suit variants, UI theme/icons, VFX, tiles & audio
├── Scenes/        # Menu, Hub, HUD, PauseMenu, Enemies, ProceduralLevel & handcrafted rooms
├── Scripts/       # Core gameplay, AI, procedural generator, audio manager & UI controllers
├── Shaders/       # Visual shaders
├── Tilesets/      # Biome-specific Godot 4 tileset resources
├── export_presets.cfg
└── project.godot
```

## Getting Started

1. Clone the repository:
   ```bash
   git clone https://github.com/GavinMontross/Cosmorunner.git
   ```
2. Open `CosmoRunner/project.godot` in **Godot 4** (developed on Godot 4.7).
3. Press **F5** (Play) to launch from the main menu.

## Credits

<details>
<summary>Asset & Audio Packs</summary>

- **Space & Cave Backgrounds:** [Ansimuz](https://ansimuz.itch.io/space-background), [Space Spheremaps](https://space-spheremaps.itch.io/pixelart-starfields), [SlashDash Games Studio](https://slashdashgamesstudio.itch.io/simple-cave-background), [Szadi Art](https://szadiart.itch.io/pixel-fantasy-caves)
- **Tilesets, Props & Enemies:** [0x72](https://0x72.itch.io/16x16-robot-tileset), [Admurin](https://admurin.itch.io/free-chest-animations), [Dani Maccari](https://dani-maccari.itch.io/platformer-metroidvania-pixel-items-free-assets), Foozle Science Fiction Lab Tileset, Legacy-Fantasy High Forest 2.3, Spirit Boxer
- **VFX & UI:** [RagnaPixel Particle FX](https://ragnapixel.itch.io/particle-fx), Warped Shooting FX, [Wenrexa UI](https://wenrexa.itch.io/ui-different02)
- **Audio & SFX:** Halftone SFX Pack, RPG Essentials SFX, Freesound, Pixabay, Soundsnap

</details>
