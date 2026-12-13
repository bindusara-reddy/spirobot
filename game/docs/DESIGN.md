> This design proposal includes planned features. See [the play guide](../README.md) for current controls and chapters.

# Coil & Collar — Game Design Document (T1)

**Working Title:** *Coil & Collar*  
**Genre:** Physics-comedy stealth-chore sandbox (3D, third-person)  
**Engine:** Godot 4.7+ (Jolt Physics 3D @ 120 Hz, GDScript + ONNX/MLP inference)  
**Core Reference:** Feel of slapstick everyday-chore physics comedy — **100% original characters, names, art, and narrative**.

---

## 1. Premise & Original Cast

### Premise
**Arthur Vane** (factory stamp `#SR-22`) is a dressed humanoid robot fitted with **six visibly mechanical SpiRob limbs** — tapered 22-link self-similar FreeCAD mechanisms (ratio $q = e^{-0.22 \cdot 30^\circ} \approx 0.891$, exposed pivot hubs, machined twin spools, and cable tendons) — styled in a **mid-century spy-comedy** aesthetic (trench coat, tweed fedora, oversized spectacles, clip-on bow tie) trying to pass as an ordinary resident at 14 Alder Terrace.

Nobody suspects a thing — as long as Arthur finishes mundane household chores without shattering crockery, letting a bright mechanical SpiRob limb curl 470° out of his sleeve, or knocking his hat into the toaster.

### Core Gameplay Twist: Intent-Driven RL Comedy
Instead of manually puppeteering individual joints, **the player gives high-level human intent** (*walk there, reach for that mug, grip, lift, tuck in*) and **a trained RL policy drives the SpiRob cable tensions** (`set_tension(left, right)` per arm) in real time under 120 Hz Jolt physics.

Why this creates comedy:
- **Logarithmic-spiral over-commitment:** SpiRob arms naturally roll into tight spirals when curling — great for wrapping around a mug handle, hilarious when the tip keeps spiraling and hooks the spoon, sugar bowl, and tablecloth along with it.
- **Compliant recoil & spool whine:** Releasing tension too fast snaps a link chain back straight, flinging lightweight props across the room.
- **Physics disguise:** The fedora, spectacles, and coat lapel are real rigid/jointed props attached to Arthur's torso. Lurching forward or swinging an arm past the brim knocks the hat off — forcing an awkward one-handed recovery before anyone looks over.

### Cast (Original)
- **Arthur Vane (`#SR-22`):** Polite, earnest, mildly panicked robot tenant. Torso housing contains visible spinning aluminium cable spools behind a buttoned coat flap.
- **Mrs. Mable Crump:** Sharp-eyed landlady / next-door neighbor who drops by the kitchen pass-through window with a crossword puzzle. Mostly distracted, immediately turns toward loud clatter or bright exposed hardware.
- **Biscuit:** Mrs. Crump's orange tabby cat (Levels 2+); irresistibly drawn to curling tentacle tips and dangling cable loops.
- **Inspector Percy Flinch:** Municipal building & appliance inspector (Level 5); carries a clipboard and a suspiciously loud tape measure.

---

## 2. Controls (Godot Input Map Contract for T5 / T8)

Designed so **mouse + keyboard** (and gamepad) feel effortless to learn in 10 seconds while feeding clean intent vectors straight into the RL policy:

| Input | Action Name | Intent Meaning |
| --- | --- | --- |
| `W / A / S / D` | `move_forward/back/left/right` | Torso locomotion target velocity in XZ plane |
| `Mouse Move` | `aim_cursor` | Raycasts a 3D reach target on counters/objects for the active arm |
| `LMB` (hold) / `E` | `grasp_hold` | Sets `grasp_intent = 1.0` (spiral-wrap & hold); release sets `0.0` (uncoil) |
| `RMB` / `Q` | `swap_arm` | Toggles active arm (`arm_L` / `arm_R`); hold both `LMB+RMB` for two-handed carry |
| `Scroll` / `R` / `F` | `reach_height_up/down` | Adjusts reach target elevation (`+Y / -Y`) for lifting, pouring, and placing |
| `Shift` (hold) | `fine_mode` | Caps movement speed and cable tension ramp to `0.4×` for delicate pouring |
| `Space` (hold) | `act_normal` | **Tuck pose:** pulls stray tentacles toward sleeves, straightens torso, slows suspicion gain |
| `Tab` | `re_equip_hat` | Quick-targets the dropped fedora if within arm's reach |
| `Backspace` / `F5` | `restart_level` | Instant level reset |

> **Design rule for T5/T8:** Even before the locomotion RL policy (`Policy B`) is trained, torso movement (`WASD`) uses a spring-damped upright body controller with subtle tentacle-leg wobble so the player can immediately play **Level 1 (Kitchen)** using the trained manipulator arm policy (`Policy A`).

---

## 3. Suspicion Meter ("Totally Human" Gauge)

A single diegetic HUD bar (`0%` to `100%`) plus an eye-cone / attention icon above the active NPC.

### Tiers
| Range | State | NPC Behavior & Feedback |
| --- | --- | --- |
| `0–39%` | **Unremarkable Neighbor** | Normal idle loop (crossword, sipping tea); occasional casual glance. |
| `40–79%` | **Squinting Hard** | NPC turns toward Arthur more often, mutters suspiciously (*"Arthur, did your wrist just wind up like a garden hose?"*). Decay rate halves. |
| `80–99%` | **One Crash Away** | Subtle red vignette + heartbeat spool-hum; NPC leans in to inspect. |
| `100%` | **Cover Blown** | Comedic freeze-frame local paper headline (*"ALDER TERRACE TENANT REVEALED AS 22-LINK CABLE ACTUATOR"*) + instant retry. |

### Suspicion Triggers (Tunable Constants for T8)
- **Disguise missing in NPC sightline:** Fedora off `+8%/s`; spectacles off `+4%/s`; coat popped open exposing chest spools `+12%/s`.
- **Unnatural arm spiral in NPC sightline:** Active arm total curl $> 180^\circ$ while empty (no prop hiding the curl) `+5%/s`.
- **Noise / physics impact:** Any rigid prop collision impulse above threshold triggers an instant NPC glance (`3.0s`) plus `+5%` (clink), `+10%` (dropped pot/plate), or `+15%` (shattered ceramic mug).
- **Spilled coffee / mess in sightline:** `+4%` burst when noticed.
- **Suspicion decay:** `-4%/s` (`-2%/s` in tier 2) whenever disguise is intact, `act_normal` or low curl is held, and no loud impact occurred in the last `2.5s`.

---

## 4. Priority Level Blueprint — Level 1: Kitchen ("Morning Coffee", T8)

This is the vertical slice and primary build target for **T8**.

### Layout
A compact `5 m × 4 m` 1970s kitchenette built from readable, high-contrast primitive/mesh props:
- **L-shaped counter** (`height = 0.90 m`):
  - Left zone: **Dish rack** with 1 primary ceramic **Mug** (+ 1 spare mug in case Arthur crushes/drops the first one) and a **Coaster**.
  - Center zone: **Coffee Maker** with a chunky pull-down **Brew Lever** and removable glass **Carafe** (pre-warmed or brews in 3 seconds when lever is pulled), plus a **Sugar Bowl** (optional bonus cube) and a **Toaster** right under a low shelf.
  - Right zone (back wall): **Pass-through Serving Window** with a wooden **Serving Tray** where **Mrs. Crump** sits on the dining side.
- **NPC Rhythm (Mrs. Crump):**
  - Alternates `6.0 s` *Looking down at crossword* (safe window for big spiral grabs!) and `3.5 s` *Glancing into kitchen* (telegraphed `1.0 s` early by a teacup clink + head turn).
  - Loud noises immediately interrupt the crossword phase and force a `3.5 s` glance.

### Chore Checklist (4 Verifiable Objectives)
1. **Place the Mug:** Spiral-grab the mug from the dish rack and set it upright (`up_dot > 0.85`) inside the coaster zone next to the coffee maker.
2. **Start the Brew:** Reach up and pull the coffee maker lever down (contact + downward displacement), triggering a 3-second gurgling brew animation.
3. **Pour the Coffee:** Wrap the carafe handle (or body), lift it (`Scroll`/`R`) over the mug, and tilt until the mug fill meter reaches `>= 75%` (holding `Shift` slows curl/tilt for clean pouring; tilting too far splashes dark droplets onto the counter).
4. **Serve Mrs. Crump:** Carry the filled mug to the serving tray in the pass-through window, release cleanly (`contacts == 0`, mug upright), with fedora on and suspicion `< 100%`.

### Signature Comedy Beats (Kitchen)
1. **The Overspiral Mug:** Pulling full tension (`1.0`) wraps the mug securely — and sometimes snags the spoon on the way up, clattering it against the backsplash.
2. **Hat-in-the-Toaster:** Reaching high for the brew lever can clip Arthur's own fedora brim; if it lands near the toaster, the toaster pops the hat dramatically into the air.
3. **Spare Mug Panic:** Dropping the mug off the counter shatters it (`+15%` suspicion + Mrs. Crump turns immediately), forcing Arthur to casually freeze (`Space`), wait for her to return to her crossword, and grab the spare mug from the rack.
4. **Spool Whine Tell:** Holding maximum tension for `> 3 s` emits a faint servo/spool whir; Mrs. Crump asks if the fridge compressor is acting up.

### Win / Score Summary
- **Pass:** Filled mug delivered upright on serving tray before `100%` suspicion.
- **Star Ratings (replayability):**
  - ★ Completed without cover blown
  - ★★ Under `40%` peak suspicion & zero broken mugs
  - ★★★ Bonus sugar cube dropped into mug before serving

---

## 5. Additional Chore Levels (Levels 2–5 Roadmap)

| Level | Setting | Chore Chain | Key Comedy / Escalation |
| --- | --- | --- | --- |
| **L2: Front Porch** | Narrow hallway + front door | Unlock deadbolt → take cardboard parcel → sign courier's clipboard with a spiral-wrapped pen → hand clipboard back. | Courier watches continuously (must keep fedora & coat closed); Biscuit the cat bats at Arthur's curling lower limbs. |
| **L3: Corner Grocer** | 2 aisles + self-checkout | Grab 3 items (round orange, milk carton, fragile egg carton) → place in basket → scan across beep pad. | Log-spiral grip effortlessly cradles round oranges, but high tension (`> 0.7`) cracks eggs; squeaky cart draws shoppers' gaze. |
| **L4: Office Breakroom** | Cubicle kitchenette | Staple a 3-page report → fill paper cup at water cooler → place on manager's tray → wave casually. | Paper cup crumples if over-squeezed; enthusiastic wave risks tangling in the Venetian blinds. |
| **L5: Routine Inspection** | Living room + kitchen | Hide 2 spare SpiRob spools inside closet → pour tea for Inspector Percy Flinch → deliver a "firm, normal human handshake". | Inspector actively patrols and inspects loud noises; final handshake tests holding steady moderate tension (`0.35–0.55`) without coiling up his forearm. |

---

## 6. Visual & Audio Direction
- **Visual contrast:** Warm retro-suburban pastels for rooms & props vs. Arthur's slate-charcoal coat/housing and signature **warm orange-to-coral gradient links** (`#ffaf49` → `#ff4376`, matching `arm.gd` and Blender). Keeping the robot palette unmistakable makes exposed-tentacle stealth immediately readable at a glance.
- **Diegetic UI:** Minimal HUD — suspicion meter (top-left), 4-item sticky-note chore list (top-right), subtle 3D reticle ring on the surface under the mouse cursor (turns green when within reach / amber when gripping).
- **Audio cues:** Soft clicking cable ratchets proportional to spool velocity, hollow ceramic clinks, coffee gurgle, Mrs. Crump's teacup-clink telegraph before looking over.
