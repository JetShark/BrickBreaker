# BrickBreaker — UEFN 2D Roguelite Game Specification

**Working Title:** BrickBreaker  
**Platform:** Unreal Editor for Fortnite (UEFN) / Fortnite  
**Genre:** Real-time Arcade Brick Breaker with Permanent Meta-Progression (Roguelite)  
**Visual Style:** Full-screen flat 2D Neon / Synthwave Arcade  
**Players:** 1–4 players per server (solo-first instanced boards + shared lobby/leaderboard + between-run spectating)  
**Document Status:** v1.0 Design & Technical Specification

---

## 1. Overview & Design Pillars

**Elevator Pitch:** Drop straight onto a glowing neon Breakout board, move and dash your paddle to power-bump the ball through handcrafted brick formations, harvest **Shards** and **Cores**, and spend them in a permanent meta-upgrade tree between runs. Every run auto-selects a fresh, tier-scaled layout—turning your starter paddle and ball into a chain-lightning, burning, multi-ball, laser-mounted arcade machine.

### Design Pillars
1. **Zero-Friction Start:** Players spawn directly onto a ready, laid-out board with full paddle movement before launching the ball—no mandatory hub walk or layout picker menus blocking play.
2. **Pure Build Power:** There are **no random in-run power-up capsule drops**. All power comes from permanent, Verse-persisted upgrades purchased between runs (Shards & Cores) plus player skill (aim, dash timing, power-bumps).
3. **Snappy 30 Hz-Safe Feel:** Real-time Breakout physics are built specifically around UEFN's ~30 Hz server tick using swept collision math, anti-tunneling sub-steps, and strict per-board entity caps so runs stay crisp and readable across PC, console, and mobile.
4. **Cozy Social Competition:** Up to 4 players run isolated boards simultaneously in one server, competing on live leaderboards and optionally spectating each other's live boards between runs.

---

## 2. Platform Reality Check: Paper2D vs. UEFN

> [!IMPORTANT]
> **Paper2D is not supported in UEFN.** Native Paper2D assets (`UPaperSprite`, `UPaperFlipbook`, `UPaperTileMap`) exist only in standard Unreal Engine and are excluded from UEFN's sandboxed publishing pipeline.

To achieve true 2D sprite/flipbook arcade gameplay in UEFN while preserving the ability to publish to Fortnite, this specification targets **UEFN Scene Graph (Beta, publishing-enabled) + `orthographic_camera_component` + textured quad meshes/flipbook materials + Verse UI**.

| Paper2D Concept | UEFN Scene Graph Equivalent |
| :--- | :--- |
| `UPaperSprite` | Flat quad static mesh (`SM_SpriteQuad`) with unlit/emissive masked or translucent Material Instance (`MI_Sprite_*`) |
| `UPaperFlipbook` | Sub-UV / Flipbook animated material (`M_FlipbookSheet`) driven by material parameter `Time` / `FrameIndex` |
| `UPaperTileMap` | Data-defined brick grid instantiated in Verse from a Scene Graph **Brick Prefab** (`PF_Brick`) |
| Orthographic 2D Camera | Scene Graph Entity with `orthographic_camera_component` locked perpendicular to the 2D board plane |
| Box2D / 2D Physics | Custom deterministic swept 2D physics simulation in Verse (circle vs. AABB) on the board's local XY/XZ plane |
| Enhanced Input / Mouse | Scene Graph Input API (`/Verse.org/Input`) + **Virtual Pointer** system for cross-platform cursor/stick/touch |
| UMG HUD | **Verse UI** widgets (HUD bars, Upgrade Shop, Leaderboard, Spectate overlay) |

*Fallback note:* If native Paper2D becomes a hard requirement in the future, the gameplay, physics, and upgrade sections below remain directly portable to a standalone Unreal Engine 5 project.

---

## 3. Core Game Loop & State Machine

1. **Join:** Player connects and is assigned an isolated board slot (`0..3`). Their persistent profile loads via Verse `<persistable>` storage.
2. **Pre-Launch (Ready):** A level layout is automatically chosen and spawned onto the board (no player picker UI). The ball sits docked on the paddle. The player can freely move the paddle (mouse/pointer, keyboard, or stick) to pick their opening launch position and press **Launch**.
3. **Active Run:** Real-time continuous Breakout. The ball bounces off walls, paddle, and bricks. Player steers bounces via paddle hit-offset, triggers **Dash / Power-Bump** on cooldown, and collects floating Shard/Core pickups (or auto-collects via magnet / clear).
4. **Run End:** Ends immediately when either:
   - **Wave Cleared:** All destructible bricks (excluding Indestructible) reach 0 HP. Awards wave-clear **Core** bonus + auto-collects remaining loot shards. Increments progression **Tier +1**.
   - **All Balls Lost:** Zero active balls remain above the drain line. Player keeps all collected Shards/Cores from the run. Current **Tier** remains unchanged.
5. **Main / Upgrade Screen:** Overlay opens over the player's board slot (or dimmed background). Player spends **Shards** and **Cores** on permanent upgrades, checks the **Leaderboard**, toggles **Music/FX**, optionally opens **Spectate** to watch another active player's board, or clicks **Next Run**.
6. **Optional Save Reset:** Available from the Main / Upgrade screen via a two-step confirmation dialog ("Reset / New Save").
7. **Next Run:** Returns to **Pre-Launch (Ready)** with a freshly auto-selected layout scaled to the player's current Tier.

```mermaid
stateDiagram-v2
    [*] --> LoadingProfile
    LoadingProfile --> PreLaunch: Slot Assigned & Layout Auto-Picked
    PreLaunch --> ActiveRun: Launch Input
    ActiveRun --> WaveCleared: Destructible Bricks == 0
    ActiveRun --> AllBallsLost: Active Balls == 0
    WaveCleared --> UpgradeScreen: Award Clear Cores & Tier + 1
    AllBallsLost --> UpgradeScreen: Keep Collected Loot (Tier Unchanged)
    UpgradeScreen --> Spectating: Select Active Player
    Spectating --> UpgradeScreen: Back / Watched Run Ended
    UpgradeScreen --> ResetConfirm: Reset / New Save
    ResetConfirm --> UpgradeScreen: Cancel or Confirm Reset
    UpgradeScreen --> PreLaunch: Next Run (Auto-Pick New Layout)
```

---

## 4. Controls & Cross-Platform Input

All gameplay inputs run through `/Verse.org/Input` entity subscriptions with explicit priority layering:
- **Priority 100:** Modal dialogs (`ResetConfirm`, disconnect notices)
- **Priority 50:** `UpgradeScreen` / `Leaderboard` / `Spectating` overlay navigation
- **Priority 10:** Active paddle gameplay (`PreLaunch` and `ActiveRun`)

Higher-priority handlers consume inputs so menu clicks never accidentally launch or dash the paddle.

### Control Mapping

| Action | PC (KBM + Mouse) | Console (Controller) | Mobile / Touch |
| :--- | :--- | :--- | :--- |
| **Move Paddle** | **Direct horizontal pointer tracking** (Virtual Pointer X mapped to board X) with automatic fallback to `A`/`D` or `Left`/`Right` arrow velocity when keys are pressed | **Left Stick X** (or D-Pad) velocity-based horizontal movement | Drag/touch Virtual Pointer X |
| **Launch Ball** *(Pre-Launch / Sticky Catch)* | `Left Click` or `Space` | `South Button` (`A`/`Cross`) or `RT` | Tap Launch button / release drag |
| **Dash / Power-Bump** | `Right Click` or `Shift` | `RB`/`LB` or `East`/`West Button` | On-screen Dash button |
| **Quick Menu / Mute** | `Tab` / `M` | `Start` / UI toggle | On-screen HUD icon |

### Input Design Details & UEFN Caveats
- **Hybrid Mouse/Keyboard Switching:** When pointer delta exceeds a tiny deadzone (`> 2 px`), paddle mode smoothly tracks the pointer X position (clamped to board bounds and capped by max paddle speed so it never teleports unfairly past bricks). Pressing `A`/`D`/Arrows switches seamlessly to velocity mode until the mouse moves again.
- **Input Buffering:** Pressing **Dash / Power-Bump** up to `0.12 s` before cooldown finishes buffers the activation.
- **30 Hz Smoothing:** Because server-authoritative Verse ticks around 30 Hz, paddle X targeting uses linear clamping with a responsive follow factor so pointer motion feels crisp without jittering.

---

## 5. Gameplay Mechanics & Physics

### 5.1 Logical Board Space
Each board uses a canonical logical 2D coordinate space mapped cleanly onto a flat 3D plane (local board coordinates in meters/cm, arbitrary visual scale):
- **Aspect Ratio:** Full-screen `16:9` viewport framed as:
  - **Left Sidebar (~18% width):** Tier indicator, Run Score, Combo multiplier & decay meter, Active Balls (`N / 20`), Wave progress bar.
  - **Center Playfield (~64% width):** Logical **`800 × 900` units** (`top-down` origin: `(0, 0)` at top-left, `(800, 900)` at bottom-right), bordered by glowing top/left/right neon walls and an open bottom drain line at `y = 900`.
  - **Right Sidebar (~18% width):** Shards, Cores, Upgrade quick-status icons, Dash cooldown ring, Spectate/Leaderboard/Mute buttons (during idle/between runs).
- **Brick Grid:** `12 columns × 10 rows` maximum layout grid inside the upper `~62%` of the playfield, leaving clear launch & bounce space above the paddle.
- **Paddle Baseline:** Centered horizontally at `y = 820` (top-down logical coords or bottom-up `y = 80`), moving strictly horizontally inside `[wallLeft + paddleHalfW, wallRight - paddleHalfW]`.

### 5.2 Swept Ball Physics (Anti-Tunneling @ 30 Hz)
Standard discrete overlaps fail when upgraded balls move fast. The server simulation runs a **sub-stepped swept circle-vs-AABB** solver every simulation tick:
- **Fixed Step / Sub-stepping:** On each Verse tick `dt` (clamped `dt <= 0.05 s`), compute displacement `d = speed * dt`. Sub-step whenever `d > ballRadius * 0.6` (max 4 sub-steps per tick) so balls can never tunnel through bricks or the paddle even at max speed upgrade.
- **Paddle Bounce Steering:**
  - Normalized hit offset: `u = clamp((ballX - paddleX) / paddleHalfW, -1.0, 1.0)`
  - Bounce angle mapped from `u` across `[-65°, +65°]` relative to straight up (`0°`).
  - Minor additive velocity carry from paddle movement (`±8°` max) when using velocity/dash movement for responsive English.
- **Anti-Stuck / Minimum Slope Rule:** After every wall/brick bounce, clamp `|vy| / speed >= 0.22` (~`12.7°` minimum vertical angle) so balls cannot get trapped bouncing horizontally forever.
- **Speed Progression:** Ball maintains its upgraded base speed, with a subtle run escalation curve (capped at `1.6x` base speed) plus temporary burst speed from **Power-Bump** that decays smoothly back to target speed over `1.5 s`.
- **Ball-vs-Ball Collision:** **Disabled** for gameplay clarity and O(N) performance; balls pass through each other cleanly while overlapping visually with additive glow trails.

### 5.3 Dash / Power-Bump Mechanic
- **Horizontal Dash:** Moves the paddle rapidly in the current movement direction (or toward the pointer if tracking; if stationary, defaults toward the nearest active ball's X position) over `0.15 s` at `~2.8x` normal speed, leaving a neon afterimage trail.
- **Power-Bump Window:** From `0.00 s` to `0.22 s` after triggering Dash/Bump, the paddle glows white-cyan (clear visual telegraph). Any ball struck during this window triggers a **Power-Bump**:
  - Ball damage multiplied by **`2.0x`** (scalable via upgrades) on its next brick hit (or until it returns to paddle, upgradeable).
  - Speed surge **`+35%`** (decays smoothly).
  - Combo counter receives **`+2` bonus stacks**.
  - Triggers brief **hitstop (`~30–40 ms` local visual freeze on hit brick)**, crisp bass thump SFX, and radial shockwave ring VFX.
- **Cooldown:** Base `2.5 s`, reducible via Paddle upgrades.

### 5.4 Sticky/Catch & Paddle Turrets (via Upgrades)
- **Sticky / Catch (Unlockable):** Holding **Launch** (or toggling via upgrade rank) catches the next ball returning to the paddle for up to `1.5 s`, allowing manual repositioning before firing again. Auto-releases when the hold timer expires so play never stalls.
- **Paddle Turrets / Lasers (Unlockable):** Mounted neon cannons on paddle wings that auto-fire vertical plasma bolts on an interval (`base 2.0 s`, reduced by rank). Bolts deal flat damage scaled by upgrade rank and do **not** increment Power-Bump buffs.

### 5.5 Hard Caps & Overflow Rules (30 Hz Server Budget)

| Entity Type | Cap per Board | Max Server-Wide (4 Players) | Overflow Behavior |
| :--- | :--- | :--- | :--- |
| **Active Balls** | **20** | **80** | Extra **Split-on-Hit** or spawn triggers are converted into **instant bonus damage + bonus Shards** on the struck brick (with a crisp `+SPLIT` spark popup) so upgrades never feel wasted. |
| **Turret Projectiles** | **12** | **48** | Oldest bolt recycling / skip fire cycle until a slot frees up. |
| **Floating Loot Shards/Cores** | **40** | **160** | Additional drops merge into the nearest existing shard's value (larger/brighter orb). |
| **Simultaneous VFX Bursts** | **16** | **64** | Pooled ring buffer overwrites oldest minor spark burst first; Explosions/Core pops keep priority. |
| **Chain Lightning Arcs** | **4** | **16** | Throttled visual arcs; damage still resolves cleanly within single-tick cap. |

### 5.6 Anti-Softlock Safeguards
- **Indestructible Bricks** never count toward wave clear.
- **Stuck-Ball Watchdog:** If any ball fails to hit a destructible brick or the paddle for `12 s`, apply a subtle homing nudge (`+10°` vertical bias toward the nearest destructible brick) on its next wall bounce.
- **Floating Loot Auto-Collect:** Any Shards/Cores still falling when the final destructible brick breaks immediately magnetize to the player's bank and count toward run totals.

---

## 6. Brick Types & Level Layout System

### 6.1 v1 Brick Types

| Brick Type | Color / Visual Readability | Behavior | Destructible? | Base Payout |
| :--- | :--- | :--- | :--- | :--- |
| **Normal** | Cyan / Magenta / Violet neon outline + solid translucent core | 1× Tier-scaled HP. Breaks cleanly with shard burst. | Yes | `10` Shards |
| **Multi-HP** | Heavy double-frame amber/orange + **crack overlay states** (100% / 66% / 33%) + optional HP pip | 2–5× Tier-scaled HP. Distinct metallic tick SFX per hit. | Yes | `10 × HP multiplier` Shards |
| **Explosive / Chain** | Pulsing crimson-red hazard border + diagonal chevron icon | On destroy, detonates in a `3×3` brick radius dealing splash damage (triggers chained Explosives sequentially with `0.05 s` stagger). | Yes | `20` Shards |
| **Indestructible** | Desaturated steel-slate chamfered block + subtle grid lock icon | Blocks balls indefinitely (can be deflected around or pierced only if a future pierce-shield rule allows; in v1 **reflects all balls**). Never required for wave clear. | **No** | `0` |
| **Currency / Loot** | Shimmering gold/prism crystal brick + diamond emblem | High value pinata brick. Drops a burst of **Shards** and has a high/guaranteed chance to drop **`1+` Cores**. | Yes | `50` Shards + Core chance |

*(Post-v1 hook: **Boss Brick / Multi-Tile Core** occupying `4×2` cells with weak-point shields and attack telegraphs every 5th Tier.)*

### 6.2 Handcrafted Layout Pool & Automatic Selection
- **Pool Size:** **15–25 handcrafted layouts** at launch (e.g., Classic Wall, Diamond Vault, Twin Pillars, Fortress Gate, Diagonal Ribs, Checker Hazard, Core Ring, Hourglass, Invader, Pinwheel, Pyramid, Corridor, Split Chambers, Zigzag, Crown).
- **Authoring Format:** Compact data-driven definitions in Verse/JSON (`12 × 10` grid codes):
  - `.` = Empty
  - `N` = Normal
  - `M` = Multi-HP
  - `E` = Explosive
  - `I` = Indestructible
  - `L` = Currency / Loot
- **Automatic Selection Rules (No Player Picker):**
  - When a player joins or clicks **Next Run**, the server **automatically picks** the next layout with zero player input or selection prompt.
  - Excludes the player's last `3` played layouts to avoid immediate repeats.
  - Applies **procedural Tier scaling**:
    - Brick HP scales smoothly with Tier (e.g., `BaseHP * (1.0 + 0.18 * (Tier - 1) + 0.02 * (Tier - 1)^1.5)`).
    - **Palette Rotation:** Shifts neon accent palette every Tier band (e.g., Miami Cyan/Pink → Acid Lime/Purple → Solar Amber/Red → Deep Cobalt/Gold).
    - **Modifier Injection (Tier 3+):** Slight probability to promote select `N` bricks to `M`, `E`, or `L` while guaranteeing no destructible brick is ever fully sealed inside `I` bricks (reachability check at generation time).
  - **Tier Change Rule** (tunable balance config):
    - **Wave Cleared:** `Tier += 1`
    - **All Balls Lost:** `Tier` stays unchanged, and a fresh layout is auto-picked so players never get stuck repeating the exact same board.

### Example Layout Definition
```text
# Layout: "Diamond Vault" (12x10)
. . . . L L L L . . . .
. . . M N E E N M . . .
. . M N N N N N N M . .
. I N N M L L M N N I .
. . M N N E E N N M . .
. . . M N N N N M . . .
. . . . I . . I . . . .
. . . . . . . . . . . .
. . . . . . . . . . . .
. . . . . . . . . . . .
```

---

## 7. Economy & Permanent Meta-Upgrade Tree

### 7.1 Dual Currency Model
- **Shards (Primary Currency):** Earned continuously from breaking bricks, combo bonuses, and Loot bricks. Spent on core Ball, Paddle, and Economy/Combo stat upgrades.
- **Cores (Rare / Capstone Currency):** Earned from **Wave Clears** (scaled by Tier: e.g., `3 + floor(Tier * 0.8)` Cores) and rare drops from **Loot bricks**. Spent on Elemental/Proc synergies, Multi-Ball unlocks, Turrets, and high-tier capstones.

> [!NOTE]
> **Strict Rule:** Zero random in-run power-up capsules drop during gameplay. Floating pickups are strictly **Shards** and **Cores** spawned from destroyed bricks.

### 7.2 Reward Formulas
- **Brick Shard Value:** `floor(BaseBrickShards * ShardMultUpgrade * TierRewardScale * ComboMult)`
- **Combo Multiplier:** Each consecutive brick hit without touching the bottom or timing out the decay window increments Combo (`1x` up to `3.0x` max base, raised by Economy upgrades). Power-Bump hits grant `+2` combo stacks.
- **Tier Reward Scale:** `1.0 + 0.20 * (Tier - 1)`
- **Cost Scaling (Standard Nodes):** `round(BaseCost * GrowthRate ^ CurrentRank)` (typically `1.35x`–`1.65x` per rank).

### 7.3 Upgrade Tree Categories (v1 Starter Roster)

#### A. Ball Stats & Multi-Ball
| Upgrade | Currency | Max Rank | Effect per Rank |
| :--- | :--- | :---: | :--- |
| **Kinetic Damage** | Shards | 20 | `+2` base ball damage |
| **Velocity Drive** | Shards | 10 | `+6%` base ball speed |
| **Impact Mass (Size)** | Shards | 5 | `+10%` ball radius (easier brick clips & paddle saves) |
| **Starting Multi-Ball** | Cores | 4 | `+1` extra ball docked/launched at run start (up to 5 starting balls) |
| **Phase Pierce** | Cores | 5 | Ball passes through brick without bouncing when dealing lethal damage (`+1` pierce charge per rank, resets on paddle hit) |
| **Overdrive Crit** | Shards | 10 | `+5%` crit chance (`2.0x` damage + bright gold flash) |

#### B. Paddle Upgrades
| Upgrade | Currency | Max Rank | Effect per Rank |
| :--- | :--- | :---: | :--- |
| **Beam Width** | Shards | 10 | `+8%` paddle width (clamped to max readable width) |
| **Thruster Response** | Shards | 8 | `+10%` keyboard/stick paddle speed |
| **Dash Capacitor** | Shards | 8 | `-0.18 s` Dash/Power-Bump cooldown |
| **Power-Bump Force** | Cores | 5 | `+0.4x` Power-Bump damage bonus & wider bump window (`+0.02 s`) |
| **Mag-Catch (Sticky)** | Cores | 3 | Unlocks catch-and-aim window (`0.8 s` / `1.2 s` / `1.6 s`) |
| **Wing Turrets** | Cores | 5 | Unlocks twin auto-firing lasers; increases fire rate & bolt damage |

#### C. Ball Elemental & Proc Synergies
| Upgrade | Currency | Max Rank | Effect per Rank |
| :--- | :--- | :---: | :--- |
| **Blast Core (Splash)** | Cores | 5 | Hits deal `25%–80%` splash damage in a small radius around impact |
| **Arc Conduit (Chain Lightning)** | Cores | 5 | `15%–45%` chance on hit to arc lightning to `1–3` nearby bricks |
| **Thermal Trail (Burn/DoT)** | Cores | 5 | Struck bricks ignite for `3 s`, ticking damage every `0.5 s` (shows ember aura) |
| **Fracture (Split-on-Hit)** | Cores | 4 | `6%–18%` chance on brick break to spawn a mini-ball (respects **20-ball cap**; overflow converts to bonus damage & Shards) |

#### D. Economy & Combo
| Upgrade | Currency | Max Rank | Effect per Rank |
| :--- | :--- | :---: | :--- |
| **Shard Amplifier** | Shards | 15 | `+15%` Shards earned from all sources |
| **Combo Sustain** | Shards | 8 | `+0.4 s` combo decay timer & `+0.25x` max combo cap |
| **Core Prospector** | Cores | 5 | `+8%` bonus Core drop chance from Loot bricks & wave clears |
| **Loot Magnet** | Shards | 6 | Expands horizontal/radial pull range for floating Shard/Core pickups toward the paddle |

### 7.4 Save Reset Option
- Main / Upgrade screen includes a subtle **"Reset / New Save"** button in a corner utility bar.
- Triggers a two-step modal warning that all Shards, Cores, `CurrentTier` (reset to `1`), Upgrades, and `RecentLayoutIndices` will be permanently cleared. Lifetime personal-best stats (`HighestTierCleared`, `BestRunScore`, `TotalBricksBroken`, `BestClearTimeSeconds`) remain preserved.
- **No Prestige / Rebirth currency in v1.**

---

## 8. Visual Presentation, UI & Audio/Juice

### 8.1 Neon / Synthwave Art Direction
- **Backdrop:** Deep midnight indigo/charcoal (`#080714` to `#120D2B`) with subtle receding low-contrast grid lines (kept below `12%` brightness so foreground balls and bricks pop unmistakably).
- **Figure-Ground Contrast:** Active balls and floating projectiles are the brightest elements on screen (`pure white core + vibrant neon bloom halo + tapered ribbon trail`).
- **Colorblind Readability:** Brick types are differentiated by **shape/border silhouette + inner icon/pattern**, never color alone (cracks on Multi-HP, chevrons on Explosive, lock crosshatch on Indestructible, diamond on Loot).

### 8.2 Sprite & Flipbook Pipeline (Replacing Paper2D)
- Author 2D sprite textures as clean PNG sheets with sharp alpha/emissive masks (`256×256` single sprites, `512×512`–`1024×1024` 4×4 flipbooks).
- Master materials:
  - `M_NeonSprite`: Emissive color param, crack-stage mask param, hit-flash scalar (`0..1`), additive/translucent blend.
  - `M_FlipbookSheet`: Sub-UV explosion bursts, lightning arcs, loot shimmer, paddle dash trail.
- Hit flash resets over `0.08 s` via per-instance parameter rather than spawning duplicate meshes.

### 8.3 UI & Screens (Verse UI)
- **Active HUD:** Clean neon wireframe sidebars + compact top strip. Minimal text clutter so the center playfield dominates.
- **Upgrade Screen:** Categorized 4-tab layout (`Ball`, `Paddle`, `Synergies`, `Economy`) displaying icon, name, rank pips (`3/10`), current → next stat preview, Shards/Cores cost button (disabled state when unaffordable), and prominent **"NEXT RUN"** CTA button.
- **Top Utility Bar (between runs):** `Leaderboard` tab, `Spectate` button (shows count of active players), `Audio Mute` toggle, `FX Intensity` toggle (Full / Reduced Shake), and `Reset Save`.
- **Leaderboard Metrics (Personal Bests + Live Session Comparison):**
  - Displays each connected player's (1–4 players) persisted personal bests alongside the current server session rankings; Verse `weak_map(player, ...)` persistence is per-player only and does not provide cross-server global leaderboards of offline players.
  - Highest Tier Cleared
  - Best Single-Run Score
  - Total Bricks Broken
  - Fastest Clear (on current benchmark / best Tier clear time)

### 8.4 Audio & Game Feel
- **Synthwave Arcade SFX:**
  - **Combo-Escalating Brick Hit:** Musical pentatonic pitch escalation across consecutive combo hits (clamped after 16 steps so it stays pleasant).
  - **Multi-HP Metallic Ping:** Distinct resonant tick when armored bricks take non-lethal hits.
  - **Dash / Power-Bump:** Whoosh + punchy sub-bass thump + crystalline chime when a Power-Bump connects.
  - **Explosions / Chain Lightning:** Layered synth crunch + crackling high-pass zap.
  - **Wave Clear / Upgrade Buy:** Rising arpeggio chord fanfare / crisp tactile coin-snap.
- **Background Music:** Driving low-fatiguing synthwave loop with a persistent **Music Toggle** (`On/Off`).
- **Juice:** Subtle `25–45 ms` brick hitstop/flash on Explosive/Crit/Power-Bump, micro orthographic camera shake (scaled & toggleable via Reduced FX), radial shockwaves, floating damage/Shard popups.

---

## 9. Multiplayer, Instanced Boards & Spectating

### 9.1 Instanced Board Slots (Max 4 Players)
- Server `Max Players = 4`.
- Scene Graph instantiates **4 spatially isolated board rigs** (`Slot 0..3`) positioned far apart (e.g., `100 m` horizontal spacing along X) so no orthographic camera frustum ever sees another player's playfield or particles.
- A lightweight physical lobby spawn volume sits invisibly/off-camera behind the rig (players never collide or interrupt each other's avatar physics).
- Each player's camera entity targets their assigned slot (`SlotIndex`).
- **Disconnect / Join-in-Progress:** Disconnecting stops that slot's simulation immediately, clears pooled entities, and releases the slot index for the next joiner.

### 9.2 Spectate Mode (Between Runs)
- When on the `UpgradeScreen`, if at least one other player in the server is in `PreLaunch` or `ActiveRun`, the **Spectate** button activates and lists active players (display name + current Tier + balls remaining).
- Selecting a player smoothly switches the spectator's `orthographic_camera_component` target to that player's board slot.
- **Read-Only Overlay:** Shows `SPECTATING: <PlayerName> — Tier X`, `Next Player`, and `Return to Upgrades` buttons. Input handlers do not touch the target player's paddle.
- **Audio Default:** Attenuate or play target player's SFX softly (`~50%` volume) with an instant mute option so spectating feels lively without overwhelming.
- If the spectated player finishes their run or disconnects, the spectator smoothly switches to a banner or returns to their own `UpgradeScreen`.

---

## 10. UEFN / Verse Technical Architecture

### 10.1 Suggested Project Structure
```text
BrickBreaker/
├── Content/
│   ├── Materials/          # M_NeonSprite, M_FlipbookSheet, M_GridBackdrop
│   ├── Textures/           # Brick, ball, paddle, icon, crack, flipbook atlases
│   ├── Meshes/             # SM_SpriteQuad, SM_BorderWall
│   ├── Audio/              # Synthwave SFX, Music loops, SoundCues
│   └── Prefabs/            # PF_BoardSlot, PF_Brick, PF_Ball, PF_LootOrb, PF_Laser
└── Verse/
    ├── game_manager.verse          # Slot allocation, player lifecycle, server bootstrap
    ├── board_controller.verse      # Per-slot state machine & tick loop
    ├── physics_2d.verse            # Swept circle-vs-AABB, anti-stuck, spatial grid
    ├── paddle_input.verse          # /Verse.org/Input, Virtual Pointer + velocity + dash
    ├── brick_system.verse          # Brick types, HP/burn/splash/chain/loot triggers
    ├── layout_catalog.verse        # 15-25+ handcrafted layouts + auto-picker + tier scaler
    ├── upgrade_tree.verse          # Upgrade definitions, cost math, stat aggregator
    ├── persistence.verse           # <persistable> player profile & save/reset logic
    ├── leaderboard_service.verse   # Connected-player session rankings & personal bests
    ├── spectate_controller.verse   # Camera switching & read-only spectate binding
    └── ui/
        ├── hud_widget.verse        # Active HUD sidebars & popups
        ├── upgrade_ui.verse        # 4-tab shop overlay & Reset Save modal
        └── lobby_ui.verse          # Leaderboard & Spectate selector
```

### 10.2 Scene Graph Runtime Architecture

```mermaid
flowchart TD
    GM["game_manager (Server)"] --> S0["PF_BoardSlot [0..3]"]
    GM --> DB["persistence (<persistable>)"]
    GM --> LB["leaderboard_service"]
    S0 --> Cam["orthographic_camera_component"]
    S0 --> BC["board_controller"]
    BC --> Phys["physics_2d (swept @ 30 Hz)"]
    BC --> PIn["paddle_input (/Verse.org/Input)"]
    BC --> Bricks["brick_system (Grid & Prefab Pool)"]
    BC --> UI["Verse UI (HUD / Shop / Spectate)"]
    BC --> Lay["layout_catalog (Auto-Picker)"]
    BC --> Up["upgrade_tree (Derived Stats)"]
```

### 10.3 Persistent Data Schema (`<persistable>`)
Follow UEFN's live-update persistence constraints strictly: **only ever add new fields with default values after publish; never rename, delete, or change types of existing fields.**

```verse
# Conceptual schema outline
player_save_data<public> := class<final><persistable>:
    SchemaVersion<public> : int = 1
    Shards<public> : int = 0
    Cores<public> : int = 0
    CurrentTier<public> : int = 1
    HighestTierCleared<public> : int = 0
    BestRunScore<public> : int = 0
    TotalBricksBroken<public> : int = 0
    BestClearTimeSeconds<public> : float = 0.0
    # Upgrade ID -> current rank (flat array or map of compact int keys)
    UpgradeRanks<public> : [int]int = map{}
    # History capped to the last 3 played layouts to prevent immediate repeats and unbounded growth
    RecentLayoutIndices<public> : []int = array{}
    # User preferences
    MusicMuted<public> : logic = false
    ReducedShake<public> : logic = false
```

### 10.4 Performance & Publishing Checklist
- **Pool Everything:** Pre-allocate entity pools per slot (`20` balls, `12` lasers, `40` loot orbs, `120` brick slots, `16` VFX flipbook quads) on slot init; toggle visibility/transform rather than spawning/destroying Scene Graph entities mid-combo.
- **Spatial Brick Lookup:** Because bricks sit on a uniform `12 × 10` grid, test only the cells overlapped by the swept ball's bounding box (`O(1)` average checks instead of iterating all 120 bricks).
- **Save Throttling & Size Checks:** Write `<persistable>` updates on **Run End**, **Upgrade Purchase**, **Toggle Change**, and **Reset Save**—never per brick break. Guard writes with `FitsInPlayerMap()` against the module-scoped `weak_map(player, player_save_data)` so saves stay within Fortnite's per-player persistence ceiling, and cap `RecentLayoutIndices` at `3` entries.
- **Memory & Cross-Play:** Compress sprite sheets cleanly, limit translucent overdraw, keep HUD readable at `720p` Switch/mobile widths, and verify UEFN Island Validation passes under Scene Graph Beta publishing rules.
- **Age Rating & Compliance:** Abstract neon blocks, zero violence/gore, zero chat dependency—suitable for Fortnite **E / Everyone** rating.

---

## 11. MVP Scope (v1) vs. Post-v1 Roadmap

### v1 Launch Scope
- Scene Graph `orthographic_camera_component` 2D board rig + Neon/Synthwave sprite/flipbook material pipeline
- Full core loop (Join → Ready/Pre-Launch → Active Run → Clear/Loss → Upgrade Shop → Auto Next Layout)
- 4-player instanced boards + Leaderboard + Between-run Spectating
- Hybrid Virtual Pointer + KBM/Controller velocity + Dash/Power-Bump controls
- Swept 30 Hz physics, 20-ball cap with overflow conversion, anti-stuck watchdog
- 5 Brick types (`Normal`, `Multi-HP`, `Explosive`, `Indestructible`, `Loot`) + 15–25 handcrafted layouts
- Dual currency (**Shards** & **Cores**), all 4 upgrade categories, Verse `<persistable>` save + optional Reset Save
- Synthwave SFX (combo pitch scaling), toggleable music, hitstop & screen shake toggles

### Post-v1 Roadmap Ideas
- **Boss Bricks:** Multi-cell armored bosses every 5th Tier with rotating shields & core bursts.
- **Prestige / Rebirth Layer:** Reset Tier & Shards/Cores for permanent Relic multipliers.
- **Additional Brick Types:** Moving/patrolling bricks, regenerating shields, portal/wormhole pairs.
- **More Layouts & Themes:** Seasonal neon packs, community-inspired grid shapes.
- **Competitive / Co-op Modes:** Optional side-by-side versus race or 2-player shared-board mode.

---

## 12. Acceptance Criteria & Playtest Verification Plan

| Area | Verification Check |
| :--- | :--- |
| **Zero-Friction Start** | Player joining sees an active board immediately, can move the paddle freely before launching, and pressing Launch starts the ball with no menus blocking entry. |
| **Cross-Platform Controls** | PC mouse tracks horizontally smoothly; pressing `A`/`D` switches cleanly to velocity mode; controller Left Stick moves smoothly; Dash triggers buffered horizontal burst and Power-Bump glow window. |
| **Physics & Anti-Tunneling** | At max **Velocity Drive** + **Power-Bump** surge (`~1.6x+` speed), balls never tunnel through `1`-row bricks or the paddle; horizontal trap angles are clamped; waves cannot softlock due to Indestructible bricks. |
| **Cap & Overflow Integrity** | Triggering heavy **Multi-Ball + Fracture (Split-on-Hit)** never exceeds **20** active balls on a board; excess splits award visible bonus damage/Shards. |
| **Auto-Layout & Tiering** | After Clear or Loss, returning to the next run selects a new layout with zero player selection UI, never repeats the immediately previous board, increments Tier on Clear, and leaves Tier unchanged on Loss. |
| **Pure Build Economy** | Zero random in-run power-up capsules spawn. Shards and Cores persist cleanly across rejoin; **Reset / New Save** requires two-step confirmation and cleanly resets progress. |
| **Multiplayer & Spectating** | 4 simultaneous players running max-ball multi-ball boards maintain stable server performance with zero visual overlap between slots; spectating switches camera read-only and cleanly returns on exit or run end. |
| **Audio & Accessibility** | Combo pitch scales smoothly without clipping; Music Mute and Reduced Shake toggles persist properly; brick types remain distinguishable in grayscale/colorblind simulation. |
