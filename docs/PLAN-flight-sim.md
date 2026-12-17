# Plan: first-person UFO flight simulation (plain Ada to WASM)

Status: plan, M1 and M2 approved by Robert 2026-12-17. Commits stay local until Robert says push.
Language: English. Working title: "UFO System" (repo name only; the title is cleared by Robert before any listing).

## 0. Goal and constraints in one page

Turn this repo (a terminal state machine of about 2.3k lines) into a browser game that runs on desktop and phone. The player sits inside the craft and flies it with its own cockpit controls and instruments. Everything is plain Ada compiled to WASM; JavaScript is only a thin host (canvas, input, audio) where Ada cannot reach the browser (brain D-014).

Flight feel, described in our own words (no source text, numbers or footage details are copied):
- Smooth translation in any direction while the surrounding air moves at about 120 knots: the air has no grip on the craft. Zero lift, zero drag, no weather-vane effect.
- The body can turn about any axis, at any time, without banking into a turn and without changing where the craft is going. Nose direction and travel direction are separate quantities.
- Fast, low flight over water is normal and stays controllable.
- A warp-style transit mode, based on the idea of locally reshaping the spacetime metric by adjusting a hidden extra dimension: a bubble with a radius and a wall thickness, a throttle, a clock-rate change, a changed effective inertia, a changed refractive index of the vacuum, an energy budget, and transit modes for different media.

Binding rules for this project (from studio and fleet rules): own names, art, text, sound, numbers only; MIT licence; English in code, docs and commits; 0 warnings on GNAT 12.3 and 14 (-gnatwa -gnatwe), no suppressed warnings, no clamps or fallbacks (a failed check surfaces with file and line); red test committed before each fix; wasm built with -gnatp and a native -gnata smoke (D-027); native and wasm hashes must match; commit-pinned rawcdn.githack.com link per build; push only fetch plus fast-forward as Robert Boettcher (Sternenfisch); never push or merge without Robert's own Go; page defaults of D-025 (four languages, sound toggle, reduced motion, stamp plus version.txt, F9 report, Debug button); S-023 design (1 to 6 slots, each AI or human, state separate from rendering and input, serializable, deterministic, versioned, one command path).

## 1. Architecture

Four layers; dependencies point downwards only.

    web/ (JS host: canvas, input, audio)      <- no game rules, no state
      |  integer-only ABI (D-004)
    host/ (Ada: wasm exports, draw lists)     <- reads state, never writes it
      |
    kern/ (Ada, SPARK-ready, pure, no I/O)    <- the whole game state and rules
      |
    base/ (Ada: integer math, PRNG, hash, byte codec)

### 1.1 kern: the only place with game state

- One record World holds everything that matters: format version, tick counter, world seed, PRNG state, world parameters (wind field, sea state, cloud deck), and an array of 6 Slots.
- A Slot has: controller kind (Empty, Human, AI), an AI profile id, and a Craft record (position, velocity, attitude, angular rates, hull, heat, reactor energy, warp state, mode, ship clock).
- World never holds a pointer, a Float, a time-of-day clock, a screen coordinate or anything the renderer needs only to look good. Renderer-only data (particles, camera shake, music phase) lives in web/ or host/ and may be lost without changing the game.
- Time: fixed tick of 1/64 s (exact in binary, 15.625 ms). The host runs ticks at that rate from a wall clock accumulator; the kernel never reads a clock.
- Units are plain integers: position in micrometres, velocity in micrometres per second, angles in a 2^30 turn fraction or as a unit quaternion in Q30, ratios in parts per million. Reason: no Float means the same bits on native and WASM, and the ABI stays integer-only. 120 knots is 61 728 000 um/s (rounded; the exact rounding rule is a tested contract).
- Overflow is excluded by preconditions on every arithmetic step (needed because wasm runs without checks); the native -gnata run proves the preconditions hold in the tests.

### 1.2 One command path

Everything that changes the World is a Command (a fixed-size record: slot, tick, kind, up to four signed integer parameters).

    Step (World, Commands_For_This_Tick) -> World', Events

- Human input, AI output, network messages and save-game replay all produce Commands. There is no second way to change a World. The debug CLI, the browser and the tests use the same entry point.
- Order is defined: commands of a tick are applied in ascending slot order, then the physics step runs once.
- Command kinds (first set): Set_Translation (three axes in permille of the demand), Set_Rotation (three axes), Set_Throttle, Select_Mode, Set_Warp (radius, wall, dimension throttle), Engage_Warp, Disengage_Warp, Hold_Station, Set_Hardening, Set_Slot_Controller (switch Human or AI at any moment), Pause_Marker.
- Interlocks refuse a command that is not allowed (for example warp throttle too high for the air density). A refusal leaves the state unchanged except one Refused event with a reason code. Nothing is silently reduced to fit ("no clamps").

### 1.3 Serialisation, versions, saves, hashes

- Encode (World) gives a byte string: magic, format version (one integer), then every field in a fixed order, little-endian, no padding, no Float. Decode checks magic, version and every range and refuses with a precise error (field name) otherwise.
- Hash (World) is a 64-bit FNV-style fold over the encoded bytes (own implementation). It is exported as two 32-bit halves.
- A save is: encoded World plus (optional) the command log since the last snapshot. Load = Decode then continue; replay = Decode the snapshot and re-apply the log; both must end on the same hash. Until a release is planned, no backwards compatibility is promised (Robert, 2026-12-06), but the version number is checked from day one.
- Online saves later only need to store these byte strings; the design adds no server now (S-023: nothing for caches, replicas, sharding).

### 1.4 Slots, AI and network play

- 1 to 6 slots, at least one not Empty. A slot can change between Human and AI by command at any time; the Craft is untouched by the switch (contract).
- AI is a pure function Decide (World, slot) -> Commands, deterministic, no hidden state outside World (AI memory, if any, is part of the Slot record and therefore saved). First AI profiles: Idle hover, Patrol over the sea at low altitude, Follow (hold a relative offset to another slot).
- Network play (later milestone, designed now): lockstep. Each peer sends only its human slots' commands for tick t; a tick is executed when all slots' commands are known; peers compare the hash every 64 ticks. A desync is reported with tick and hash, never repaired silently. Transport is outside kern (WebRTC or WebSocket host); the first milestone uses a loopback transport in tests.
- Multi-craft interaction rules (proximity, collision, shared sky) start minimal: no collision between craft in v1; a proximity event is produced for the range and closure instrument.

### 1.5 host and web (rendering and input)

- host/ exports a small integer ABI: init (seed, slots), push_command (...), tick (n), state getters by index, hash halves, encode/decode buffer access, draw-list builder (see 5), music note for beat n.
- Ada builds draw lists for the instruments (rectangles, lines, arcs, text ids with integer coordinates) so the layout logic, units and warnings are Ada and testable; JS only draws them. The 3D scene (sea, sky, clouds, stars) is drawn by JS with WebGL2 from the craft's position, attitude and a few world parameters.
- If WebGL2 is missing the page shows one clear error message (no fallback renderer, no silent degradation).
- web/ never decides game outcomes. It maps devices to commands, draws, plays sound, shows the stamp, switches language, offers F9 and the Debug button.

## 2. Physics model (own formulation)

### 2.1 Translation without aerodynamics
- The craft has a velocity V (relative to the ground frame) and a demanded velocity Vd computed from the translation command and the throttle (surge, sway, heave in the craft frame, rotated into the ground frame by the attitude).
- Each tick, V moves toward Vd with a bounded acceleration and a smooth start and stop (an easing rule in integers, no overshoot). The occupants feel no load (in-fiction inertia damping), so the limit is about smoothness, not about g.
- The wind is a property of the air (a vector, default scenario about 120 kt on the nose). It enters only the gauges: apparent airspeed = |V - wind|, shown beside ground speed. Contract INV: No_Aero_Force: the next V does not depend on the wind or on air density.
- Hold_Station means Vd = 0 in the ground frame: the craft stays put against the full wind.

### 2.2 Rotation independent of travel
- Attitude is a unit quaternion (Q30) integrated from three body rates. Rate commands are independent per axis and include a continuous axial spin.
- Contract INV: Rotation_Leaves_Trajectory: for any rotation command, position and V after the tick are equal to those of the same tick with no rotation command. Banking is never added.
- When the nose turns, the world turns in the window; the flight-path marker stays on the velocity direction and shows the separation between "where the nose points" and "where the craft goes".
- Numerical drift of the quaternion is corrected by a deterministic integer re-normalisation each tick; a test bounds the drift after one million ticks.

### 2.3 Craft shape, sea, sky, low flight
- The craft is a sphere first (Robert, 2026-12-17): one radius, stored in the Craft record in micrometres. Surface contact, craft-to-craft proximity and the hull model all use this sphere. The rendered hull and the cockpit window ring are drawn from the same radius.
- Interior: a flat deck 1.0 m below the centre of the 4 m sphere. Reason: then every point of the deck (diameter about 7.75 m) has at least 2.0 m headroom, enough for a 1.87 m person standing upright plus 0.13 m margin, and about 3 m below the deck remain for machinery. The cockpit view is taken at eye height 1.75 m above the deck.
- Platonic solids (tetrahedron, cube, octahedron, dodecahedron, icosahedron) are an optional later step; the sphere stays the M2 shape. They change only the rendered hull and, if wanted, the split of the hull into damage zones (one zone per face). Collision stays on the enclosing sphere unless Robert decides otherwise.
- Sea surface height is a pure function of (seed, x, y, tick) from layered integer sine terms. Clouds are a deck between two altitudes with a density function; above the deck the sky is clear.
- Surface contact is a defined game rule, not a clamp: contact produces a Surface_Contact event, hull damage from the normal speed component, a reflected normal velocity with a fixed restitution, and a splash flag for the renderer. Hull reaching 0 is the Destroyed state (defined, serialisable); nothing keeps the hull at 1.
- Low-altitude dash mode adds a radar-altitude readout and a proximity warning level.

### 2.4 Metric, warp bubble, extra-dimension throttle (simplified game model)
One scalar describes how strongly the local vacuum is reshaped: the field stiffness K (ppm, 1 000 000 = unreshaped). Derived quantities, all integers:
- g00 (time-time factor) and g11 (space-space factor): in this simple isotropic model they are reciprocal (g00 = 1/K, g11 = K); a contract checks the product within one ppm.
- Clock ratio of the ship clock against the outside clock = sqrt(g00); the instrument shows the ratio and the accumulated difference between ship time and world time.
- Effective inertial mass = rest mass times g00 (our own simplification: the stronger the field, the easier the craft changes its motion relative to its surroundings).
- Vacuum refractive index n = K: drives the lens distortion at the bubble wall and the dimming of the sky.
- Bubble parameters chosen by the pilot: radius R, wall thickness s, extra-dimension throttle T (permille). K grows with T; apparent speed factor W (units of c, shown on a log gauge) grows with T squared.
- Energy budget per second = base cost times W squared times (R / R0) squared, divided by a thinness factor in s: a thin wall is cheaper but lowers the stability margin. If the margin falls below its threshold the bubble collapses (defined event, hull damage, drop to Hover). Reactor energy is an integer; recharge and spend are exact (contract INV: Energy_Balance).
- Pre-flight planner: Energy_Rate is a pure function used by the instrument to list the cost of each warp factor step for the current R and s (computed, not a stored table).
- Transit modes (Select_Mode): Hover_Hold, Atmospheric_Cruise, Low_Dash, Orbital, Interstellar_Warp. Each has a maximum apparent speed per medium; Select_Mode and Set_Warp are refused with a reason code when the interlock is violated.
- Medium transit: moving a bubble wall through air or water heats the hull in proportion to density and apparent speed. Hull hardening level (0 to 3) sets the heat the hull tolerates and costs energy. Insufficient hardening gives heat damage over time (a rate, not a clamp).
- Blueshift glow: a gauge and a screen tint that grow with W (renderer only; the number comes from the state).

### 2.5 Existing code
The first version of this repo (package Ufo_System, its terminal app and tests) is treated as unverified: every formula, constant, comment and test in it is checked before it is trusted. Robert allowed rewriting or replacing any of it whenever that is cleaner (still test first: a red commit before each fix). Known defects found in the audit, each gets a red test first in M1: the postcondition of Compensate_Wind can fail in vacuum (the body sets wind to 0 there; GNATprove reports it); Regulate_Temperature snaps the temperature to a limit (a clamp); one GNAT 12 warning for a vacuous precondition (Relative_Distance >= 0 on an unsigned range); the test runner exits with status 0 even when tests fail; the README test count is stale (12 vs 28 tests). Defects only noted for later milestones are listed in docs/AUDIT-legacy.md.

## 3. kern contracts (SPARK-ready) and INV comments

- kern/*.ads carry SPARK_Mode, Pre, Post, Depends, Global and type invariants as aspects. Proof is not run during feature work (D-008: SPARK after the feature freeze); contracts are checked at run time by the native -gnata runs. No Annotate or Assume (D-011).
- Every named invariant is introduced in the spec by a comment line of the exact form: -- INV: Name
- docs/kern-vertraege.md (file name as requested; text in English) lists each INV: name, package, plain-words meaning, the test that exercises it.
- tools/inv_check.adb (plain Ada) checks both directions: every "-- INV: Name" in kern/*.ads has a row in the document and a test named Test_Inv_<Name>; every such row and test refers to an existing INV comment. It runs inside run-tests.sh and fails on any mismatch.
- First INV set: Tick_Is_Exact, No_Aero_Force, Rotation_Leaves_Trajectory, Velocity_Continuity, Attitude_Unit_Length, Command_Order, Roundtrip_Identity, Format_Version_Checked, Slot_Switch_Keeps_Craft, Interlock_Refuses_Cleanly, Metric_Reciprocal, Clock_Ratio_Range, Energy_Balance, Hull_Range_And_Destroyed.

## 4. Instruments and cues (all drawn from scratch)

Primary flight: attitude horizon with pitch ladder; heading tape; flight-path marker versus nose cross; three-axis rotation (gimbal-style) angle display; ground speed, apparent airspeed and a wind arrow in knots; Mach number from an own simple sound-speed-versus-altitude rule; radar and barometric altitude with vertical speed; range and closure to the selected target or slot.
Propulsion and warp panel: mode selector; reactor energy bar with time-to-empty; bubble radius, wall thickness, dimension throttle; warp factor W on a logarithmic apparent-speed gauge; g00, g11, clock ratio and ship-versus-world time difference; effective mass; vacuum refractive index; bubble stability margin; hull hardening level; blueshift glow indicator.
Craft health: hull integrity, core temperature, heat load, event line (own text in four languages).
Sensor cues (optional, toggled): thermal polarity toggle (bright-hot or dark-hot rendering of the sensor view); scan reticle versus auto-track lock box; closure readout.
Multiplayer: slot list with controller kind (Human or AI) and status.
Accessibility: reduced motion lowers the glow, lens and shake effects; a larger-text option for phones.

## 5. Renderer, input, audio host

- Scene: sky gradient with sun disc, ocean shader (procedural waves, foam, horizon haze), cloud deck (layered procedural noise), stars and streaks in warp. Cockpit frame, canopy edges, instrument panel and HUD on a 2D canvas on top. No textures from files: everything is shader code or drawn shapes.
- Desktop controls: W A S D surge and sway; R F heave; mouse (pointer lock) or arrow keys for yaw and pitch; Q E roll; X toggles continuous spin; mouse wheel or Z C for throttle; Space hold station; G arm and engage warp; V cycle mode; T thermal polarity; Tab reticle or lock box; M mute; P pause; F9 report; gamepad as a later addition.
- Mobile controls: left thumb pad for surge and sway; right thumb pad for yaw and pitch; vertical slider for heave; throttle slider; buttons for hold, spin, warp, mode; optional tilt steering after an explicit permission tap. Layout for portrait and landscape; touch targets sized for thumbs; no hover-only function.
- Input values are scaled by construction into the integer command ranges (a normalised stick vector cannot exceed the range); the kernel refuses out-of-range values with an error instead of trimming them.
- Audio: all generated with WebAudio at run time. Music: a single dry sine or triangle blip per beat, 50 to 100 ms decay, no sustain, no reverb, mono, steady 120 BPM (one beat every 500 ms); the note for beat n is an Ada function of (seed, n) with the pitches from an own scale, so the sequence is testable and identical on every device. A mute toggle for music and a separate Sound off toggle for effects (D-025). Audio starts after the first user gesture (browser rule). Effects: soft synthesised hum that follows apparent speed and field stiffness, contact splash, warning beeps.
- Page defaults (D-025): English, German, Spanish and French strings in one own text table; reduced motion; visible stamp plus sibling version.txt; F9 report and a Debug button (schema per D-007 with the action log, state hash, seeds, events).

## 6. Toolchain and build

- Compilers on the box: GNAT 12.3 at /workspace/gnat123/bin/gnatmake (its shared runtime is missing, so every native build links the runtime statically: -bargs -static -largs -static) and GNAT 14.2 (gnatmake-14 from /workspace/gnat14root, needs LD_LIBRARY_PATH set to its lib directories; the static link removes that need for the test binaries). Flags: -gnat2022 -gnata -gnatwa -gnatwe.
- Under -gnat2022 use [...] aggregates for arrays (GNAT 12 warns on (...)).
- WASM: shared AdaWebPack at ~/toolchains/adawebpack-24 (llvm-gcc --target=wasm32 with its rts-native), wasm-ld 19 at /workspace/bin/wasm-ld, flags as in brain D-006: --no-entry --allow-undefined --strip-all, explicit --export= list generated from the External_Name attributes in host/, -z stack-size=1048576 --initial-memory=16777216, memcpy family taken from libgnat.a objects. wasm units compile with -gnatp (D-027). A tiny test unit was compiled to wasm32 with this toolchain on this box during the audit. No toolchain downloads.
- Native-versus-WASM proof: a headless runner executes fixed scenarios (seeded flights, a save and load, a replay, the music sequence) and prints state hashes; node runs the same scenarios against the wasm and the two outputs must be byte-identical (pattern of the sibling strategy game's wasm check script).
- tools/gates.sh is the brain's generic resumable gate runner copied as is; tools/gates.list names the gates: gnat12, gnat14, run-tests, inv, wasm, docs, copyright, browser (headless Chromium, Firefox, WebKit smoke), links.
- ./run-tests.sh is the entry point for Robert: one summary line per suite, "smoke ok" last, exit code is the verdict; it works from a fresh clone and the README commands match it.
- Delivery: build.sh writes a single-file HTML (base64 wasm plus the JS host) with the stamp vMAJOR.MINOR bYYYYMMDD-HHMM sha, plus version.txt. After Robert's Go for a push: commit-pinned https://rawcdn.githack.com/RobertBoettcherSF/ufo-system-ada-spark/<commit>/<path>, checked with curl before it is announced.

## 7. Licence and copyright

- Licence: replace the Apache 2.0 LICENSE text by the MIT text (copyright line in the style of the studio's other repos). The README already says MIT. The tree holds only original work; no third-party code or fonts are in it, so no NOTICE is needed until one is added.
- Public wording: the public tree names no external video, programme or aircraft. The two reference papers may be cited as references (docs/REFERENCES.md: title, number, author line, public release page; no text, figures or tables, and the PDFs are not bundled). Inspiration notes live in a private folder outside the repo. The README, code comments and docs say "publicly described flight observations of unidentified aerial phenomena" at most, and the existing comments that name an aircraft type and a video are rewritten in M1.
- Only facts and ideas are used (a vacuum can be modelled by two metric factors; a bubble has a radius and a wall). No figure, table, equation layout, wording or number series is reproduced; every constant in data/ is our own tuned value with a one-line reason in docs/BALANCE.md.
- Fonts: only OFL fonts from the studio set, or none (instruments can use a drawn stroke font written for this project). No image files; no audio files.
- Triple check before any release: the copyright gate script (searches the tree for a deny-list of external names and for binary assets), a manual review by me, then Steve, then Robert; nothing is promoted before all three agree (studio pipeline).

## 8. Milestones (numbered plan; each item needs Robert's Go; red test committed first for every fix)

- M1 Hygiene and gates (no new gameplay)
  1. Red: run-tests.sh with -gnatwe fails on GNAT 12 (vacuous Pre in Adjust_To_Environment). Fix it.
  2. Red tests for the three known defects (Compensate_Wind postcondition in vacuum, Regulate_Temperature snapping, stale README count); fix each with a green test.
  3. LICENSE to MIT; README rewritten to match run-tests.sh; neutral wording; CONTRIBUTING.md (no #L line links); docs/GLOSSARY.md; tools/gates.sh and gates.list; GNAT 12 and 14 green with 0 warnings.
- M2 Deterministic kernel
  base/ (integer math, own sine by integer iteration, PRNG, hash, codec), kern/ World, Slots, Command, Step, Encode and Decode, versioned, golden fixtures; headless CLI client; inv_check and docs/kern-vertraege.md.
- M3 Flight model v1
  Translation law, wind without force, independent rotation, sea and sky functions, surface contact, Hold_Station; tests for each INV; Idle and Patrol AI.
- M4 WASM and host ABI
  wasm build, export list, native-versus-WASM hash gate, minimal page with stamp, version.txt, four languages, F9, Debug; first pinned link (one thing for Robert to test: the page loads and shows matching hashes).
- M5 Desktop cockpit
  WebGL2 sea and sky and clouds, cockpit frame, primary instruments, desktop controls, music blip. Pinned link 2.
- M6 Metric and warp subsystem
  K, g00, g11, clock ratio, effective mass, refractive index, bubble R, s, T, energy budget, interlocks, transit modes, hardening, blueshift glow, lens effect.
- M7 Sensor cues
  Thermal polarity toggle, scan reticle versus lock box, range and closure, extra HUD polish.
- M8 Slots, saves and replays in the UI
  2 to 6 slots with AI, Human/AI switch, save and load to file and to browser storage, replay, loopback lockstep harness (network transport itself stays a later step).
- M9 Mobile
  Touch controls, layouts, audio unlock, performance budget, optional tilt; tested on a phone-sized viewport and on Robert's device.
- M10 Release candidate
  Triple copyright check (Robert, Steve, me), SPARK freeze and gnatprove run on kern (D-008, level names per D-022), release folder per D-036. Store release only on Robert's Go.

Order is fixed: desktop first (M5 and its tests), then mobile (M9), then the triple check (M10).

## 9. Risks and open points
- WASM without checks: every arithmetic step needs a precondition that rules out overflow; the native smoke must exercise them.
- Integer math for rotation and trigonometry is the most error-prone part; M2 spends its time there.
- The scene shader and the Ada sea height function agree only approximately; contact uses the Ada function only.
- Phone GPU budget: the sea and cloud shaders have a quality knob chosen by the player (not by hidden detection).
- Both reference papers are cited in docs/REFERENCES.md (title, number, public release page). Their text is not in the repo; the model is written in our own words.

## 10. M2 in detail: deterministic kernel (plan for Robert's Go)

Goal: a kernel that holds the whole game state in integers, advances it in fixed ticks through one command path, saves and loads it bit-exactly, and proves its named contracts with tests. No rendering, no browser, no warp yet.

### 10.1 Decisions taken for M2
- Units inside the kernel: position in micrometres; velocity in micrometres per tick and acceleration in micrometres per tick squared (a tick is 1/64 s). With per-tick units the position update is an exact integer addition; m/s, knots and km/h exist only at the display boundary. Example: 120 knots is 61.733 m/s, about 964 583 um per tick.
- Attitude: unit quaternion with Q30 components; body rates in Q30 radians per tick. Integration uses the quaternion product only (no sine or cosine in M2), followed by a deterministic integer re-normalisation. Trigonometry for the instruments comes with M5.
- Value bounds that rule out overflow (needed because wasm runs with -gnatp): |position| <= 2**52 um, |velocity| <= 2**36 um per tick, quaternion components within +-2**30. Every arithmetic subprogram has a precondition with these bounds; the native -gnata runs check them.
- No exceptions in kernel interfaces: Decode and command validation return a status value (wasm cannot propagate exceptions).
- AI slots: the kernel calls the AI inside Step for every AI slot, from the World alone. Only human commands are logged, sent over the network or stored with a save; a replay re-runs the AI and reaches the same hash. M2 ships one AI profile (Idle: hold station); Patrol and Follow come with M3.
- Legacy code: kern/ is written fresh. The old package Ufo_System, the old terminal app and the old tests are removed in one commit at the end of M2, after the new headless tool covers the smoke run. Nothing of their rules is carried over (see docs/AUDIT-legacy.md).
- Craft shape: sphere of 4 m radius (2.3), deck 1.0 m below the centre.
- Translation commands give a velocity in the craft frame; it is turned into the ground frame when the command is applied, so a later rotation cannot change the path. In M2 the velocity follows the demand at once; the smooth velocity law comes in M3.
- The local sector wraps around on all three axes in M2 (a torus of +-2**52 um); M3 replaces the vertical wrap by the sea surface and a ceiling rule.

### 10.2 Packages and files
- base/ufo_base.ads (root), base/ufo_base-ints.ads/.adb: Floor_Div, Isqrt, Mul_Div with overflow preconditions.
- base/ufo_base-hash.ads/.adb: 64-bit FNV-1a over bytes (modular arithmetic, own implementation).
- base/ufo_base-rng.ads/.adb: own 64-bit pseudo-random generator; its state is part of the World.
- base/ufo_base-codec.ads/.adb: little-endian byte writer and reader over a fixed buffer, with a status result.
- kern/ufo_kern.ads: root with format version, tick length, bounds.
- kern/ufo_kern-units.ads: integer unit types and display conversions.
- kern/ufo_kern-vectors.ads/.adb: 3-vectors with bounded add, subtract, scale.
- kern/ufo_kern-attitude.ads/.adb: quaternion product, rotate a vector, integrate rates, re-normalise.
- kern/ufo_kern-craft.ads: Craft record (sphere radius, position, velocity, demanded velocity, attitude, body rates, hull).
- kern/ufo_kern-world.ads/.adb: World (version, tick, seed, rng state, wind vector, 6 slots), Slot (controller kind Empty, Human or AI; AI profile; Craft), New_World.
- kern/ufo_kern-commands.ads/.adb: Command record and Validate (M2 kinds: Set_Translation, Set_Rotation, Hold_Station, Set_Slot_Controller, Set_Destination, Toggle_Auto, Toggle_Flight_Test, Noop).
- kern/ufo_kern-events.ads: bounded event list per step with a dropped counter (Refused with reason, Slot_Changed).
- kern/ufo_kern-ai.ads/.adb: Decide (World, Slot) for the Idle profile.
- kern/ufo_kern-step.ads/.adb: Step (World, Commands) -> World, Events.
- kern/ufo_kern-save.ads/.adb: Encode, Decode, Hash.
- app/ufo_cli.adb: headless tool. Reads a command script (seed, slots, tick-stamped commands), runs it, prints one line with tick and hash per checkpoint; can save and load.
- tools/inv_check.adb: the bidirectional contract check.
- tests/kern_tests.adb (+ small own framework with exit status), tests/fixtures/*.script and *.expect, tests/fixtures/inv/ (good and broken examples for inv_check).
- docs/kern-vertraege.md: one row per INV: name, package, meaning, test.

### 10.3 Contracts introduced in M2 (each as -- INV: Name in a kern spec, a row in docs/kern-vertraege.md and a test Test_Inv_<Name>)
Tick_Is_Exact, Command_Order, Roundtrip_Identity, Format_Version_Checked, Slot_Switch_Keeps_Craft, Interlock_Refuses_Cleanly, Attitude_Unit_Length, Rotation_Leaves_Trajectory, Replay_Same_Hash, Bounds_Hold, Seed_Reproduces_Run, Mode_Toggle_Returns_Manual. (No_Aero_Force, Velocity_Continuity and surface contact come with the flight model in M3; metric and energy contracts in M6.)

### 10.4 Order of work (each step: failing test committed first, then the code that makes it pass)
1. inv_check with fixtures: a broken fixture must fail, a good one must pass. Wire it into run-tests.sh.
2. base: integer helpers, hash, rng, codec (test vectors computed by hand in the test comments).
3. World, Craft and Slots with New_World; Encode, Decode and Hash; version and range refusal (Roundtrip_Identity, Format_Version_Checked, Bounds_Hold).
4. Commands, Validate, Events and Step with position integration and Idle AI (Tick_Is_Exact, Command_Order, Interlock_Refuses_Cleanly, Slot_Switch_Keeps_Craft).
5. Attitude: quaternion integration and re-normalisation, drift bound over 1 000 000 ticks (Attitude_Unit_Length, Rotation_Leaves_Trajectory).
6. ufo_cli and golden fixtures: the same script gives the same hash lines on GNAT 12.3 and GNAT 14; save in the middle, load, continue: same final hash (Replay_Same_Hash).
7. Remove the legacy package, terminal app and tests; README, GLOSSARY and kern-vertraege.md updated; run-tests.sh and all gates green on both compilers with 0 warnings.

Gates after M2: gnat12, gnat14, docs, inv. The wasm gate starts in M4.

### 10.5 As built (end of M2)

Differences from 10.2 and notes for M3:

- Package names: Ufo_Kern (units, bounds and vector types in one root package), Ufo_Kern.Crafts, Ufo_Kern.Worlds, Ufo_Kern.Attitude, Ufo_Kern.Commands, Ufo_Kern.Pilots (computer pilots), Ufo_Kern.Sim (Step and events), Ufo_Kern.Save (format and World_Hash). Plural names avoid a clash between a package and its main type.
- Hold_Station stops both moving and turning. Leaving Auto or a flight test also holds station.
- A command gives exactly one event (accepted, or refused with its reason). With at most 64 commands and 6 computer pilots per tick, the event list cannot overflow.
- Decode also refuses an attitude that is not of unit length, because Step and Set_Translation need a unit quaternion.
- Step needs Can_Step (W): false only after 2**40 ticks (about 545 years).
- Auto and Flight_Test hold station in M2. The phases Cruise, Approach, Landing and Landed exist in the state and the save; the guidance that moves through them comes in M3.
- The save body is outside SPARK for now (nested procedures with side effects). Its contracts are checked at run time.

## 11. Gauge designs from the studio mockups (port in M5)

Source: the studio's ui-mockups repository (MIT, Robert's own, made before the current rules, plain HTML and JS). Only the designs are used as a reference. The gauges are rebuilt from scratch as Ada draw lists under the current rules; no HTML, CSS, JS, images or preview files are copied, and no third-party code from its vendor folder is used.

| Mockup screen | Design reference | Our instrument |
| --- | --- | --- |
| cockpit-flight-display | airspeed arc | ground speed and apparent airspeed arc |
| cockpit-flight-display | altitude bar | radar and barometric altitude tape |
| cockpit-flight-display | thrust bar | throttle and dimension-throttle bars |
| cockpit-flight-display | four attitude dials | pitch, roll, yaw and spin angle dials |
| cockpit-flight-display | 14-channel bar graph | warp panel bars (K, g00, g11, clock ratio, n, energy rate, stability) |
| cockpit-flight-display | trajectory curve | flight-path and closure plot |
| bridge-reactors | core ring gauge | reactor energy ring with time-to-empty |
| bridge-reactors | temperature, coolant and load readouts | core temperature, heat load, hardening readouts |
| bridge-reactors | multi-arc load gauges | bubble stability margin and hull load arcs |
| bridge-reactors | alert column | event and warning column |
| craft-schematic-display | wireframe, power bus, energy bars | sphere craft schematic with hull state and energy budget |
| probe-grapple | reticle and alignment rings | scan reticle and auto-track lock box |
| drone-console | heading, altitude, speed, attitude, battery readouts | numeric readout strip (its map view and online map tiles are third party and are not used) |

Notes:
- Fonts: the mockups name commercial and system font families in their CSS (for example a named commercial display face). We depend on no named font: instrument text uses an own stroke glyph set drawn by the Ada draw lists, and page text uses the generic sans-serif family.
- The Ada core of the mockups (package UIM.Ship) produces scripted demo values from a tick counter; it has no state, commands or saves. It is a reference for the "integers in small units, JS only draws" pattern only; nothing of it is reused in kern.

## 12. Computer flight modes: Auto, Landing, Flight test (Robert, 2026-12-17)

Every mode is part of the World and is switched only by commands, so it is deterministic, saved and replayed like everything else. While a computer mode flies the craft, manual translation and rotation commands are refused with the reason Computer_Has_Control (no silent mixing).

- Auto: the player sets a destination (Set_Destination: position and whether it is in the air or on the surface), then Toggle_Auto. Toggle_Auto again returns to manual control at once. Without a destination Toggle_Auto is refused (No_Destination). First version: open ocean only. Flights over land need public map data later; its licence must be checked and recorded before any data is used.
- Landing: a destination on the surface makes Auto end with an approach and landing phase (Auto_Phase: Cruise, Approach, Landing, Landed). Reason: such a craft is close to unflyable by hand near the ground.
- Flight test ("Auto 2"): Toggle_Flight_Test starts an automatic test programme; the craft records telemetry at a fixed sample rate. Toggle_Flight_Test again stops and marks the record ready for export. Afterwards the telemetry is compared with what is physically possible and with what the crew would feel (acceleration felt inside versus outside, clock ratio and so on).
- Seed: the World has an explicit seed (set when a game starts, saved, part of the hash). Auto guidance, the AI and the flight-test programme draw only from the World's generator, and the flight test stores its own test seed when it starts. Same seed and same human commands give the same hash (contract Seed_Reproduces_Run). The export header carries the seed.

Milestones:
- M2: modes, destination, Auto phase, flight-test state, seed and test seed in the World; commands, refusals and toggles on the command path; saved and hashed. While Auto is on, M2 holds the craft still (guidance is not built yet); the flight test counts samples but stores no data yet.
- M3: Auto guidance over open ocean (cruise and approach) and the landing phase down to Landed on the surface; flight-test manoeuvre programme driven by the test seed; telemetry samples stored in the World (bounded buffer).
- M5: cockpit buttons Auto, Flight test, destination entry on the map view.
- M7: export of the flight-test record as a file (see 12.1), crew-load analysis display.
- Later (after a licence check): public map data for flights over land.

### 12.1 Export format for flight-test records

The studio's neuralese toolkit (repository neuralese-ada, docs/FORMAT.md) defines the NLSE message format, version 1: header (magic NLSE, version, flags 0, 16-byte tag, layer, dim, steps), then per step one exponent (i16) and dim mantissas (i32, value = mantissa x 2^(E - 16)), then a CRC-32. It is made for latent vectors, not for telemetry, and has no seed field.

Proposed mapping (needs Robert's decision): one NLSE step per telemetry sample; dim = number of telemetry channels (position, velocity, acceleration felt inside and outside, clock ratio, field stiffness, energy, heat, hull, and so on); tag = "ufo-flighttest" ; layer = channel-layout version; step 1 is a header step that carries the seed (split into four 16-bit parts), sample rate and channel count, so the format itself stays unchanged and the neuralese tools can read the file. Alternative: a new sibling format in the neuralese toolkit for telemetry with explicit seed and channel names. The writer is built in M7 after the decision.
