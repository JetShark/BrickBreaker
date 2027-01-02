# Milestone 1 — UEFN Editor Setup Guide

Because UEFN `.uefnproject`, `.umap`, and `.uasset` files are binary engine assets created interactively in the editor, this guide walks through the exact in-editor steps required to pair with the Verse code already created in `Content/Verse/`.

> [!IMPORTANT]
> **Aspect-Ratio Math Catch (Fixed in `Content/Verse/board_coords.verse`):**
> `specification.md` mentions a `~64%` center playfield width at `16:9` with logical `800 × 900` units. With **square pixels** (so balls stay true circles), fitting the full `900`-unit board height on `16:9` requires:
> - **Tight fit (`H = 900`):** `OrthographicProjectionWidth = 1600.0 cm` (`50.0%` center width, `25.0%` sidebars each).
> - **With `30 cm` top/bottom neon wall margin (`H = 960`, default in `board_coords.verse`):** `OrthographicProjectionWidth = 1706.67 cm` (`46.9%` center width, `26.6%` sidebars each).
>
> Setting `OrthographicProjectionWidth = 1250.0` (`64%` width) would only show `703.1` units vertically and **clip the top/bottom of the board**. Keep `1706.67 cm` (or adjust `BoardVerticalMarginUnits` in `board_coords.verse`).

---

## 1. Create, Flatten, & Open the UEFN Project
1. Open **Unreal Editor for Fortnite (UEFN)**, create a new blank island project named `BrickBreaker` inside the repository folder, enable **Scene Graph** in **Project Settings → Beta Access**, and close UEFN.
2. *(One-time repo cleanup — already completed for this repo)* Move the contents of the nested `BrickBreaker/` project subfolder up to the repository root:
   - **Merge** `BrickBreaker/Content/` into root `Content/` (without overwriting existing subfolders).
   - Move `BrickBreaker.uefnproject`, `*.uplugin`, `Resources/`, `Saved/`, `.lore/`, and `.loreignore` up to the root, then remove the empty nested `BrickBreaker/` folder.
   - Move any root `Verse/` files into **`Content/Verse/`** so UEFN discovers and compiles them.
3. *(One-time VCS hygiene — already completed for this repo)* Keep Git and Unreal Revision Control (URC) separated:
   - In **`.gitignore`**, exclude `.lore/`, `**/.lore/`, `.loreignore`, `**/.loreignore`, and nested `**/Saved/*`, `**/Intermediate/*`, `**/Binaries/*`, `**/DerivedDataCache/*` so URC data and editor caches are never committed to GitHub.
   - In **`.loreignore`**, exclude `README.md`, `specification.md`, `TODO.md`, `.gitignore`, `.loreignore`, `docs`, and `scripts` so URC does not track repo documentation/scripts alongside Git.
4. Reopen UEFN and browse directly to **`BrickBreaker.uefnproject`** at the repository root (skip the stale nested recent-project shortcut).
5. Verify in **Project Settings → Beta Access** that **Scene Graph** is enabled (already enabled in `BrickBreaker.uefnproject`).
6. Confirm folder layout under `Content/` matches:
   - `Content/Materials/`
   - `Content/Textures/`
   - `Content/Meshes/`
   - `Content/Audio/`
   - `Content/Prefabs/`
   - `Content/Verse/` (with `Content/Verse/ui/`)

## 2. Configure Island Settings
1. **Max Players:** `4` *(currently `16` in `BrickBreaker.uefnproject` — update in Island Settings)*.
2. **Teams:** Free For All (`1` player per team) or Cooperative (disable team indicators).
3. **HUD / Player Chrome:** Disable unused Fortnite widgets (Minimap, Resources, Quickbar, Health/Shield bars, Build mode, Pickaxe/Weapons, Fall Damage, Damage Numbers).
4. **Game Start:** Start Game immediately on join (`Auto Start` countdown `0 s` / minimal for dev).
5. **Creator Portal / Rating defaults:** No violence, no voice/text chat dependency (E / Everyone target).

## 3. Import Base Meshes (`Content/Meshes/`)
Source meshes are generated in **`SourceArt/Meshes/`** by [generate_m1_meshes.ps1](../scripts/generate_m1_meshes.ps1) and verified by [verify_m1_meshes.ps1](../scripts/verify_m1_meshes.ps1) (all authored in Unreal Z-up, front-facing `-X` / `-Forward` in Verse LUF, centered pivot `(0,0,0)`):

1. **`SM_SpriteQuad.obj`** (+ `SM_SpriteQuad.mtl`):
   - Flat `100 cm × 100 cm` quad facing `-Forward` with clean `0..1` UVs and **1 material slot** (`Mat_Sprite`).
2. **`SM_BorderWall_H.obj`** (+ `SM_BorderWall_H.mtl`):
   - Top wall (`824 × 12 × 12 cm`) with an unstretched `3 cm × 3 cm` 45° front bevel and **2 material slots** (`Mat_WallBody`, `Mat_WallNeonTrim`).
3. **`SM_BorderWall_V.obj`** (+ `SM_BorderWall_V.mtl`):
   - Side wall (`12 × 900 × 12 cm`) with a matching unstretched `3 cm × 3 cm` 45° front bevel and **2 material slots** (`Mat_WallBody`, `Mat_WallNeonTrim`).

### UEFN Import Settings
Drag `SM_SpriteQuad.obj`, `SM_BorderWall_H.obj`, and `SM_BorderWall_V.obj` into **`Content/Meshes/`** in UEFN's Content Browser:
- **Collision → Auto Generate Collision:** **Off** (physics runs in deterministic Verse code; confirm `0` simple collision primitives in Static Mesh Editor).
- **Build Nanite:** **Off** (simple 2–20 triangle meshes).
- **Import Uniform Scale:** `1.0` (`1 unit = 1 cm`).
- **Orientation check:** Confirm the front face (`Mat_WallNeonTrim` / `Mat_Sprite`) points toward `-Forward` (`OrthoCamera`). If UEFN's Interchange OBJ dialog applies a Y-up → Z-up rotation, adjust **Import Rotation** once and reimport.

## 4. Author Master Materials (`Content/Materials/`)
1. **`M_NeonSprite`:**
   - Shading Model: `Unlit`
   - Blend Mode: `Translucent` (or `Masked` for sharp opaque bricks)
   - Parameters:
     - `BaseTexture` (Texture2D)
     - `CrackMaskTexture` (Texture2D, optional white fallback)
     - `EmissiveColor` (Vector3)
     - `EmissiveIntensity` (Scalar, default `4.0`)
     - `CrackStage` (Scalar, `0.0` = pristine, `0.5` = 66%, `1.0` = 33%)
     - `HitFlash` (Scalar, `0.0..1.0`, lerps emissive color toward pure white over `0.08 s`)
2. **`M_FlipbookSheet`:**
   - Shading Model: `Unlit`, Blend Mode: `Translucent` (or `Additive` for lightning/glow bursts)
   - Use **SubUV_Function** node for `4 × 4` atlases driven by:
     - `FlipbookTexture` (Texture2D)
     - `FrameIndex` (Scalar `0..15`)
     - `TintColor` (Vector3) + `EmissiveIntensity` (Scalar)
3. **`M_GridBackdrop`:**
   - Shading Model: `Unlit`, Blend Mode: `Opaque`
   - Deep midnight gradient from **`#080714`** (top) to **`#120D2B`** (bottom).
   - Procedural grid lines (`Frac(UV * GridCount)` edge mask) multiplied by **`<= 0.12`** brightness so foreground balls and bricks pop cleanly.

## 5. Build Prefab `PF_BoardSlot` (`Content/Prefabs/`)
Create a Scene Graph Prefab named `PF_BoardSlot` with the following entity hierarchy (all positions relative to slot root `(0, 0, 0)`):

```text
PF_BoardSlot (Entity)
├── transform_component
├── board_slot_component (SlotIndex = 0, CameraPriority = 100)
├── Backdrop (SM_SpriteQuad -> M_GridBackdrop)
│   ├── Position: (Left = 0, Up = 0, Forward = 20 cm)
│   └── Scale: (8.0, 9.0, 1.0) -> covers 800 x 900 cm
├── TopWall (SM_BorderWall_H -> Mat_WallBody + Mat_WallNeonTrim MI)
│   └── Position: (Left = 0, Up = 456 cm, Forward = 10 cm), Scale = (1.0, 1.0, 1.0)
├── LeftWall (SM_BorderWall_V -> Mat_WallBody + Mat_WallNeonTrim MI)
│   └── Position: (Left = 406 cm, Up = 0, Forward = 10 cm), Scale = (1.0, 1.0, 1.0)
├── RightWall (SM_BorderWall_V -> Mat_WallBody + Mat_WallNeonTrim MI)
│   └── Position: (Left = -406 cm, Up = 0, Forward = 10 cm), Scale = (1.0, 1.0, 1.0)
├── DrainLineMarker (SM_SpriteQuad -> subtle dashed crimson/dim strip)
│   └── Position: (Left = 0, Up = -450 cm, Forward = 10 cm), width = 800 cm, height = 4 cm
└── OrthoCamera (Entity)
    ├── transform_component
    │   ├── Position: (Left = 0, Up = 0, Forward = -500 cm)
    │   └── Rotation: facing +Forward perpendicular to board plane
    └── orthographic_camera_component
        ├── OrthographicProjectionWidth = 1706.67 cm (auto-set by board_slot_component)
        └── NearClippingPlaneDistance = 10.0 cm
```

*(Confirm the `SM_SpriteQuad` plane orientation matches your `OrthoCamera` facing direction so walls and backdrop are visible front-face.)*

## 6. Place Lobby Spawn Volume & Manager Device
1. Place **4 Player Spawner** pads inside an enclosed, invisible dark box far off-camera (e.g., `Forward = -2500 cm`, `Up = -2500 cm`) so avatars never enter any board frustum or collide visually.
2. Disable player movement/visibility as needed once in-game camera binds.
3. Place **`PF_BoardSlot`** in the level (`SlotIndex = 0` for Milestone 1).
4. Place the **`game_manager`** Verse device in the level with `MaxActiveSlots = 1` for Milestone 1 testing.

## 7. Milestone 1 Verification
1. Run `scripts/verify_m1_coords.ps1` locally to confirm coordinate round-trip math and frustum fit.
2. Click **Build Verse Code** in UEFN:
   - Confirm zero compile errors.
   - *(Note: depending on your exact UEFN Scene Graph Beta release, verify whether `player.FindDescendantComponents(camera_director_component)` vs `FortCharacter`/`Entity` lookup or `cancelable` handle type name needs a minor import tweak.)*
3. Launch a **UEFN Play Session** and verify:
   - You spawn directly looking at the empty flat neon board with no avatar, pickaxe, or Fortnite HUD clutter.
   - Top, left, and right walls are crisp, symmetrical, and evenly spaced; dark grid stays subtle (`<12%`).
   - Test at both `1280×720` and `1920×1080` (`16:9`) to verify zero clipping.
