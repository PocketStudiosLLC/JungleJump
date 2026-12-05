# SpiderJump — Game Spec (v0.2)

> Renamed from "SpiderJump" on 2026-12-05. The repo and folder keep the old name; the Android package id is still the placeholder `com.junglejump.game`.

> Status: **M0–M4 built; M5 (Android) builds a debug APK.** See §15 for build status and §12 for open questions.

> **Decision (2026-12-05): the player character is a fuzzy jumping spider** (the Velvet Silhouette pixel spider, `spider/spider_velvet.pxo`). It replaced the original monkey hero; mechanics are unchanged. The only monkey left in the game is the **Rival Monkey** mini-boss. Follow-ups are in §12.

---

## 1. Concept

**SpiderJump** is a vertical endless climber for Android and iOS. You play as a jumping spider leaping from tree to tree. The trunks run up the left and right edges of the phone screen, and you climb deeper into the jungle canopy. The camera climbs with you. If the spider falls below the bottom of the screen, the run ends. The higher you go, the more obstacles there are, the faster they move, and the more of them appear at once.

- **Genre:** Endless vertical climber / one-touch arcade
- **Orientation:** Portrait
- **Session length:** 1–5 minutes per run
- **Audience:** Casual mobile players who like quick, skill-based runs ("one more try")
- **Pillars:**
  1. **One-thumb play.** Simple to learn, hard to master.
  2. **Readable danger.** Every hazard warns you before it hits (an indicator, a wind-up, or a pattern).
  3. **Constant forward pressure.** The camera keeps you moving up.
  4. **Progress you can feel.** Milestone banners, Fly Coins, and new jungle zones.

---

## 2. Platform & Tech Recommendation

### 2.1 Options compared

| Option | Language | 2D fit | Android | iOS | Cost | Notes |
|---|---|---|---|---|---|---|
| **Godot 4.x** (recommended) | GDScript / C# | Excellent, purpose-built 2D engine | ✅ | ✅ (export needs a Mac/Xcode) | Free, MIT | Small builds, fast iteration, develops natively on Linux. Our Pixelorama tooling exports Godot SpriteFrames and TileSets directly. |
| Unity 6 | C# | Very good | ✅ | ✅ (needs a Mac/Xcode) | Free under revenue cap | Biggest ecosystem and ad/IAP SDK support. Heavier editor and builds. Linux editor is less polished. |
| Flutter + Flame | Dart | Good for simple 2D | ✅ | ✅ (needs a Mac/Xcode) | Free | Great if the app has lots of UI. Less tooling for physics and particles. |
| React Native / web wrapper | JS/TS | Weak for action games | ✅ | ✅ | Free | Not recommended. Frame pacing and input latency matter here. |

### 2.2 Recommendation: **Godot 4 (GDScript)**

- One codebase exports to both stores.
- The game is purely 2D: sprites, simple physics, particles, and a scrolling camera. That is Godot's sweet spot.
- Free, with no revenue share or royalties.
- The editor runs natively on Linux, which is our current dev machine.
- The pixel-art pipeline works today: Pixelorama → SpriteFrames/TileSet → Godot.
- Plugins exist for AdMob, Google Play Billing, StoreKit (iOS IAP), Game Center, and Play Games Services.

### 2.2.1 Is Godot the right choice? One engine, or two?

**Use one engine (Godot) for both platforms. Don't build in two engines.**
- Godot exports the *same project* to an Android APK/AAB and an iOS Xcode project. Gameplay, art, levels, and UI are 100% shared. Only small platform glue differs: store billing, Game Center vs. Play Games, and ads.
- Two engines (e.g. Godot for Android, Swift/SpriteKit for iOS) would mean **writing and balancing the game twice**. Every physics tweak or new hazard would need doing twice, and the two versions would drift apart. That only makes sense for a native-feature-heavy app, which this isn't.
- **Why Godot fits SpiderJump:** it's purely 2D, physics-light, and has a small scope. Godot's 2D renderer, Camera2D, particles, AnimationPlayer, and tilemaps cover everything in this spec. It's free, it runs on your Linux machine, and the export is small (~30–40 MB).
- **Where Godot is weaker, and how we handle it:**
  - *Ads, IAP, and Game Center need community plugins* (e.g. the Godot AdMob plugin, StoreKit/Play Billing plugins). They work on both platforms, but are less polished than Unity's official SDKs. We handle this by hiding them behind service interfaces (`AdService`, `StoreService`) so a plugin can be swapped easily.
  - *iOS export needs a Mac or Mac CI.* This is true for **every** engine, including Unity and Flutter (see §2.3).
  - *Fewer ready-made asset-store packs* than Unity. That isn't important here, since the art is custom.
- **When to pick Unity instead:** if you planned heavy ad-mediation monetization (many ad networks, live-ops, analytics SDKs), or already know C#/Unity well. Neither seems to apply, so **Godot is confirmed.**

### 2.3 The iOS catch (applies to every engine) — ⏸ deferred

> **Decision:** focus on **Android only** for now. Godot keeps the project iOS-ready at no extra cost, so the steps below happen later.

You need **macOS + Xcode** to sign and upload iOS builds. Develop and test on Linux and Android first, then get iOS builds one of these ways:
- **Cloud CI:** Codemagic (has Godot support and a free tier) or GitHub Actions macOS runners. These export, sign, and upload to TestFlight.
- **Rented cloud Mac** (e.g. MacinCloud) for occasional builds.
- **A used Mac mini** if you'll ship often.

You also need an Apple Developer account ($99/yr) and a Google Play Console account ($25 one-time).

### 2.4 Technical targets
- 60 FPS on mid-range phones (around 2020 and newer)
- Portrait, base resolution **720×1280** (9:16), with stretch mode `canvas_items` and aspect `expand` so taller phones (19.5:9) show more jungle above and below
- Safe-area aware UI (notches, punch-holes, home indicator)
- Build size under 100 MB
- Works fully offline. Ads and leaderboards degrade gracefully without a connection.

---

## 3. Core Gameplay

### 3.1 Controls — ✅ Decided

There are two input modes, depending on what the spider is holding.

**A. On a trunk wall: tap to leap**
- The spider clings to the left or right trunk.
- **Tap anywhere** and it launches in a fixed upward arc to the opposite wall.
- **Committed leap ✅:** there is no mid-air control and no double jump. Once you tap, the arc is locked. Taps made mid-air are ignored. (Optional later tuning: a short ~80 ms input buffer that queues one tap just before landing.)
- **Grip fatigue ✅:** the spider holds steady for ~2.5 s after landing. Then it plays a **struggling-to-hold animation**: legs trembling, sweat drops, feet scraping, plus a strain sound. It starts **slipping down** the bark, slowly at first, then faster. Any tap resets this by leaping. Slippery Moss shortens the grip time to ~0.5 s.

**B. On a vine or branch: hold and aim**
- Touching a vine or branch makes the spider **grab on and hang** (vines swing, branches bend).
- **Press and hold:** a **curved launch arrow** appears and shows the predicted arc (dotted trajectory).
- **Drag** to aim, **slingshot-style ✅**: pull back the opposite way from where you want to go. Drag distance sets power, clamped to a min and max. The spider visibly pulls back and the vine or branch stretches with the drag.
- **Release** to launch along the shown arc.
- A **quick tap** without dragging does a default launch (straight up and slightly across), so fast players aren't slowed down.
- The trajectory preview shows only the first ~60% of the arc, so aiming takes skill.
- **Anti-stall ✅:** auto-scroll pauses while aiming (§3.2), so there's a time limit on hanging. After ~3 s the vine starts fraying or the branch creaks (visual + audio). At ~4.5 s it snaps and the spider drops.

### 3.2 Camera
- The camera's Y position never goes down. It follows the spider upward and does not follow it back down.
- **Auto-scroll ✅:** after the first few seconds, the camera also creeps upward at a slow base speed that increases with height. You can't camp. Proposed values: 40 px/s at start, rising to about 160 px/s at 3000 m.
- **Auto-scroll pauses while aiming** a launch arrow from a vine or branch. When you release, it eases back to full speed over about 0.3 s rather than jumping straight back.
- Hazards **keep moving ✅** while you aim (robins, spores, falling objects). Only the camera stops.
- **Game over:** the spider's top edge passes below the bottom of the screen.
- Danger feedback: as the spider nears the bottom, show a red vignette at the screen bottom and a heartbeat sound.

### 3.3 Distance & Currency
- Height is measured in **meters**. Proposed scale: **1 m = 32 px**. To tune: about 2.5 jumps should climb roughly 10 m.
- **Currency icon ✅ (updated 2026-12-05):** the currency is **Fly Coins**: a **gold coin with a fly on its face** (dark fly, pale wings, red eyes). Sprites: `assets/pixel/fly_coin.png` (24×24, HUD and pop-ups) and `fly_coin_small.png` (16×16). This replaces the old green banana bill.
- **1 Fly Coin per 100 m** climbed in a run, awarded live with a "+1" pop-up and the coin icon.
- **Cash is earned only from score ✅.** There are no cash pickups in the level.
- At game over, show distance, best distance, and Fly Coins earned.

### 3.4 Milestone Banners
A full-width banner sweeps across the screen with a fanfare and confetti leaves. The game does not pause.

| Milestones |
|---|
| 250 m, 500 m, 750 m, 1000 m |
| 1500 m, 2000 m, 2500 m, 3000 m |
| 4000 m, 5000 m, 6000 m … (every 1000 m after 3000) |

- Your **personal best** height shows as a dashed "BEST" line on the trunk. Passing it plays a special banner.
- Milestones can line up with **zone changes** (see §6) for a fresh visual payoff.

### 3.5 Hit / Damage Model — ✅ Knockback + stun

The only lose condition is falling off-screen, so hazards should **knock the spider loose** rather than kill it outright:
- **Hit → stun (about 0.4 s) + knockback away from the wall.** The spider tumbles and the camera keeps climbing. If you recover with a tap after the stun, you're fine. If you don't, you fall.
- **Brief invulnerability (about 1 s)** after recovering, shown by flashing.
- Optional "hard mode" or alternative: one hit = instant fall.

---

## 4. Objects & Obstacles

### 4.1 Helpers (from the brief)

| Object | Behavior | Notes |
|---|---|---|
| **Vines** | Grab automatically on contact. The spider hangs and swings. **Hold and aim the launch arrow** (§3.1B) for a big boost. | Hang between the walls. The swing changes the launch origin, so higher-zone vines that sway more make aiming harder. Highest launch power. |
| **Wall Fungi (bounce shelves)** | Shelf mushrooms on the trunk. Touching one **bounces** the spider up and away from the wall. | Automatic, no input. Springy "boing". Could chain into combos. |
| **Branches (flingers)** | Stick out from a wall. Landing on one makes the spider hang on. **Hold and aim the launch arrow.** The branch bends back and flings the spider. | Medium power, but a stable aim point (no swing). Can be combined with Crumbling Bark later: a branch that breaks. |

### 4.2 Hazards (from the brief)

| Hazard | Behavior | Telegraph | Intro height (proposed) |
|---|---|---|---|
| **Spikes / thorns on walls** | Static patches. Touching one = hit. | Always visible | 0 m |
| **Falling objects** (coconuts, rocks, branches) | Drop from above at a set X position. | A **shadow or "!" marker** at the top edge about 1 s before the drop | 100 m |
| **Robins** | Fly in fixed patterns: **horizontal** (left ↔ right) or **vertical** (up ↕ down). Contact = hit. | Visible pattern, plus a sharp chirp when entering the screen | 200 m |
| **Snakes in wall pockets** | Hide in holes in the trunk and **lunge out** to bite on a timer, or when the spider comes close. | Eyes glow or a hiss about 0.5 s before the lunge | 400 m |
| **Spore Mushrooms** | Fire spore clouds or projectiles at **timed intervals** (e.g. every 2.5 s). Spores = hit. | Cap puffs up and shakes before firing | 600 m |
| **Bees** | A **hive** hangs from a wall. Touching the hive (or a bee) releases a **swarm that chases** the spider for about 4 s, then leaves. A sting = hit. | Buzzing hive; the swarm is visibly slower than the spider | 800 m |

### 4.3 Additions approved for v1

| Hazard | Behavior | Telegraph | Intro height |
|---|---|---|---|
| **Crumbling Bark** | Wall sections that crack and fall away about 0.5 s after you land on them | Visible cracks, then shaking and dust when touched | 750 m |
| **Slippery Moss** | Mossy wall patches. The spider slides down much faster while clinging | Always visible (green, glistening) | 300 m |
| **Swooping Hornbill** | Dives diagonally across the screen | A warning arrow at the screen edge ~1 s before, plus a call | 1500 m |
| **Rival Monkey (mini-boss)** | Appears at the top of the screen for a ~20 s encounter and throws coconuts at the spider's current X | Wind-up throw animation; uses the falling-object "!" marker | First at 1000 m, then every ~1000 m. It gets faster each time. |

**Power-ups (pickups), all in v1**

### 4.4 Backlog (not in v1)
| Idea | Behavior |
|---|---|
| **Spiders on threads** | Drop down on silk, pause, then reel back up |
| **Venus Flytrap** | Mouth on the wall that snaps shut when you land next to it |
| **Sticky Sap** | Slows your next jump (shorter arc) |
| **Chameleon** | Camouflaged on the trunk. Tongue lashes across a lane after a shimmer |
| **Army Ant stream** | A column of ants marches down one wall and temporarily closes it |
| **Wind Gusts** | Zone-wide sideways push on mid-air jumps |
| **Rain / Storm zone** | All bark is slippery and lightning flashes |
| **Poison Dart Frog** | Hops between walls in an arc |

**Power-up list**
| Idea | Effect |
|---|---|
| **Coconut Helmet** | Blocks 1 hit |
| **Toucan Taxi** | A toucan carries you up about 75 m and is invulnerable meanwhile. It still counts toward score and cash. |
| **Slow-Mo Fruit** | Slows hazards for 5 s |
| **Firefly Lantern** | Widens the visible area in the darkest night zones for 10 s (fits the moonlit art direction) |

*(Cash Magnet and Golden Bill were cut, because cash is earned only from score. See §3.3.)*

---

## 5. Difficulty Scaling

Obstacles get more frequent, faster, and more varied with height. The level is built **procedurally from hand-made "chunks"** (see §7).

| Height | Zone feel | Hazard pool | Density | Auto-scroll |
|---|---|---|---|---|
| 0–250 m | Tutorial / forest floor | Spikes, falling objects, plus helpers | Low | 40 px/s |
| 250–750 m | Lower canopy | + Robins, Slippery Moss, Snakes | Low → Medium | 60 |
| 750–1500 m | Mid canopy | + Spore Mushrooms, Bees, Crumbling Bark, Rival Monkey #1 (1000 m) | Medium | 80 |
| 1500–2500 m | Upper canopy | + Hornbills; more combos | Medium → High | 105 |
| 2500–3000 m | Emergent layer | Denser combos, faster timings, sway-heavy vines | High | 130 |
| 3000 m+ | "Endless" | All hazards, combos, faster timings | Very high, keeps scaling | +8 px/s per 1000 m (capped) |

Rules:
- **Difficulty score = f(height)** decides which chunks are allowed, and the weight and speed of each hazard.
- Guarantee a **"breather" chunk** (helpers only) every 150–250 m.
- **Never generate an impossible layout.** Every chunk is designed and tested to be clearable, and chunk joins are checked.
- Helpers become *rarer* at high altitude (fewer vines and fungi).

---

## 6. Zones & Visual Style

### 6.1 Art direction ✅ Concept 3: Moonlit Bioluminescent Chalk (indie anime sketch)

The first, rounded cartoon batch was rejected because it lacked depth. The chosen direction is **Concept 3**:
- **Angular, faceted shapes** rather than round ones. Every object has visible planes.
- **Cel shading:** a hard light/shadow split, plus a thin rim highlight from the moon.
- **Chalky, slightly wobbly light lineart** over dark fills, with hatching in the shadows.
- **Depth:** furrowed bark plates in relief, cylindrical trunk shading, 3–4 hazy background layers, and blurred foreground fronds (depth of field).
- **Bioluminescence:** glowing fungi light up the bark around them. Fireflies add movement and life.
- **The hero:** a fuzzy **jumping spider**: black velvet body, cyan moon rim light, six visible eyes (two big glossy front eyes), iridescent teal-to-violet fangs. See §6.2.1.

**Style iterations** (same scene and palette as Concept 3, different *drawing style*):
| File | Line | Shape language and rendering | Hero proportions (drawn on the old monkey hero) |
|---|---|---|---|
| `concept3_moonlit_chalk.png` | Thin chalky light lines, hatching | Angular planes, two-tone cel + rim light | Base |
| `concept3_S1_heavy_ink.png` | **Thick black brush ink** with a faint moonlit halo | Chunky, simplified silhouettes. **Solid black shadows** (comic style). | **Chibi**: bigger head, thicker, shorter limbs |
| `concept3_S2_painterly.png` | **No outlines**. Form comes only from light. | Three tones (light, shadow, core shadow), brush-textured edges, frilly fungus caps, long leaves | **Lanky**: smaller head, long thin limbs, long swept hair |
| `concept3_S3_shard.png` | Faint facet seams | **Low-poly crystal.** Every object is triangulated into lit facets. Zig-zag fungus edges, jagged leaves. | Base, geometric tuft |
| `concept3_S4_rough_pencil_bw.png` | **Rough graphite**, 3 overlapping sketchy passes | Black and white on paper, cross-hatched shadows, visible construction lines | Base |

Other files: `concept3A/B/C_*` are palette variations of the base style (possible zone palettes, §6.2). `concept1_*` and `concept2_*` are earlier directions that weren't chosen.

**[OPEN]** Pick a drawing style (base, S1, S2, S3, S4, or a mix such as S3 facets with S1 ink lines).

These are scripted vector placeholders (SVG sources sit next to the PNGs). Final art should be redrawn in this style. See §6.3 for tools.

### 6.2 Zones (proposed: zones change palette, not style)
- Layered **parallax background**: far canopy, mid foliage, near leaves, plus a blurred foreground. Palette shifts with height:
  1. 0–750 m, **Moonlit Floor**: base Concept 3 (teal and magenta)
  2. 750–1500 m, **Mist Canopy**: 3A Deep Teal Mist
  3. 1500–2500 m, **Spirit Canopy**: 3B Spirit Forest Violet
  4. 2500–3000 m, **Storm Crown**: 3C Storm Night (rain makes the bark slippery)
  5. 3000 m+, **Above the Clouds**: a clear star field and huge moon. New palette, to be designed later.
- Zone changes blend over ~50 m (palette crossfade) and line up with milestone banners.
- Trunk textures tile vertically. Wall decorations (knots, moss, pockets) are TileSet-based.

### 6.2.1 Pixel-art direction ✅ (2026-12-05): "Velvet moonlit" pixel sprites
The hero and base assets are now **hard-pixel sprites** built in Pixelorama, matching the Velvet Silhouette spider:
- Limited ramp per material; light from the top-left; a lower core-shadow band for volume.
- A cold moon **rim light** on top edges; a near-black `#07070c` outline; dark seams where parts overlap.
- **Hero:** `spider/spider_velvet.pxo` (48×48; Body + Details layers). It has six visible eyes: two big front eyes, a smaller pair above them, and two side eyes.
- **Base assets:** `assets/pixel/base_assets.pxo`, with layers Environment, Hazards, Creatures, Powerups and Currency_FX. There is one PNG per sprite in `assets/pixel/`, and `atlas.json` holds the rects.
  - Environment: bark wall tile 48×96 (tiles vertically; mirror it for the right wall), crumbling bark block, branch, vine tile, bounce fungus, slippery moss
  - Hazards: spikes, coconut, rock, falling branch, drop "!" marker, spore mushroom, spore
  - Creatures: robin, swooping hornbill, rival monkey (throw pose), snake pocket (glowing eyes = lunge telegraph), snake lunge, bee hive, bee
  - Power-ups: coconut helmet, Toucan Taxi, Slow-Mo Fruit (a plum with a clock face), Firefly Lantern
  - Currency and FX: Fly Coin 24 and 16, firefly particle, Leaf Trail particle
- **Shared style, own colours:** every sprite uses the same rendering (velvet fur tufts, glossy eyes with a ring and white glint, top rim light, dark seams, outline). Each object keeps natural colours suited to it: brown robin with an orange breast, green snake with ochre diamonds, an amber papery hive, and so on.
- Wall-mounted sprites are drawn for the **left** wall. Flip them horizontally for the right wall.
- **Spider animations ✅ (first pass):** `spider/spider_anim.pxo` (48×48 frames, one animation tag per move). Strips and timing are in `assets/pixel/anim/spider_*.png` and `spider_anim.json`.
  | Tag | Frames | FPS | Loop | Used for |
  |---|---|---|---|---|
  | idle | 4 | 6 | yes | menus, revive |
  | blink | 2 | 10 | no | play randomly over idle/cling |
  | cling | 4 | 6 | yes | holding the LEFT wall (flip for right) |
  | crouch | 2 | 12 | no | the instant before a leap |
  | leap | 2 | 12 | no | launch, then switch to air |
  | air | 2 | 10 | yes | mid-jump |
  | land | 3 | 14 | no | hitting a wall |
  | hang | 4 | 6 | yes | on a vine or branch (grip point at top centre) |
  | aim | 3 | 10 | no, hold last | slingshot pull-back while aiming |
  | struggle | 4 | 14 | yes | grip fatigue / slipping, with sweat |
  | hit | 4 | 14 | no | knockback tumble with X eyes |
  | fall | 2 | 10 | yes | dropping off-screen |
- **Effect animations ✅ (first pass):** `assets/pixel/anim/fx_anim.pxo` (32×32 frames, tagged). Strips are in `fx_*.png`, timing in `fx_anim.json`.
  - jump dust, land impact, hit spark, stun stars, fungus boing ring, spore puff
  - Fly Coin "+1" pop, sweat drop, vine snap, Leaf Trail leaf, milestone confetti leaves, grip-scrape chips
  - aim arrow dot and arrow head
- Generators: `tools/art/pixel_kit.py`, `tools/art/gen_spider_anim.py`, `tools/art/gen_fx_anim.py`. The scripts that made the still sprites were deleted along with `concept-art/`.

### 6.3 In-engine rendering (Godot)
This style maps directly onto Godot 2D features, so a lot of the look comes from the engine, not painted pixels:
- **CanvasModulate** sets the night tint per zone. **PointLight2D** on each glowing fungus and on fireflies gives real bioluminescent light on bark, the spider, and hazards.
- **Normal maps** on bark and the spider (optional) make the cel lighting react to those lights.
- **WorldEnvironment glow** handles bloom on fungi, the aim arrow, and the trail.
- **GPUParticles2D** handles rain, fireflies, petals, the Leaf Trail, and sweat drops.
- **Parallax2D** layers (Godot 4.3+) handle background depth. A blur shader handles foreground fronds.

### 6.4 Art tools to download
| Tool | Cost | Linux | Use it for |
|---|---|---|---|
| **Krita** ⭐ | Free | ✅ native | **Main drawing app.** Excellent brushes for sketchy and anime lineart, layers for line, flat, cel shadow, and rim. Animation timeline for sprite frames. Start here. |
| **Inkscape** | Free | ✅ | Vector work. Good for crisp angular cel shapes like the concepts, the UI, and icons. Exports PNGs at any size. |
| **Blender** (Grease Pencil) | Free | ✅ | 2D drawing and animation in a 3D space. Or model the spider in 3D, cel-shade it, and render sprite frames for consistent angles. |
| **OpenToonz** | Free | ✅ | Professional frame-by-frame 2D animation (the open-source tool behind Studio Ghibli's pipeline). Good for the spider's leap, slip, and struggle cycles. |
| **Godot Skeleton2D / Polygon2D** | Free (built in) | ✅ | Cut-out bone animation. Draw the spider's parts once (abdomen, head, eight legs, palps) and animate in-engine. Much less drawing than frame-by-frame. |
| **Spine** | $69–$369 | ✅ | Industry-standard 2D skeletal animation with mesh deformation (squash and stretch, a flowing scarf). Has a Godot runtime. Optional upgrade over Skeleton2D. |
| **GIMP** | Free | ✅ | Photo-style touch-ups and texture work |
| **Laigter** | Free | ✅ | Auto-generates **normal maps** from 2D sprites for Godot's 2D lighting |
| **Free Texture Packer** | Free | ✅ | Packs sprites into atlases (Godot can also import sprite sheets directly) |
| **Lospec / Coolors** | Free (web) | — | Palette building and keeping zone palettes consistent |
| Clip Studio Paint | ~$50 | ❌ Win/Mac/iPad | The anime industry standard, but not on Linux. Use it only if you have another machine. |
| **Drawing tablet** (Wacom, Huion, XP-Pen) | $40–$400 | ✅ (Wacom native; Huion/XP-Pen via OpenTabletDriver) | Strongly recommended for lineart. An entry-level ~$50 tablet is enough to start. |

**Suggested pipeline:** sketch and ink in **Krita** (one layer each for line, flats, cel shadow, and rim light). Export body parts as separate PNGs. Rig the spider in **Godot Skeleton2D**. Generate normal maps with **Laigter**. Do glow, fog, rain, and lights in-engine (§6.3).

---

## 7. Level Generation

- **Chunk-based procedural generation.** Each designer-made chunk is about 1 screen tall (around 40 m). Chunks carry tags: `difficulty_min`, `difficulty_max`, `zone`, `type` (normal / breather / challenge), and `weight`.
- Spawn chunks ahead of the camera (about 2 screens of buffer). Free chunks once they're below the camera (object pooling).
- Seeded RNG, so we can reproduce bugs and later add a "Daily Climb" with the same seed for everyone.
- Hazard parameters (speed, interval) scale with difficulty at spawn time, so one chunk stays useful across many heights.

---

## 8. Meta / Progression

### 8.1 Shop (v1) ✅
- Reached from the **Shop** button directly **below Play** on the main menu.
- v1 inventory has **one item: Leaf Trail**. A stream of glowing leaves follows the spider through every jump and launch (see concept 3B). **Price: 25 Fly Coins ✅.**
- Items are bought once and then **equipped/unequipped** (toggle). There is one trail slot.
- The shop is built data-driven (an item list resource), so new items only need an entry and an asset.

### 8.2 Backlog shop ideas
- More trails (sparkles, fireflies, rainbow)
- Spider skins: golden, ninja, astronaut, pirate
- Starting boosts (single use): start at 250 m, start with a helmet
- Missions and daily challenges that award bonus Fly Coins

---

## 9. UI / Screens

1. **Splash / Loading**
2. **Main Menu:** big **Play** button with the **Shop** button directly below it. Also shows best height, Fly Coins balance (coin icon), and Settings. Leaderboard comes later.
3. **HUD:** current height (top center), Fly Coins count with the coin icon (top right), pause (top left)
4. **Pause:** resume, restart, settings, quit
5. **Revive prompt** (on falling, once per run): "Watch an ad to revive?" with a 5-second countdown ring, a **Revive** button, and **No thanks**. See §11.
6. **Game Over:** height, best, Fly Coins earned, Retry (one tap), Home
7. **Shop:** item list (v1: Leaf Trail), price, Buy / Equip button, balance
8. **Settings:** music, SFX, haptics, privacy and data

---

## 10. Audio & Feel

- Upbeat percussion-driven jungle loop. Intensity layers get added with height.
- SFX: jump whoosh, vine swing, fungus boing, branch twang, robin chirp, snake hiss, buzzing, spore puff, milestone fanfare, coin chime
- **Haptics:** light tick on landing, medium on bounce, strong on hit
- Juice: squash and stretch on landing, screen shake on hits, particles on milestones

---

## 11. Monetization & Services

### 11.1 Revive with a rewarded ad ✅ (mechanic now, ads later)
- When the spider falls off-screen, the game freezes and shows the **Revive prompt**. This happens **once per run**.
- **Revive:** the spider reappears clinging to the nearest safe wall in the lower third of the screen. It has **2 s of invulnerability**, and hazards within one screen are cleared. Auto-scroll eases back in.
- **No thanks** or the countdown expiring takes you to Game Over.
- **No ad SDK yet.** All calls go through an `AdService` interface (autoload singleton) with `show_rewarded(on_reward, on_fail)`. The v1 `StubAdService` shows a fake 2-second "Ad placeholder" overlay, then grants the reward. When real ads come (e.g. AdMob via the Godot plugin), only a new `AdService` implementation is needed and the game code doesn't change.
- If no ad is available (later, with real ads), hide the Revive button and go straight to Game Over.

### 11.2 Later options (not mutually exclusive)
- **Free with ads:** rewarded ads only (double coins, continue once per run). Optional interstitial every N runs. Remove-ads IAP.
- **IAP:** Fly Coin packs, skin bundles
- **Premium:** a one-time price with no ads
- **Services:** Google Play Games / Apple Game Center for leaderboards and achievements, cloud save
- Privacy: App Tracking Transparency on iOS, a consent dialog (GDPR/UMP), and age rating considerations (COPPA, if aimed at kids)

---

## 12. Open Questions

**Resolved:**
- Controls: tap to leap between walls; on vines/branches, hold and aim a slingshot arrow, which snaps after ~4.5 s
- Grip fatigue: a struggling/slipping animation, then the spider slides down
- Hits: knockback + stun
- Camera: auto-scroll that speeds up, pauses while aiming, and hazards keep moving
- v1 extras: power-ups, crumbling bark, moss, hornbill, rival monkey
- Currency icon: a gold coin with a fly (Fly Coins); replaced the green banana bill
- Shop: below Play, with one trail
- Revive: a rewarded-ad button using a stub ad service
- Art: cartoon
- Engine: Godot for both platforms

Also resolved:
- Art: Concept 3 (moonlit chalk anime sketch)
- Cash comes from score only
- Leaf Trail costs 25
- Committed leap
- iOS deferred, Android first

Still open (see also §15):
0. **Android release:** package name (placeholder `com.junglejump.game`), release keystore, and a real-device test.
1. **Drawing style:** base Concept 3, S1 Heavy Ink, S2 Painterly, S3 Shard, S4 Pencil, or a mix? (Palettes 3A/3B/3C could still serve as zone colors.)
2. ~~Hero design~~ ✅ resolved: the Velvet Silhouette jumping spider (§6.2.1).
3. **Later monetization:** remove-ads IAP, Fly Coins packs, or rewarded ads only?
4. **Spider hero follow-ups:**
   - Which spider render: Storybook (faithful to the reference), Shard Fuzz, or Moonlit Chalk? (`spider/`)
   - Rival Monkey mini-boss: keep it (a monkey bothering the spider) or swap it (e.g. a wasp)?
   - Use spider-specific mechanics: a silk safety line as the once-per-run revive, or a web-shot anchor?

---

## 13. Proposed Milestones (Development)

| Phase | Deliverable |
|---|---|
| **M0 — Prototype** | Godot project. Tap-to-leap wall jumping. Vine/branch hang with hold-and-aim launch arrow. Auto-scroll camera that pauses while aiming. Fall = game over. Height counter. Greybox art. *Goal: is jumping and aiming fun?* |
| **M1 — Core loop** | Fungi, spikes, falling objects, knockback/stun. Chunk generator. Milestone banners. 1 Fly Coin per 100 m. Game-over screen. |
| **M2 — Hazards** | Robins, snakes, spore mushrooms, bees, moss, crumbling bark, hornbill, rival monkey. Power-ups. Difficulty curve. |
| **M3 — Art & audio** | Final sprites, parallax zones, music, SFX, haptics, juice |
| **M4 — Meta** | Save data, main menu (Play + Shop below), shop with Leaf Trail, revive flow with `StubAdService`, settings |
| **M5 — Android release prep** | Android build to Play internal testing; real ad SDK behind `AdService`; store listing. (iOS via CI to TestFlight comes later.) |
| **M6 — Soft launch** | Tune the difficulty curve from analytics (median run height, death causes) |

---

## 14. Build Plan (2026-12-05) — base game

**Goal of the first build:** M0 + M1 playable end to end in Godot 4.7, using the pixel sprites that exist today. Art keeps arriving in parallel from the Pixelorama agent, so **code loads sprites by file path** (`assets/pixel/<name>.png`, `spider/spider_velvet_pixel.png`). Re-exporting a PNG under the same name updates the game with no code change. New sprite names need one line in `scripts/art.gd`.

### 14.1 Decisions made for the build (change any of these in `scripts/tuning.gd`)
| Topic | Choice |
|---|---|
| World scale | Viewport 720×1280, Camera2D **zoom 3** → the world is **240 px wide in sprite pixels**. Sprites draw 1:1 at 3× with nearest filtering. |
| Walls | Bark tile drawn so only its inner **28 px** show on each side (cylindrical trunk going off-screen). Play gap = 184 px. |
| Meters | 1 m = 32 screen px = 10.67 world px. One leap climbs ~5 m. |
| Auto-scroll | Piecewise: 0 m 40 → 250 m 60 → 750 m 80 → 1500 m 105 → 2500 m 130 → 3000 m 140 screen px/s, then +8 per 1000 m, capped at 200. (Merges §3.2 and §5, which disagreed.) Starts 2 s after the first tap. |
| Collision | Hand-rolled AABB/segment checks, not the physics engine. They're deterministic and frame-exact, which suits a seeded generator. |
| Chunks | Data-driven (`scripts/world/chunk_library.gd`): each chunk is 40 m tall, with entries placed by fraction of height. They're tagged `min_m`, `max_m`, `type`, and `weight`. A breather is forced every 150–250 m. |
| Hit recovery | After the 0.4 s stun the spider tumbles. A tap does a recovery hop toward the nearer wall, and touching a wall also recovers. |
| Revive | Included now, through the `AdService` stub (a 2 s fake ad). |
| Scenes | Two thin `.tscn` files (`main_menu`, `game`). Everything else is built in code for now and can be moved into editor scenes later. |

### 14.2 What the first build contains
- **Player:** cling, committed leap (with an 80 ms tap buffer), grip fatigue (2.5 s, or 0.5 s on moss) with tremble and sweat then slipping, vine/branch hang with slingshot aim, quick-tap default launch, 60% dotted arc preview, fray at 3 s and snap at 4.5 s, knockback + stun + tumble + invulnerability flashing.
- **Objects:** wall spikes, slippery moss, bounce fungus, branch, swinging vine, falling objects with a "!" warning (coconut, rock, branch), robins (horizontal and vertical).
- **Camera:** never moves down, auto-scroll pauses while aiming and eases back in over 0.3 s, screen shake on hits, red danger vignette near the bottom.
- **Meta loop:** height HUD, live Fly Coins (+1 per 100 m), milestone banners, personal-best line and banner, pause, revive prompt (once per run), game over, save file, main menu (Play with Shop below), shop with the Leaf Trail (25 coins, buy/equip).

### 14.3 Next up (in order)
1. Playtest and tune leap and launch numbers (M0 "is it fun?" gate).
2. M2 hazards: snakes, spore mushrooms, bees, crumbling bark, hornbill, rival monkey; power-ups (helmet, Toucan Taxi, Slow-Mo, Lantern).
3. M3: spider animation frames from the art agent (idle, leap, struggle, hang, tumble), parallax zones and palette crossfade, PointLight2D on fungi and fireflies, audio, haptics tuning.
4. Android export preset and a device test.

### 14.4 Art requests for the Pixelorama agent (nice-to-have, not blocking)
- Spider frames, as `spider/spider_<anim>.png` strips or a SpriteFrames export: `idle`, `leap`, `struggle` (2–4 frames), `hang`, `tumble`.
- Vine anchor/leaf clump (the top of the vine currently uses a placeholder).
- Parallax background layers per zone.
- A pixel UI font, plus button and panel 9-slices.

### 14.5 Running and testing
- Godot binary: `~/.local/share/godot-bin/Godot_v4.7.2-stable_linux.x86_64` (open the folder in the editor, or run the binary with `--path .`).
- Desktop controls: click/tap = leap; on a vine or branch, click-drag back and release to slingshot. Space = tap, Esc = pause.
- **Smoke test** (headless, 23 checks, keeps your save): `godot --headless res://tests/smoke_test.tscn`
- **Screenshots:** `godot res://tests/screenshot.tscn -- <out_dir>`
- The run seed prints to the console on each run, for reproducing generator bugs.


---

## 15. Build Status (2026-12-05, end of autonomous session)

| Phase | Status | Notes |
|---|---|---|
| **M0 Prototype** | ✅ | Wall leap, hold-and-aim launch, auto-scroll that pauses while aiming, fall = game over |
| **M1 Core loop** | ✅ | Fungi, spikes, falling objects, knockback/stun, chunk generator, milestones, Fly Coins, game over |
| **M2 Hazards** | ✅ | Robins, snakes, spore mushrooms, bees, moss, crumbling bark, hornbill, rival monkey; all four power-ups; 31 chunks with intro heights per §4 |
| **M3 Art & audio** | ✅ first pass | Spider uses the art agent's 12 animations; FX strips wired (jump dust, land, hit spark, stun stars, boing, spore puff, coin pop, sweat, grip scrape, vine snap, confetti, aim dots). 5 zone palettes with 50 m crossfade, procedural 3-layer parallax, rain + darkness in Storm Crown, stars above the clouds, PointLight2D glow on fungi, spores, hives, pickups and the spider. 29 procedural SFX, a 2-layer music loop (top layer fades in with height), heartbeat, strain loop, haptics. |
| **M4 Meta** | ✅ | Save data, main menu (Play, Shop below, Settings), shop with Leaf Trail, revive with `StubAdService`, settings (music/SFX/vibration, privacy note, reset progress), pause menu, run history and death causes |
| **Ads** | ✅ test mode | Poing AdMob plugin v5.1.0 (`addons/admob`), Gradle build. `AdService` runs UMP consent, initializes Mobile Ads and preloads a rewarded ad for the revive; Settings shows "Ad privacy options" when UMP requires it. Uses Google's **test** app ID and rewarded unit ID. Verified on emulator: SDK initializes and a test rewarded ad loads. Desktop builds keep the fake 2 s ad. |
| **M5 Android** | 🟡 | `export_presets.cfg` builds `build/JungleJump-debug.apk` (58 MB, arm64 + armv7, launcher icons). Verified on an x86_64 emulator that the app launches and runs a game without script errors; the emulator's software GPU can't render Godot shaders, so **visuals still need a real-device check**. No release keystore, store listing or real ads yet. |
| **M6 Soft launch** | 🟡 tooling | Local run history (last 100 runs: height, cause, time) + median shown on the menu. `tests/bot_sim.tscn` autoplays runs for tuning. |

### 15.1 Tuning results (bot playtests, 12 runs each)
| Bot | Median | Range | Main causes |
|---|---|---|---|
| skill 0.7 ("good player") | 1537 m | 487–2142 m (5 runs hit the 5-min cap) | mixed: snake, robin, spikes, drops, fell behind |
| skill 0.35 ("casual") | 709 m | 102–1794 m | spikes, robins |

Changes made from these results (all in `scripts/tuning.gd`):
- **Knockback now pops the spider up** (`KNOCKBACK` y −80 → −220, `RECOVER_V` y −260 → −340). Before, one hit cost ~100 px and was nearly always fatal; the early bot died to spikes in 12/12 runs at a ~140 m median.
- **Spikes on the wall you just left can't snag you** for 0.12 s (`LEAVE_GRACE`). Leaping away from spikes just above you used to count as a hit.
- **Recovery hop keeps going the way you were knocked** instead of back toward the hazard.
- **Hazards use a hurtbox 2 px smaller per side** than the pickup/landing box; spike hit box trimmed to 14×30.

**Known design tension:** leap height is fixed (~5 m), so landing spots form a lattice, and the only way to shift it is to wait for grip fatigue to slip you down. With auto-scroll, dodging a spike that lines up exactly with your next landing is tight. Options if playtests agree: shorter grip before slipping, a "hold to slide" gesture, or chunk rules that keep same-wall spikes ≥ 120 px apart.

### 15.2 Code map
- `scripts/game.gd`: run controller (camera, scroll, zones, boss, power-ups, revive, game over)
- `scripts/player/spider.gd`, `aim_preview.gd`: hero states, input, animation, FX
- `scripts/objects/*`: one class per object (`JJObject` base: hit rect, wall mirroring, slow-mo time)
- `scripts/world/`: `level_generator.gd`, `chunk_library.gd` (all chunk data), `zones.gd`, `backdrop.gd`, `walls.gd`, `darkness.gd`, `decor.gd`
- `scripts/ui/`: HUD, overlays (pause/revive/game over), settings, main menu + shop, UI kit
- `scripts/autoload/`: `GameState` (save, shop, stats), `AdService` (stub), `Audio`
- `tools/audio/gen_sfx.py` regenerates all SFX; `tools/audio/music/*.mid` are the music sources
- `tests/`: `smoke_test.tscn` (39 checks), `bot_sim.tscn` (autoplay), `screenshot.tscn` (menu, aim, gallery, each zone)

### 15.3 Running
- Play: `~/.local/share/godot-bin/Godot_v4.7.2-stable_linux.x86_64 --path .`
- Smoke test: `godot --headless res://tests/smoke_test.tscn`
- Bot playtest: `godot --headless --fixed-fps 60 res://tests/bot_sim.tscn -- <runs> <skill 0..1>`
- Android debug APK: `godot --headless --export-debug "Android" build/JungleJump-debug.apk`, then `adb install -r build/JungleJump-debug.apk`

### 15.4 Art requests (updated)
Already delivered and wired: spider animations, FX strips.

**Delivered 2026-12-05, not wired yet** (generator: `tools/art/gen_extras.py`; drawn in the velvet style: #07070c outline, top-left light, core-shadow band, moon rim on top edges, fuzzy tufts). Pixelorama projects: `assets/pixel/backdrop.pxo` (layers Far/Mid/Near), `assets/pixel/extras.pxo` (Environment: vine anchor, Sky: moon, Hazards: warning arrow), `assets/pixel/ui/ui.pxo` (Buttons, Panel, Font). The PNGs stay the files the game loads.
| Request | File(s) | How to use |
|---|---|---|
| Vine leaf clump | `assets/pixel/vine_anchor.png` (28×20) | Centred sprite at `(0, -4)` on the vine node; replaces the drawn circles in `vine.gd`. |
| Rival Monkey vine | reuse `vine_tile.png` | Same region/repeat setup as `vine.gd` (`region_rect = Rect2(0, 0, 16, 380)`) instead of `draw_line`. |
| Parallax layers | `assets/pixel/bg_far.png`, `bg_mid.png`, `bg_near.png` (240×640, tile vertically) | Light grey art, made to be multiplied by the zone colours: set as each `Parallax2D` child sprite (`centered = false`) and keep `modulate = pal.far/mid/near`. The mid grey is about 0.7, so scale modulate up (about ×1.3) if the zones look darker than before. `bg_near` only covers x < 44 and x > 196, so the play area stays clear. |
| Moon (Above the Clouds) | `assets/pixel/moon.png` (56×56, soft dithered halo) | Not tinted. Place it high on a slow layer (scroll ≈ 0.05) and fade it in with `stars`. |
| Hornbill warning arrow | `assets/pixel/hornbill_warning.png` (20×16, points right) | Swap in for `fx_aim_head` and drop the red `modulate`. The existing rotation works. |
| UI 9-slices | `assets/pixel/ui/ui_button.png`, `_hover`, `_pressed`, `_disabled` (24×24), `ui_panel.png` (32×32) | `StyleBoxTexture`, texture margins 4 px (button) / 5 px (panel), `TEXTURE_FILTER_NEAREST`, draw at 4× scale to match the old 4 px borders (`StyleBoxTexture` has no scale, so upscale the PNG at load or use `region` + `axis_stretch`). |
| Pixel UI font | `assets/pixel/ui/pixel_font.fnt` + `pixel_font.png` | BMFont, size 9 (5×7 caps, digits, punctuation). Lowercase maps to caps. Use font sizes that are multiples of 9 (36, 45, 54…) to keep pixels crisp; white glyphs, so `font_color` tints it. |

**Still open:**
- Optional: snake/monkey/bee/robin animation frames (all single-frame now)
