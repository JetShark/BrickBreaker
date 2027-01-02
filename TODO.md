# BrickBreaker — Milestone TODO & Test Plan

Source specification: [specification.md](specification.md)

Track progress by checking off implementation tasks and passing both **Automated / Technical Checks** and **Manual Playtest Criteria** for each milestone before moving to the next gate.

## Milestone Overview

| Milestone | Focus | Status |
| :--- | :--- | :---: |
| **M1** | UEFN Project Setup, Scene Graph Rig & Asset Pipeline | `In Progress` *(code/math complete; UEFN editor assets pending)* |
| **M2** | Cross-Platform Paddle Input & Swept 30 Hz Physics Core | `[ ]` |
| **M3** | Brick System, Entity Pooling & Automatic Layout Pipeline | `[ ]` |
| **M4** | Dual-Currency Economy, Meta-Upgrade Tree & Persistence | `[ ]` |
| **M5** | Neon / Synthwave UI, Audio & Game Feel | `[ ]` |
| **M6** | 4-Player Instanced Boards, Leaderboard & Spectating | `[ ]` |
| **M7** | Cross-Play QA, Performance Profiling & Publishing Readiness | `[ ]` |

---

## Milestone 1: UEFN Project Setup, Scene Graph Rig & Asset Pipeline

### Tasks
- [x] Create UEFN project using **Scene Graph (Beta)** — *(project `BrickBreaker.uefnproject` created at repo root with Scene Graph enabled; folder structure under `Content/` and `Content/Verse/` ready per [docs/milestone1_uefn_setup.md](docs/milestone1_uefn_setup.md))*.
- [x] Configure Island Settings: `Max Players = 4`, disable unrelated Fortnite combat/building/HUD chrome, and confirm E / Everyone rating defaults.
- [ ] Import base meshes into `Content/Meshes/` (`SM_SpriteQuad`, `SM_BorderWall_H`, `SM_BorderWall_V` with collision off) — *(validated OBJ/MTL source meshes generated in `SourceArt/Meshes/` via `scripts/generate_m1_meshes.ps1` and verified via `scripts/verify_m1_meshes.ps1`; drag-and-drop import into UEFN pending)*.
- [ ] Author master materials:
  - [ ] `M_NeonSprite` (emissive color, crack-stage mask, `0..1` hit-flash scalar, translucent/masked blend).
  - [ ] `M_FlipbookSheet` (Sub-UV animation for `4×4` atlases driven by `Time` / `FrameIndex`).
  - [ ] `M_GridBackdrop` (deep midnight `#080714`–`#120D2B` base with grid lines under `12%` brightness).
- [ ] Build `PF_BoardSlot` prefab containing the playfield background, top/left/right border walls, drain-line marker, and locked `orthographic_camera_component` perpendicular to the 2D board plane *(hierarchy & dimensions documented in [docs/milestone1_uefn_setup.md](docs/milestone1_uefn_setup.md))*.
- [x] Implement logical-to-world coordinate helper mapping **`800 × 900` logical units** (`(0, 0)` top-left, `(800, 900)` bottom-right, drain line `y = 900`, paddle baseline `y = 820`) in `Content/Verse/board_coords.verse` *(uses `1706.67 cm` ortho width at `16:9` to fit full height + `30 cm` wall margins without clipping)*.
- [ ] Place an invisible/off-camera lobby spawn volume so player avatars never enter the orthographic frustum or collide with each other.
- [x] Create `Content/Verse/game_manager.verse` and `Content/Verse/board_slot_component.verse` bootstrap assigning slot `0` and binding the joining player's camera to `PF_BoardSlot`.

### Test Criteria
- **Technical Checks:**
  - [ ] Project compiles with zero Verse errors and Scene Graph Beta features enabled *(requires UEFN Verse build)*.
  - [x] Coordinate transform round-trips corner points `(0,0)`, `(800,0)`, `(0,900)`, `(800,900)` within `< 0.01` logical units *(verified via `scripts/verify_m1_coords.ps1`: max error `0.0000`)*.
  - [x] Orthographic camera frustum math aligns top/left/right walls and full `900`-unit height cleanly at `16:9` without clipping or perspective distortion *(verified mathematically at `1280×720` and `1920×1080`; visually verify in UEFN Play Session)*.
- **Manual Playtest:**
  - [ ] Launch a UEFN session; verify you spawn directly facing the empty neon board with no player avatar, pickaxe, or default Fortnite UI clutter visible.
  - [ ] Confirm the top, left, and right walls are crisp and evenly spaced, and the dark grid backdrop stays subtle and low-contrast.
  - [ ] Resize viewport (or check `1280×720` and `1920×1080`) and verify the board remains centered and unclipped.

---

## Milestone 2: Cross-Platform Paddle Input & Swept 30 Hz Physics Core

### Tasks
- [ ] Implement `paddle_input.verse` using `/Verse.org/Input` entity subscriptions with priority layering (`100` modals, `50` overlays, `10` active gameplay) and input consumption.
- [ ] Bind paddle movement:
  - [ ] PC direct horizontal **Virtual Pointer X** tracking (clamped to `[wallLeft + paddleHalfW, wallRight - paddleHalfW]` and max speed cap) with `> 2 px` deadzone.
  - [ ] Seamless switch to `A`/`D` or Arrow key velocity mode on key press, switching back when pointer moves.
  - [ ] Controller **Left Stick X** / D-Pad velocity movement.
  - [ ] Mobile touch drag mapping via Virtual Pointer X.
- [ ] Bind **Launch** (`Left Click`/`Space`, `South Button`/`RT`, touch tap/release) and **Dash / Power-Bump** (`Right Click`/`Shift`, `RB`/`LB`/`East`/`West`, touch button) with **`0.12 s` input buffering**.
- [ ] Implement 30 Hz follow smoothing on paddle X targeting to eliminate jitter.
- [ ] Implement `physics_2d.verse`:
  - [ ] Sub-stepped swept circle-vs-AABB solver (`dt` clamped `<= 0.05 s`, sub-step whenever `d > ballRadius * 0.6`, max `4` sub-steps/tick).
  - [ ] Paddle offset bounce steering mapped across `[-65°, +65°]` plus `±8°` max velocity/dash English.
  - [ ] Minimum vertical slope clamp (`|vy| / speed >= 0.22`, `~12.7°`) after every wall/brick bounce.
  - [ ] Base speed escalation curve capped at `1.6x` base speed; **ball-vs-ball collision disabled**.
  - [ ] **Stuck-ball watchdog** (`12 s` without hitting paddle or destructible brick → `+10°` vertical bias toward nearest destructible brick on next wall bounce).
- [ ] Implement **Dash / Power-Bump**:
  - [ ] `0.15 s` horizontal burst at `~2.8x` speed (moves in input direction, pointer direction, or toward nearest active ball if stationary).
  - [ ] `0.22 s` active white-cyan glow window granting `2.0x` next-hit damage, `+35%` speed surge (decays over `1.5 s`), and `+2` combo stacks.
  - [ ] Base `2.5 s` cooldown with neon afterimage trail.
- [ ] Implement minimal `board_controller.verse` loop: `PreLaunch` (ball docked on paddle, paddle movable) → `ActiveRun` → `AllBallsLost` (drain at `y = 900`) → reset to `PreLaunch`.

### Test Criteria
- **Technical Checks:**
  - [ ] Swept solver test cases: ball traveling `1.6x` max speed + `35%` Power-Bump surge aimed straight at a thin brick or paddle face registers hit cleanly with zero tunneling.
  - [ ] Slope clamp test: forcing `vy = 0.0` at wall bounce clamps `|vy| / speed >= 0.22`.
  - [ ] Priority layering test: emitting a higher-priority `50` or `100` event consumes Launch/Dash so gameplay state does not mutate.
  - [ ] Input buffer test: Dash pressed `0.10 s` before cooldown expires triggers immediately on cooldown end; pressed `0.20 s` early does not.
- **Manual Playtest:**
  - [ ] Join session; move paddle left and right immediately with mouse **before** launching—verify docked ball tracks with paddle and `Left Click`/`Space` launches cleanly.
  - [ ] Move mouse slightly while using `A`/`D` and confirm seamless switching between pointer tracking and keyboard velocity without teleporting past walls.
  - [ ] Test with a controller (`Left Stick X`, `A`/`Cross` Launch, `RB`/`LB` Dash) and verify smooth response.
  - [ ] Trigger Dash while stationary (verifies dash toward nearest ball), while moving left/right, and time a ball hit inside the `0.22 s` white-cyan glow window—confirm speed surge and bonus hit flag trigger.
  - [ ] Aim shots to the far left/right edges of the paddle (verifies steep angles) vs. dead center (nearly vertical).
  - [ ] Let the ball fall past `y = 900` and verify clean `AllBallsLost` transition with no stuck ball or NaN coordinates.

---

## Milestone 3: Brick System, Entity Pooling & Automatic Layout Pipeline

### Tasks
- [ ] Pre-allocate per-slot entity pools in `board_controller.verse` / `brick_system.verse`: `120` brick slots, `20` balls, `12` lasers, `40` loot orbs, `16` VFX flipbook quads, `4` chain arcs.
- [ ] Implement uniform `12 × 10` spatial grid collision lookup (only check cells overlapped by the ball's swept AABB).
- [ ] Implement all **5 v1 brick types** with colorblind-safe silhouettes/icons:
  - [ ] `Normal` (`N`) — 1× HP, `10` base Shards.
  - [ ] `Multi-HP` (`M`) — 2–5× HP, double border, `100% / 66% / 33%` crack stages + HP pip, metallic tick SFX hook.
  - [ ] `Explosive / Chain` (`E`) — hazard border + diagonal chevron, `3×3` splash on destroy, `0.05 s` staggered chain detonation, `20` base Shards.
  - [ ] `Indestructible` (`I`) — steel-slate lock crosshatch, reflects all balls, excluded from wave clear count, `0` payout.
  - [ ] `Currency / Loot` (`L`) — gold/prism diamond brick, `50` base Shards + Shard burst + Core drop roll.
- [ ] Author `layout_catalog.verse` with **15–25 handcrafted `12 × 10` layouts** (Classic Wall, Diamond Vault, Twin Pillars, Fortress Gate, Diagonal Ribs, Checker Hazard, Core Ring, Hourglass, Invader, Pinwheel, Pyramid, Corridor, Split Chambers, Zigzag, Crown, etc.).
- [ ] Implement automatic server-side layout selection (no player picker UI):
  - [ ] Exclude player's last `3` played layout indices.
  - [ ] Apply HP scaling formula: `BaseHP * (1.0 + 0.18 * (Tier - 1) + 0.02 * (Tier - 1)^1.5)`.
  - [ ] Rotate neon accent palette by Tier band.
  - [ ] Tier 3+ modifier injection (`N` → `M`/`E`/`L`) with reachability check ensuring no destructible brick is sealed inside `I` bricks.
  - [ ] Tier change rule: `Wave Cleared` → `Tier += 1`; `All Balls Lost` → `Tier` unchanged (fresh layout auto-picked).
- [ ] Enforce hard entity caps & overflow behaviors:
  - [ ] Active balls capped at **`20`** (extra split spawns convert into bonus damage + bonus Shards + `+SPLIT` popup).
  - [ ] Loot orbs capped at **`40`** (overflow merges value into nearest orb).
  - [ ] VFX bursts capped at **`16`** (ring buffer prioritizes explosions/Core pops).
- [ ] Implement wave-clear auto-collect for all remaining falling Shard/Core orbs.

### Test Criteria
- **Technical Checks:**
  - [ ] Zero Scene Graph entity allocations/destructions occur during an active run after slot initialization (pool reuse only).
  - [ ] Wave clear triggers strictly when destructible brick count hits `0` even with `I` bricks remaining on the grid.
  - [ ] Running `100` simulated layout selections never repeats any of the previous `3` layout indices and passes reachability checks for every layout.
  - [ ] Spawning `30` balls in a test harness clamps active ball count to `20` and awards overflow bonus damage/Shards for the extra `10`.
- **Manual Playtest:**
  - [ ] Play through a layout containing all 5 brick types: verify `M` shows visible crack stages, `E` triggers a staggered `3×3` chain explosion, `I` bounces balls forever and never blocks wave clear, and `L` bursts Shards and drops Cores.
  - [ ] Check grayscale/colorblind readability: confirm every brick type is distinguishable by border/icon shape alone.
  - [ ] Clear a wave while Shard orbs are still falling—verify all remaining orbs magnetize and credit before run end.
  - [ ] Complete 5 consecutive runs (mix of clears and losses) with no layout picker appearing: verify no immediate repeats, Tier increments on Clear, and Tier stays unchanged (with a new layout) on Loss.

---

## Milestone 4: Dual-Currency Economy, Meta-Upgrade Tree & Persistence

### Tasks
- [ ] Implement dual-currency calculations (zero random in-run power-up capsules):
  - [ ] **Shards:** `floor(BaseBrickShards * ShardMultUpgrade * TierRewardScale * ComboMult)`, where `TierRewardScale = 1.0 + 0.20 * (Tier - 1)` and base combo caps at `3.0x`.
  - [ ] **Cores:** Wave clear grant `3 + floor(Tier * 0.8)` + Loot brick drop chance.
  - [ ] Upgrade cost formula: `round(BaseCost * GrowthRate ^ CurrentRank)`.
- [ ] Implement `upgrade_tree.verse` with all **4 categories / 20 v1 upgrades** and derived stat aggregator:
  - [ ] **Ball Stats & Multi-Ball:** Kinetic Damage, Velocity Drive, Impact Mass (Size), Starting Multi-Ball (`+4` extra, up to `5` starting), Phase Pierce, Overdrive Crit.
  - [ ] **Paddle Upgrades:** Beam Width (clamped to max readable width), Thruster Response, Dash Capacitor, Power-Bump Force, Mag-Catch (Sticky: `0.8 s / 1.2 s / 1.6 s` auto-release), Wing Turrets (`2.0 s` base interval, `12`-bolt cap).
  - [ ] **Elemental & Proc Synergies:** Blast Core (Splash), Arc Conduit (Chain Lightning, `4`-arc cap), Thermal Trail (Burn/DoT `3 s` / `0.5 s` tick), Fracture (Split-on-Hit, respects `20`-ball cap).
  - [ ] **Economy & Combo:** Shard Amplifier, Combo Sustain, Core Prospector, Loot Magnet.
- [ ] Implement `persistence.verse`:
  - [ ] Define `player_save_data<public> := class<final><persistable>` with `SchemaVersion = 1` matching Section 10.3.
  - [ ] Store in module-scoped `weak_map(player, player_save_data)`.
  - [ ] Cap `RecentLayoutIndices` strictly at `3` entries.
  - [ ] Guard **every** write with `FitsInPlayerMap()`.
  - [ ] Throttle saves to: **Run End**, **Upgrade Purchase**, **Toggle Change**, and **Reset Save** (never per brick hit).
- [ ] Implement two-step **Reset / New Save**: clears `Shards`, `Cores`, `CurrentTier` (reset to `1`), `UpgradeRanks`, and `RecentLayoutIndices` while preserving lifetime personal-best stats (`HighestTierCleared`, `BestRunScore`, `TotalBricksBroken`, `BestClearTimeSeconds`).
- [ ] Confirm **no** Prestige/Rebirth system and **no** random in-run power-up capsule drops exist.

### Test Criteria
- **Technical Checks:**
  - [ ] Cost and payout unit tests match spec formulas across Tiers `1`, `5`, `10`, and max upgrade ranks.
  - [ ] Buying an upgrade deducts exact Shards/Cores, prevents overspending/negative balances, and rejects purchases above Max Rank.
  - [ ] `FitsInPlayerMap()` returns `true` for a maxed-out profile (all 20 upgrade keys + 3 layout history entries).
  - [ ] Resetting save resets progression fields cleanly while leaving `HighestTierCleared`, `BestRunScore`, `TotalBricksBroken`, and `BestClearTimeSeconds` untouched.
- **Manual Playtest:**
  - [ ] Break bricks at low vs. high combo and verify Shard numbers scale appropriately and zero random power-up capsules ever drop.
  - [ ] Clear a wave and verify Core payout matches formula and persists after exiting and rejoining the island.
  - [ ] Test each unlockable active upgrade manually:
    - [ ] Starting Multi-Ball launches multiple docked balls.
    - [ ] Phase Pierce passes through lethal bricks and resets charge on paddle hit.
    - [ ] Mag-Catch holds ball while Launch is held and auto-releases at max hold duration.
    - [ ] Wing Turrets auto-fire vertical plasma bolts without applying Power-Bump buffs.
    - [ ] Blast Core, Arc Conduit (lightning arcs), Thermal Trail (burn ember ticks), and Fracture (splits + `+SPLIT` overflow past 20 balls) all trigger clearly.
    - [ ] Loot Magnet visibly pulls falling Shards/Cores toward the paddle.
  - [ ] Trigger **Reset / New Save**, test **Cancel** first (nothing erased), then confirm reset, rejoin, and verify Tier `1` / `0` Shards / `0` Cores / preserved personal bests.

---

## Milestone 5: Neon / Synthwave UI, Audio & Game Feel

### Tasks
- [ ] Implement `hud_widget.verse` (`16:9` framing: ~18% left sidebar / ~64% board / ~18% right sidebar):
  - [ ] Left: Tier, Run Score, Combo multiplier & decay meter, Active Balls (`N / 20`), Wave progress bar.
  - [ ] Right: Shards, Cores, active upgrade quick-status icons, Dash cooldown ring, utility buttons (between runs).
  - [ ] Floating popups for damage, crits (gold flash), Shards/Cores, and `+SPLIT` overflow.
- [ ] Implement `upgrade_ui.verse`:
  - [ ] 4-tab layout (`Ball`, `Paddle`, `Synergies`, `Economy`) showing icon, name, rank pips (`X/Max`), current → next stat preview, cost button (disabled when unaffordable), and prominent **NEXT RUN** button.
  - [ ] Two-step **Reset / New Save** confirmation modal.
- [ ] Implement `lobby_ui.verse` top utility bar (between runs): `Leaderboard`, `Spectate` (with live active-player count), `Music Mute`, `FX Intensity` (`Full` / `Reduced Shake`), and `Reset Save`.
- [ ] Import synthwave audio and wire SoundCues:
  - [ ] Combo-escalating pentatonic brick hit pitch (clamped after `16` steps).
  - [ ] Multi-HP metallic ping, Dash whoosh, Power-Bump sub-bass thump + chime, Explosion crunch, Chain Lightning zap, Wave Clear arpeggio, Upgrade Buy snap.
  - [ ] Toggleable background synthwave music loop persisted in `MusicMuted`.
- [ ] Polish visual juice:
  - [ ] `25–45 ms` brick hitstop/flash on Explosive, Crit, and Power-Bump hits (`0.08 s` emissive reset).
  - [ ] Micro orthographic camera shake scaled/disabled by `ReducedShake` toggle.
  - [ ] Flipbook shockwave rings, lightning arcs, ball ribbon trails, loot shimmer, paddle dash afterimages.

### Test Criteria
- **Technical Checks:**
  - [ ] Combo pitch clamping stops at step `16` with no extreme pitch distortion or audio clipping.
  - [ ] Toggling `MusicMuted` and `ReducedShake` updates and saves via `persistence.verse`.
  - [ ] HUD widgets render cleanly inside `1280×720` (`720p`) and `1920×1080` safe zones without overlapping the `800 × 900` center playfield.
- **Manual Playtest:**
  - [ ] Run a high-combo wave and listen for clean pentatonic pitch climbing, distinct Multi-HP pings, crisp Power-Bump chime, and Wave Clear arpeggio.
  - [ ] Toggle **Music Mute** and **Reduced Shake**, exit/rejoin, and verify both preferences persist.
  - [ ] Inspect Upgrade Screen across all 4 tabs: verify rank pips, stat previews, disabled unaffordable states, and that clicking **NEXT RUN** immediately drops into `PreLaunch` with a new layout.
  - [ ] Capture a screenshot in grayscale (or colorblind simulator) and verify every brick type, ball trail, and HUD label remains clearly readable.

---

## Milestone 6: 4-Player Instanced Boards, Leaderboard & Spectating

### Tasks
- [ ] Instantiate **4 isolated `PF_BoardSlot` rigs** (`Slot 0..3`) spaced `100 m` apart along X inside `game_manager.verse`.
- [ ] Implement dynamic slot allocation for join-in-progress and clean teardown/pool reset/slot recycling on player disconnect.
- [ ] Implement `leaderboard_service.verse` tracking **connected players' (1–4) session rankings + persisted personal bests**:
  - [ ] `HighestTierCleared`
  - [ ] `BestRunScore`
  - [ ] `TotalBricksBroken`
  - [ ] `BestClearTimeSeconds`
- [ ] Implement `spectate_controller.verse`:
  - [ ] Enable **Spectate** button on `UpgradeScreen` whenever `>= 1` other player is in `PreLaunch` or `ActiveRun`.
  - [ ] Selector list displays active player name, current Tier, and active balls count.
  - [ ] Switch spectator's `orthographic_camera_component` target smoothly to the watched slot with read-only overlay (`SPECTATING: <Name> — Tier X`, `Next Player`, `Return to Upgrades`).
  - [ ] Ensure spectator inputs never control the watched player's paddle.
  - [ ] Attenuate watched player's SFX (`~50%` volume) with mute option.
  - [ ] Gracefully handle watched player finishing a run or disconnecting (banner + clean return to own `UpgradeScreen`).

### Test Criteria
- **Technical Checks:**
  - [ ] Joining players `1..4` always map to unique slot indices; disconnecting player `2` frees slot `2` for the next joiner with zero leftover bricks, orbs, or active balls.
  - [ ] Camera frustum math confirms `100 m` slot separation produces zero cross-slot visual or particle bleed.
  - [ ] Spectator input handler isolation test: pressing Launch/Dash/Move while spectating produces zero state changes on the target board.
- **Manual Playtest (2–4 Players):**
  - [ ] Launch a 2–4 player test session; verify every player sees only their own board and plays independently without interference.
  - [ ] Open **Leaderboard** and confirm connected players' personal bests and live session rankings update accurately after run completion.
  - [ ] While Player A is on `UpgradeScreen` and Player B is in `ActiveRun`, have Player A spectate Player B: verify live board updates, attenuated audio, `Next Player` cycling (with 3+ players), and zero paddle control over Player B.
  - [ ] Have Player B finish their run (and test a disconnect) while Player A spectates; verify Player A smoothly returns to their own `UpgradeScreen`.
  - [ ] Have one player leave and rejoin; verify clean slot reuse and intact persisted save.

---

## Milestone 7: Cross-Play QA, Performance Profiling & Publishing Readiness

### Tasks
- [ ] Run full **4-player max-load stress test**: `4 × 20 = 80` active balls, `48` turret bolts, `160` loot orbs, `64` VFX bursts, `16` chain arcs running simultaneously at ~30 Hz.
- [ ] Profile and optimize memory/overdraw:
  - [ ] Compress `256×256` sprites and `512×512`/`1024×1024` flipbook atlases.
  - [ ] Audit translucent material overdraw during Explosive chains and multi-ball trails.
  - [ ] Confirm HUD legibility and Virtual Pointer/touch ergonomics on `720p` Switch/mobile profiles.
- [ ] Verify Verse `<persistable>` live-update compliance (confirm `SchemaVersion` and all fields use backwards-compatible types; no unstable placeholder structs).
- [ ] Run UEFN **Island Validation** and resolve all warnings/errors under Scene Graph Beta publishing rules.
- [ ] Complete Creator Portal metadata, thumbnail/video framing, and E / Everyone age-rating questionnaire.

### Release Gate — Final v1.0 Sign-Off (from Spec Section 12)
- [ ] **Zero-Friction Start:** Joining drops player straight onto a ready board with movable paddle before launching.
- [ ] **Cross-Platform Controls:** PC pointer + KBM fallback, console stick, mobile touch, and buffered Dash/Power-Bump all pass manual QA.
- [ ] **Physics & Anti-Tunneling:** Max speed + Power-Bump surge never tunnels through bricks or paddle; horizontal trap angles clamped; zero softlocks from `I` bricks.
- [ ] **Cap & Overflow Integrity:** Active balls never exceed `20` per board; excess Fracture splits award visible bonus damage/Shards.
- [ ] **Auto-Layout & Tiering:** Next run auto-selects a fresh layout with zero picker UI, never repeats immediately, increments Tier on Clear, keeps Tier on Loss.
- [ ] **Pure Build Economy:** Zero random in-run power-up capsules; Shards/Cores persist across rejoin; two-step Save Reset works cleanly.
- [ ] **Multiplayer & Spectating:** 4 simultaneous maxed-out players maintain stable ~30 Hz server performance with zero slot bleed and clean read-only spectating.
- [ ] **Audio & Accessibility:** Combo pitch scales smoothly without clipping; Music Mute & Reduced Shake persist; grayscale brick readability confirmed.
