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
- Superseded on 2026-12-17 (Robert, decision in 13.2): the default hull is now a 2.5 m cube inside a clear sphere of radius 2.165 m (Ufo_Kern.Shapes). The two points below describe the M2 sphere, which stays available as the shape Sphere.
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

Primary flight: attitude horizon with pitch ladder; heading tape; flight-path marker versus nose cross; three-axis rotation angle display; ground speed, apparent airspeed and a wind arrow in knots; Mach number from an own simple sound-speed-versus-altitude rule; radar and barometric altitude with vertical speed; range and closure to the selected target or slot.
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
  Translation law, wind without force, independent rotation, sea and sky functions, surface contact, Hold_Station; tests for each INV; Idle and Patrol AI. Details, testimony-based manoeuvres, Auto with landing, flight-test telemetry, crew load and the flight-record format: section 13.
- M4 WASM and host ABI
  wasm build, export list, native-versus-WASM hash gate, minimal page with stamp, version.txt, four languages, F9, Debug; first pinned link (one thing for Robert to test: the page loads and shows matching hashes).
- M5 Desktop cockpit
  WebGL2 sea and sky and clouds, cockpit frame, primary instruments, desktop controls, music blip. Pinned link 2.
- M6 Metric and warp subsystem
  K, g00, g11, clock ratio, effective mass, refractive index, bubble R, s, T, energy budget, interlocks, transit modes, hardening, blueshift glow, lens effect.
  Optional witness-extreme vehicle profile (about 25 to 50 g, never the default) with crew load through the effective-mass model: open design item in section 14.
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
- M3: Auto guidance over open ocean (cruise and approach) and the landing phase down to Landed on the surface; flight-test manoeuvre programme driven by the test seed; telemetry samples stored in a separate recorder, not in the World (see 13.6).
- M5: cockpit buttons Auto, Flight test, destination entry on the map view.
- M7: export button and crew-load analysis display (the kernel writes the record bytes already in M3, see 13.9).
- Later (after a licence check): public map data for flights over land.

### 12.1 Export format for flight-test records

The studio's neuralese toolkit (repository neuralese-ada, docs/FORMAT.md) defines the NLSE message format, version 1: header (magic NLSE, version, flags 0, 16-byte tag, layer, dim, steps), then per step one exponent (i16) and dim mantissas (i32, value = mantissa x 2^(E - 16)), then a CRC-32. It is made for latent vectors, not for telemetry, and has no seed field.

Superseded by 13.9 (Robert left the format to us; the sister format is proposed). The earlier idea, kept for comparison:  one NLSE step per telemetry sample; dim = number of telemetry channels (position, velocity, acceleration felt inside and outside, clock ratio, field stiffness, energy, heat, hull, and so on); tag = "ufo-flighttest" ; layer = channel-layout version; step 1 is a header step that carries the seed (split into four 16-bit parts), sample rate and channel count, so the format itself stays unchanged and the neuralese tools can read the file. Alternative: a new sibling format in the neuralese toolkit for telemetry with explicit seed and channel names. The writer is built in M7 after the decision.

## 13. M3 in detail: flight model v1 with testimony-based manoeuvres (draft for Robert's Go)

Status: draft, not implemented. Nothing below is built yet. M3 follows the M2 rules: fixed-point integers only, no Float, no clamps (a value that is out of range is refused with a reason, never repaired), deterministic, one command path, a red test committed before each green step.

### 13.1 What the testimony is used for, and how it is kept apart from physics

A public hearing of a US House subcommittee on unidentified anomalous phenomena (cited in docs/REFERENCES.md, section 3) gave witness statements about how such objects look and move. Robert asked to fold them in. Three rules keep them honest:

- Every number from the testimony is a witness estimate: unmeasured, unverified and paraphrased. Two sources were used: the official transcript (its first 100 000 characters, read with a fetch tool) and a timestamped analysis of the official full video of the hearing that another assistant made for Robert (secondhand and paraphrased). A claim is marked confirmed when one of these sources reports a witness saying it at the hearing. That confirms the statement, not the event. Before a number appears in any text inside the game, it is checked once more against the official transcript.
- Verified physics (standard gravity, centripetal acceleration, wind categories, speed of sound) is listed separately and is the only thing the kernel computes with as a law. A witness estimate may become a test scenario or a performance setting; it never becomes a physical constant.
- Our own numbers (game parameters) are labelled as such. Nothing is copied from the hearing: the wording, the structure and every number below are ours or arithmetic on witness estimates.

| # | Claim (own words) | Witness estimate | Status | What the plan does with it |
| --- | --- | --- | --- | --- |
| a | Capsule-shaped object, smooth and white, no wings, seams, windows, rotors or rotor wash; it moved abruptly over the water, then turned its long axis toward the observing jet and climbed | about 12 m (40 ft) long; the observing jet came within about 0.8 km (half a mile), with the object at about 3 660 m (12 000 ft) and the jet at about 4 570 m (15 000 ft) | confirmed | hull shape Capsule (data in M3, picture in M5); manoeuvre Point_And_Climb |
| b | Dark grey or black cube inside a clear sphere, the cube's corners touching the sphere; it stayed fixed over the ground in hurricane-strength wind, then moved erratically from rest; in one case two jets passed close to a stationary object; no wings, no visible propulsion, no infrared signature | sphere 1.5 to 4.5 m (5 to 15 ft) across; wind of a category 4 hurricane; from rest to Mach 1.1 to 1.2; sphere-shaped objects up to Mach 2; jets within about 15 m (50 ft) | confirmed | hull shape Cube_In_Sphere; Hold_Station (M2) for the fixed hover; Hover_Dart |
| w | Whitewater patch on a calm sea without whitecaps; nothing visible underneath; the patch vanished afterwards; the witness says the object itself did not cause it | none | confirmed | surface disturbance data (13.5) and the open idea of a submerged companion (13.14) |
| c | Very wide flat square object hovering low over a launch facility, then darting away | about 90 m (100 yd) across; hover of about 45 s | confirmed | hull shape Flat_Square; Hover_Dart |
| d | Four craft in a diamond formation at equal distances, plus a large floating orb; the approaching pilot's radar went down and the infrared camera failed | no spacing given; orb size only "large" | confirmed | Formation_Diamond option (13.4); low-observability data (13.8a); the orb is a large sphere |
| e | Hovering fixed over the ground in extreme wind; a descent tracked from very high altitude, described as rapid; sharp turns, J-hooks, retrograde orbits; one object in infrared footage turned and showed slight rocking or instability (direction of travel not stated) | descent from above 24 400 m (80 000 ft) to about 6 100 m (20 000 ft) "in seconds", no measured rate; turns and orbits at about 12 km (40 000 ft) | confirmed; "zero airspeed" was said about objects fixed over the ground in very strong wind | Hold_Station (M2); Drop_And_Climb inside the 150 km sector top; Sharp_Turn, J_Hook, Retrograde_Orbit, Rocking |
| f | No visible propulsion; no plume in the electro-optical and infrared views | none | confirmed | rule for M5 and M7: no exhaust is ever drawn; the thermal view shows only hull heat (M6) |
| g | The first jet's fire-control radar never detected the object; a later crew had active radar jamming (range, velocity and aspect) and a broken lock and switched to the passive sensor pod | none | confirmed | low-observability and sensor-interference data (13.8a); behaviour in M7 |
| h | From near standstill to about 60 miles away in under a minute; speed matched almost at once | about 97 km in under 60 s | confirmed (the object was found about 60 miles away within a minute) | the Sprint and Speed_Match manoeuvres, the Test performance profile (13.3) |
| i | Accelerations beyond what a human could survive; no sound or boom data (the cockpit was too loud) | no number given | confirmed | crew load output compared with display thresholds (13.7); the sound design stays our own choice |

Derivation for claim h (arithmetic on a witness estimate, not a measurement):

- Average speed: d / t = 97 000 m / 60 s = about 1 617 m/s, so at least about 1.6 km/s (about Mach 4.7 at sea level).
- Smallest constant acceleration for a start from rest and a stop at the end: accelerate for t/2, then brake for t/2. Each half covers (1/2) a (t/2)^2, so d = a t^2 / 4 and a = 4 d / t^2 = 4 * 97 000 m / (60 s)^2 = about 107.8 m/s^2, about 11.0 g with g = 9.80665 m/s^2. The peak speed is a t / 2 = about 3.2 km/s.
- If the time was shorter than 60 s, the acceleration grows with 1 / t^2. The result is a lower bound on the hull's coordinate acceleration.
- Unit of the distance: the official hearing record and the witness's written statement give only "60 miles", with no unit, and "less than a minute". Rest to rest, a = 4 d / t^2 with t = 60 s gives at least 4 * 96 560.64 m / 3 600 s^2 = 107.3 m/s^2 = 10.9 g for statute miles (96.56 km) and 4 * 111 120 m / 3 600 s^2 = 123.5 m/s^2 = 12.6 g for nautical miles (111.12 km). So the witness scale is a lower bound of 10.9 to 12.6 g; the Test profile (about 12 g) stays as it is. A press quote of "at least 40 miles" (about 7 g with statute miles) conflicts with this and is not used.
- Descent (claim e): the testimony gives no rate, so nothing is derived. The tracked heights (from above 24.4 km down to about 6.1 km) lie well inside the 150 km sector top.

Verified physics used by the model: standard gravity is exactly 9.80665 m/s^2; the acceleration of a point at distance r from a rotation axis with angular speed w is w^2 * r (centripetal) and, with changing w, the extra term alpha x r; the speed of sound near sea level is about 340 m/s; a category 4 hurricane has sustained winds of roughly 113 to 136 knots, which fits the 120 knot default wind; the 100 km height is the usual convention for the edge of space. Human tolerance of sustained acceleration (a few g untrained, about 9 g for seconds for trained pilots with suits) is general aviation-medicine knowledge and is shown only as marker lines on the crew-load display, labelled as such.

### 13.2 Decisions taken for M3

- Units as in M2 (micrometres, micrometres per tick, tick 1/64 s). Acceleration is stored in 1/65536 micrometre per tick squared so that standard gravity can be written with six significant digits; a test compares the stored constant with 9.80665 m/s^2 within one part in a million.
- Hull acceleration is the exact integer difference of two velocities (velocity after minus velocity before, per tick); it needs no division.
- Gravity never moves the craft (it has no lift to lose and holds its height by its drive). Gravity enters only the crew-load calculation.
- Save and export format version 2 (new fields). Version 1 is refused (Format_Version_Checked); there is no conversion (studio rule: no backward compatibility before a release).
- Flight-test programmes draw from a per-craft generator that starts at the test seed, not from the world generator, so the order of slots cannot change a programme (Command_Order stays true).
- The telemetry recorder is not part of the World (13.6).
- Default hull, decided by Robert on 2026-12-17 (replaces the 4 m sphere of M2): as small as possible, a cube following the testimony, but big enough to stand upright and pass another crew member. A cube of 2.5 m outer edge with a 0.1 m wall (2.3 m inside; the deck is the cube floor, 1.15 m below the centre; a 1.87 m person has about 0.43 m above the head and two can pass) inside a clear sphere whose inner surface the cube corners touch. Sphere radius = half the space diagonal = 1.25 m * sqrt (3) = 2.165 063 5 m, stored as 2 165 064 um (rounded up, so the sphere encloses the corners). This is the upper end of the witness estimate of 1.5 to 4.5 m. The outer sphere radius is used for contact, the hover clearance and the sector top. Hull geometry is a data record (shape kind plus dimensions), so the capsule, the flat square, the free-radius sphere and the Platonic solids stay options (Set_Hull_Shape before the first tick).

### 13.3 Flight model in kern

Packages added: Ufo_Kern.Motion (smooth law), Ufo_Kern.Sea (surface height), Ufo_Kern.Crew (felt load), Ufo_Kern.Guidance (Auto), Ufo_Kern.Manoeuvres (programme), Ufo_Kern.Recorder, Ufo_Kern.Flight_Record (export bytes), Ufo_Kern.Shapes (hull data); base gets an own integer sine.

- Translation law (replaces "velocity equals demand" of M2): per axis, the velocity moves toward the demand with a limited acceleration, and the acceleration itself changes with a limited jerk, so starts and stops are smooth. The law ends exactly on the demand (no overshoot, no creeping approach). It reads only the craft's own state: the wind is an input to gauges, never to this law.
- Performance profile (a craft property, set by a new command Set_Performance, refused while Auto or Flight_Test flies): Standard is the default (comfortable for the pilot; the numbers are a game choice). Test is an option at witness scale, with limits large enough to reproduce claim h: hull acceleration of at least about 11 g and speeds of several km/s. The option is our proposal and waits for Robert's go (13.12). The profile holds the limits for acceleration, jerk, turn rate and turn acceleration. Decided: these limits are a documented vehicle rule, visible in the state and tested. They are not a clamp, because they never repair a bad input.
- Rotation law: the turn rates follow the commanded rates with a limited angular acceleration (in M2 they jump at once, which would give an unbounded sideways push on the crew). The attitude integration is the M2 quaternion step. Rotation never feeds into the translation law.
- Wind: a vector in the World (default 120 knots on the nose, 964 583 um per tick). Apparent airspeed = velocity minus wind, a pure function for the gauges. Hold_Station against any wind keeps the position exactly.
- Sea and sector: the sea height is a pure function of seed, x, y and tick built from a few layers of integer sine terms. The vertical wrap of M2 is replaced by the sea below and a sector top above. Both are contact rules, not clamps: reaching either produces a Surface_Contact or Top_Contact event, damage from the normal speed (the top is without damage), and a reflected normal velocity with a fixed restitution. Decided: the sector top is at 150 km, a game parameter above the usual 100 km edge of space; it covers the descent heights of claim e. The horizontal wrap stays.
- Destroyed: when the hull reaches 0 the craft enters the defined state Destroyed; every command for it is refused (Craft_Destroyed), it keeps its last position and is still saved and hashed. Nothing keeps the hull at 1.
- Two commands are added: Set_Performance (P1: 0 Standard, 1 Test) and Export_Record (host side; see 13.6). Set_Hull_Shape is a lobby command (Empty slot or a new game only).

### 13.4 Manoeuvres

A manoeuvre is a pure function from (manoeuvre kind, parameters, step counter) to a demand and turn rates for one tick. The same functions serve three users: the flight-test programme, the AI profiles and, later, pilot macros. Parameters are drawn from the test generator and scaled to the active performance profile, so the same programme runs with Standard and with Test limits.

| Manoeuvre | What it does (our definition) | Claim |
| --- | --- | --- |
| Hover_Dart | hold over a ground point in full wind for a set time, then leave in one direction at high speed | b, c, e |
| Point_And_Climb | turn the craft's long axis toward a given point (attitude only), then climb | a |
| Drop_And_Climb | climb to a start height, descend fast over a set height, turn the vertical speed around and climb back | e |
| Sharp_Turn | change the direction of travel by a set angle in the horizontal plane as fast as the profile allows | e |
| J_Hook | a straight leg, then a curved leg of a set angle ending in the opposite direction (the path draws a J) | e |
| Retrograde_Orbit | circle a centre point at a set radius; prograde is anticlockwise seen from above, retrograde is clockwise | e |
| Rocking | the attitude swings back and forth about one axis with growing amplitude while the path stays a straight line | e |
| Axial_Spin | continuous turning about the craft's own vertical axis with the path unchanged | (core idea) |
| Sprint | accelerate over a set distance, cruise if there is time, brake to the target | h |
| Speed_Match | match the velocity of a virtual reference point (not a craft, not drawn) that moves with a constant velocity from the test seed | h |

Formation (claim d): the AI profile Follow keeps a craft at a fixed offset in a leader's frame. Formation_Diamond is an option for two to five occupied slots: up to four craft sit on the corners of a diamond (front, left, right, rear) at equal distances from its centre and from their neighbours, and the leader is the centre or the front corner. It can be switched on for Auto (the followers fly to the destination in formation) and for a flight test (the followers fly the leader's programme in formation). The spacing is a game parameter, since the testimony gives none. Patrol (a loop of waypoints from the seed) is added with it. The large orb is an ordinary slot with a large sphere radius.

### 13.5 Auto guidance to a sea destination and landing

- Guide is a pure function of the craft, the destination and the tick; it returns a demand. Cruise: head for the destination at the cruise speed. Approach: the allowed speed is the largest one from which the profile's braking limit still stops in the remaining distance (an integer square root, no iteration). Landing: only for On_Surface destinations; a vertical descent whose speed shrinks toward zero at the hover clearance. Landed (decided by Robert): the craft hovers just above the water at a fixed clearance over the local sea height. It has no displacement and makes no wake, and it follows the sea height exactly. A command that leaves it upward ends Landed.
- Over open ocean only (as in section 12). Every On_Surface destination is sea in M3; land needs map data and a licence check later.
- Surface disturbance (Robert): the craft's field still stirs the water a little, which shows as a whitewater patch. The kernel models this as data only: a deterministic disturbance zone per craft (centre on the sea below the craft, radius and intensity) that is a pure function of the craft's height above the sea, the seed and the tick, and is zero above a set height. The radius, intensity and height are game parameters chosen when the code is written, not witness data. M5 draws the patch from these values.
- Wind never enters Guide as a force; Auto arrives exactly in a wind of 120 knots because the law ignores the wind.
- Toggle_Auto back to Manual still holds station at once (M2 behaviour).

### 13.6 Flight test, telemetry, recorder

- The programme: when Toggle_Flight_Test starts, the test seed fills the per-craft generator. The programme is a repeating list of manoeuvres picked and parameterised from that generator (all kinds above, none twice in a row). It runs until the pilot toggles the test off. Stopping marks Export_Ready (M2 behaviour).
- Samples: every 16 ticks (4 Hz). Each sample has the channels: tick, position (3), velocity (3), hull acceleration (3), felt load at the deck centre (3), peak felt-load magnitude since the last sample, attitude (4), turn rates (3), ground speed, apparent airspeed, altitude above the sea, mode, auto phase, manoeuvre kind and step. All are integers in kernel units; display units are conversions at the host.
- Peak channel: at 4 Hz a sample can miss a short acceleration peak, so one channel carries the largest felt-load magnitude seen on any tick since the previous sample.
- Recorder placement (decided): the recorder is a separate kern object fed by Step, not part of the World. Reason: a buffer of thousands of samples in every one of six slots would blow up every save and every network snapshot. It has its own versioned encoding and its own hash. Because the samples are derived from the seed and the human commands, a replay recreates them exactly (Recorder_Matches_Replay). A save taken during a test carries the recorder as an optional section.
- When the buffer is full the test stops itself with an event Recorder_Full and Export_Ready; samples are never overwritten and the loss is never silent.
- Export: Ufo_Kern.Flight_Record builds the bytes of the file (13.9); the host writes them. The kernel part comes with M3 so that ufo_cli can produce the file in tests; the cockpit button comes with M7.

### 13.7 Crew meaning: hull acceleration versus felt load

Two separate values are produced and never mixed:

- Hull acceleration: how fast the craft's coordinate velocity changes, in the world frame. This is what an outside observer measures.
- Felt load: what a person standing on the deck would feel. For a rigid craft it is the proper acceleration: the hull acceleration minus the gravitational acceleration, turned into the craft frame, plus the rotation terms for the person's offset r from the craft centre (centripetal w x (w x r) and alpha x r). Examples the tests pin down: hovering gives 1 g toward the deck; a descent at exactly standard gravity gives 0; a path-neutral spin gives 0 at the centre column but not at the deck edge, and a spin at the highest M2 turn rate (4 rad/s) puts about 6 g on the deck edge, 3.87 m from the axis (arithmetic w^2 * r).
- Channels per sample: felt load at the centre of the deck (the standing person's middle), felt load at the worst point of the deck edge, and the difference between feet (deck) and head (1.87 m above the deck): this head-feet gradient is what rotation about a horizontal axis adds.
- Display thresholds mark the general tolerance values from aviation medicine (13.1) and count the ticks above each. Claim i is then a test question: for a flight-test record, would a rigid crew have exceeded the markers?
- Can the warp or metric idea give an inertia-free reading? Only as a reading, not as a given. The well-known warp-bubble idea from general relativity puts the craft at rest inside a moving region, so the crew is in free fall while the bubble has a large coordinate velocity. The simplified model in 2.4 gives an effective mass of rest mass times g00. That alone does not remove the load: a lower effective mass makes the same push move the craft more. It helps only if the field acts on every piece of matter inside equally, like gravity does. Then hull and crew move together and the felt load is only the tidal difference across the body, which depends on how fast the field changes over 1.87 m (a thin bubble wall makes it larger). No numbers are invented here. M3 reserves a third channel, Felt_Field, that stays 0 until M6 decides the model; the rigid values above remain the baseline. Crew_Load_Never_Steers: the felt-load code reads the state and never writes it.

### 13.8 Hull shapes (data only in M3, pictures in M5)

Hull_Shape: Sphere (M2, radius 4 m), Capsule, Cube_In_Sphere, Flat_Square, and the five Platonic solids (tetrahedron, cube, octahedron, dodecahedron, icosahedron). The shape record holds: enclosing-sphere radius for collisions, the extents in micrometres, the number of damage zones, and the deck geometry (drop of the deck below the centre, usable deck radius). Standing room is a pure function: a spot on the deck is usable if the head room above it is at least 1.87 m plus 0.13 m margin (the same rule as the sphere in 2.3).

Witness sizes as shape suggestions, all labelled witness estimates: Capsule about 12 m long (the cross-section is not given; our own design value); Cube_In_Sphere with a sphere of 1.5 to 4.5 m, of which only the largest end leaves any standing room (with a 1 m deck drop, a 2.25 m sphere radius leaves a usable deck of about 2 m radius; smaller ones are uncrewed); Flat_Square about 90 m across (the thickness is not given; our own design value) with an enclosing radius of about 64 m (half the diagonal). The orb of claim d is only called large; it is a sphere with a radius of our choice. Collision stays on the enclosing sphere (section 2.3) until Robert decides otherwise.

### 13.8a Low observability and sensor interference (data only in M3)

Claims d and g describe radars that never saw the object, active jamming, broken locks and a failing infrared camera. M3 adds only data that later sensors read:

- Low_Observability: a per-craft flag.
- Detection_Range: a per-craft value in micrometres for future AI and multiplayer sensors (0 means not set). Values are chosen with the sensor model in M7 and M8; none is invented now.
- Sensor_Effect: None, Jam or Glitch (already listed in step 1 of 13.11).

These fields are saved, hashed and range-checked on decode. They never change motion (Sensor_Data_Never_Steers) and have no rendering in M3.

### 13.9 Neuralese export (decided)

Robert left the format to us; the small sister telemetry format is decided, the flight record (spec in docs/FORMAT-flight-record.md, written in step 8): magic "UFTR", format version, flags, world seed, test seed, world format version, sample interval in ticks, first and last tick, world hash at the stop, channel count, then a channel table (name, unit code, scale exponent), then the samples as signed 64-bit little-endian integers exactly as the kernel produced them, then a CRC-32 over everything before it. Reasons, in three sentences: the NLSE format is built for latent vectors with a 16-bit exponent and 32-bit mantissas and has no seed or channel names, so telemetry would need a hidden header step and would lose exact integers. A sister format keeps the exact kernel values, describes itself (seed, rate, channel names, units), is versioned and checked by a CRC, and is trivial to write in plain Ada and to read anywhere. The neuralese tools stay unchanged, and a small converter can map a record into NLSE steps later if Robert wants to feed it to those tools.

### 13.10 New contracts planned (each: -- INV: Name in a kern spec, a row in docs/kern-vertraege.md, a test Test_Inv_Name written first and committed red)

- Motion (Ufo_Kern.Motion): No_Aero_Force, Hold_Against_Wind, Velocity_Continuity, Arrives_Exactly, Rate_Continuity, Spin_And_Rocking_Leave_Trajectory (M2's Rotation_Leaves_Trajectory stays and is rerun with the new law).
- Sea and contact (Ufo_Kern.Sea, Ufo_Kern.Sim): Sea_Height_Pure, Sea_Height_Bounded, Contact_Is_An_Event, Destroyed_Is_Final.
- Auto (Ufo_Kern.Guidance): Auto_Arrives (inside the tolerance, stopped, no overshoot, in any wind), Auto_Landing_Soft (phase order Cruise, Approach, Landing, Landed with none skipped; the vertical speed reaches zero at the hover clearance), Landed_Hovers (a Landed craft keeps exactly the hover clearance over the local sea height and has no horizontal velocity), Disturbance_Is_Pure (the disturbance zone depends only on the craft state, the seed and the tick, and is zero above its height).
- Programme (Ufo_Kern.Manoeuvres): Programme_From_Seed (depends only on the test seed), Manoeuvre_Ends_Defined, Formation_Holds (the followers keep equal distances on the diamond in steady flight, within a tolerance).
- Recorder and export (Ufo_Kern.Recorder, Ufo_Kern.Flight_Record): Sample_Rate_Exact, Recorder_Bounded_Visible, Recorder_Matches_Replay, Record_Roundtrip, Record_Checked (a changed byte, version or magic is refused with a status).
- Crew (Ufo_Kern.Crew): Felt_Is_Proper_Acceleration, Felt_Rotation_Terms, Crew_Load_Never_Steers.
- Shapes (Ufo_Kern.Shapes): Shape_Data_Consistent (the enclosing radius covers every extent; standing room is a pure function).
- Sensors (Ufo_Kern.Crafts): Sensor_Data_Never_Steers (changing Low_Observability, Detection_Range or Sensor_Effect never changes position, velocity or attitude).
- Updated: Format_Version_Checked (version 2 accepted, version 1 refused), Bounds_Hold (new fields), Seed_Reproduces_Run and Replay_Same_Hash (rerun with new golden scripts, GNAT 12.3 and 14 equal).

39 contracts in total after M3 (12 from M2, 27 new; the updated ones keep their names).

### 13.11 Order of work (each step: failing test committed first, then the code)

0. Done on 2026-12-17: every claim of 13.1 is marked confirmed from the transcript part and the timestamped video analysis. Before any number appears in text inside the game, it is checked once more against the official transcript.
1. Format version 2 with the new fields (performance profile, jerk and turn state, hull shape, Destroyed, programme state, Low_Observability, Detection_Range, Sensor_Effect, formation option): round trip, version 1 refused, bounds.
2. base: integer sine (test vectors computed independently), then Ufo_Kern.Sea (Sea_Height_Pure, Sea_Height_Bounded).
3. Motion law and rotation law (the five motion contracts plus the rerun of M2's contracts).
4. Contact, sector top, Destroyed.
5. Crew load and hull acceleration (three crew contracts).
6. Guidance: Cruise, Approach, Landing, Landed as a hover over the sea, surface disturbance zone (four Auto contracts).
7. Manoeuvres (including Point_And_Climb), programme, Patrol, Follow, the Formation_Diamond option for Auto and flight tests, Sensor_Data_Never_Steers.
8. Recorder, flight record encoder and decoder, docs/FORMAT-flight-record.md, the ufo_cli word export.
9. Shapes data and Shape_Data_Consistent.
10. Golden scripts per manoeuvre and for Auto with landing; hashes equal on GNAT 12.3 and 14, save and load in the middle of a flight test; all gates green; plan "as built" note.

### 13.12 Open questions for Robert

None for M3. Robert gave the go on 2026-12-17 ("M3 OK"): the Test profile (about 12 g of hull acceleration) is an option and Standard stays the default.

Decided on 2026-12-17 and therefore no longer open: Landed is a hover just above the water with a disturbance zone; the recorder stays outside the World; the flight record sister format; the 150 km sector top; vehicle limits as a documented vehicle rule, not a clamp; Hold_Station covers the hover in hurricane-strength wind, so there is no second hover mode; the default hull is the cube in a sphere (13.2).

### 13.13 What stays out of the public repository

The hearing is cited only by its official title and an official link (docs/REFERENCES.md). The names of the witnesses and members, the names of bases, ships and aircraft, nicknames of the objects, and any quotes live only in the private notes outside the repository; the private deny-list was extended with them and tools/check_docs.sh checks every tracked file against it.


### 13.14 Open idea (not a requirement): escort or submerged companion

Robert's idea for claim w: the whitewater beside the object might come from a second, hidden craft below the surface (perhaps cube-shaped). It fits the six slots: the companion is a second slot craft with the Low_Observability flag, flying under the leader below the sea surface with the Follow profile. Nothing in M3 depends on it. If Robert wants it later, it needs only a rule for flight below the sea surface (a medium rule like the one in 2.4) and a shape choice; the surface disturbance data of 13.5 can then come from either craft.

### 13.15 As built (end of M3)

All 27 new contracts exist as planned (39 in total, 49 kernel tests). Differences from 13.2 to 13.14 and notes for M4:

- Packages: the formation rule got its own package, Ufo_Kern.Formation (planned inside Ufo_Kern.Manoeuvres), and the surface disturbance lives in Ufo_Kern.Guidance next to the hover rule (planned in Ufo_Kern.Sea).
- Units of acceleration: the stored hull acceleration is the exact velocity change of one tick (micrometres per tick squared; 1 unit = 4096 um/s^2), and the felt load is in um/s^2 with standard gravity written exactly as 9 806 650 um/s^2. The planned 1/65536 unit was not needed, and gravity needs no tolerance test. The planned example "a descent at exactly g feels 0" is not pinned exactly, because g is not a whole number of tick units; the tests pin hover at rest (exactly 1 g toward the deck) and exact values for combined horizontal and vertical hull acceleration.
- Profiles: Standard_Profile (acceleration 4 800 units, about 2 g; jerk 300 units per tick; 300 m/s) and Test_Profile (28 800 units, about 12 g; jerk 1 800; up to 2**26 um/tick). The names avoid a clash with Ada's package Standard. The limits are a vehicle rule: commands and demands are only checked, and decode refuses a stored acceleration above the profile limit.
- Auto: the allowed speed is the smallest of the cruise speed, the square-root braking law and a linear term near the target; the linear term stops a hunting cycle that the pure square-root law showed in the prototype. Capture at 0.5 m and 1 m/s, then rest within 1 m (Arrives_Exactly and Auto_Arrives). Destination X and Y use the plain difference, not the shortest way around the wrapped sector.
- Landing: the approach point is 30 m above mean sea, the descent is at most 10 m/s and follows the moving sea; Landed starts within 0.1 m of the hover height at a relative vertical speed of at most 0.5 m/s. The hover height is the local sea plus the outer sphere radius plus 1 m.
- Destroyed is not a separate field: a hull of 0 means destroyed (Is_Destroyed). Damage is 1 hull point per m/s of downward speed at sea contact.
- Set_Hull_Shape is accepted only at tick 0 (planned: an empty slot or a new game). The default hull changed during M3 (13.2, 2026-12-17).
- Formation: the heading of the leader is updated only when one horizontal velocity component is at least 1 m/s; followers read the leader from the state before the tick's motion, so the slot order does not matter.
- Sensors: Sensor_Effect is per sensor (radar, infrared, optical), each Normal, Invisible, Jammed or Glitch, instead of one None, Jam or Glitch value.
- Recorder: 1 024 samples per test (about 4 minutes at 4 Hz); a full recorder stops the test with Recorder_Full. Channel FELT_FIELD is reserved for the field model and is 0. Apparent airspeed exists only as a recorder channel; no gauge reads it yet.
- Export is a host function (ufo_cli export) over Ufo_Kern.Flight_Record, not a World command. ufo_cli saves the recorder after the world in the same file; a save without it still loads (the recorder then starts empty), a broken recorder section is refused.
- ufo_cli gained the word craft (mode, phase, hull, position, velocity) for readable golden runs.
- Golden runs (tests/fixtures/cli): flight (unchanged), autoland, flighttest (also compares the exported flight record after a save and load) and formation, each with a split twin that saves in the middle and loads into a fresh world. GNAT 12.3 and GNAT 14 give the same output.
- Escort and companion craft (13.14) are not part of M3.

### 13.16 As built (end of M4)

- Host ABI (host/ufo_host.ads, host/ufo_host.adb): integer-only C-convention ABI (32-bit integers, 64-bit values passed as unsigned (Lo, Hi) halves so JS hosts need no i64/BigInt ABI). 42 exported functions plus linear memory (43 exports total): init, command push, tick, state getters (tick, seed, hash, slot, craft mode/phase/hull/pos/vel/att/profile/shape/radius, wind), numeric event getters, recorder sample count and hash, save/load world and recorder through a static 1.6 MB IO buffer, and flight-record export. No game logic in host/; Ufo_Kern remains the single state.
- WASM runtime adapters (WASM build only): host/ufo_last_chance.ads/.adb exports __gnat_last_chance_handler and reports exception/file and line to JS via the single WASM import env.ufo_js_trap (D-003); host/ufo_wasm_rt.ads/.adb provides a 4 KB static secondary stack for Flight_Record.Name_Of with overflow routed to the last-chance handler, avoiding any dynamic heap allocation.
- Build (tools/build_wasm.sh): AdaWebPack at ADAWEBPACK (default ~/toolchains/adawebpack-24, -gnat2022 -gnatp -gnatwa -gnatwe -O2, D-027) and wasm-ld at WASM_LD (default /workspace/bin/wasm-ld, --no-entry --allow-undefined --strip-all -z stack-size=1048576 --initial-memory=16777216, D-006), explicit --export= list generated from External_Name attributes in host/ufo_host.ads, memcpy/memmove/memset/memcmp from libgnat.a. Produces a 40 KB obj/wasm/ufo_sim.wasm with 0 warnings.
- Native smoke and gate: tests/host_smoke.adb exercises Ufo_Host with -gnata on both GNAT 12.3 and GNAT 14 via run-tests.sh; tools/check_wasm.sh (gate wasm in tools/gates.list) replays all four golden runs (flight, autoland, flighttest, formation), their mid-run save/load split twins, and the flighttest-1.uftr export through Node WebAssembly (tests/wasm_cli.mjs) and verifies byte-for-byte identity with native output and with the embedded WASM in web/index.html.
- Minimal browser page (web/index.html, sibling web/version.txt, built by tools/build_web.sh from web/template.html): single-file HTML with inlined base64 WASM, visible Berlin-time build stamp, en-GB/de/es/fr flag switcher, WebAudio soft blip with Sound off toggle, prefers-reduced-motion support, F9 key and visible Debug button exporting poncelet-report v1 JSON and Markdown (D-007, D-017, D-025). Runs the fixed flight run on load (and all 4 golden runs on demand) and reports whether WASM hashes match native. No cockpit or 3D scene yet (M5).

### 13.17 As built (end of M5)

- Deterministic Ada music sequence (kern/ufo_kern-music.ads/.adb, -- INV: Music_Deterministic): pure integer function Beat_Freq_Hz (Seed, Beat) over an own eight-note scale, played as one short dry triangle blip per beat at 120 BPM via WebAudio with separate Music mute (M) and Sound off toggle.
- Own drawn stroke font (kern/ufo_kern-stroke_font.ads/.adb): integer vector glyphs on a 4 x 6 grid emitted as line segments; no named font anywhere in the cockpit.
- Cockpit telemetry and integer draw-list builder (kern/ufo_kern-cockpit.ads/.adb, -- INV: Cockpit_Draw_List_Valid): pure integer attitude extraction from the unit quaternion, ground speed and apparent airspeed in knots, wind arrow, Mach from an own piecewise-linear sound-speed-versus-altitude rule, radar and barometric altitude, vertical speed, flight-path marker versus nose cross, three-axis rotation angle dials, throttle bar, hull state, flight mode and event line; gauge designs from section 11 rebuilt in Ada as bounded draw lists (opcodes rect, line, arc, circle) packed into IO_Buf via ufo_build_cockpit.
- Host ABI additions (host/ufo_host.ads/.adb): ufo_music_freq, ufo_build_cockpit, ufo_craft_has_dest, ufo_craft_dest_lo/hi, ufo_craft_dest_kind, ufo_craft_rates; exercised in tests/host_smoke.adb.
- Desktop cockpit page (web/template.html -> single-file web/index.html + sibling web/version.txt, v0.5.0): WebGL2 outside view (sea waves, sky with sun disc, procedural cloud deck, camera at eye height inside the 2.5 m cube looking through the front window; explicit error with no fallback if WebGL2 is absent), 2D canvas drawing only Ada's draw list, desktop controls (W/A/S/D, R/F, mouse/arrows, Q/E, X spin, wheel/Z/C throttle, Space hold, M music, P pause, F9 debug), Auto and Flight test buttons, own drawn open-sea map view for setting Auto destinations, four languages (en-GB/de/es/fr), reduced motion, F9/Debug poncelet-report v1. Flight computation and all four golden-run hashes are unchanged.


### 13.18 As built (end of M6)

- Spacetime-metric and warp-bubble kernel package (kern/ufo_kern-metric.ads/.adb, integer-only, SPARK_Mode): field stiffness K (ppm, 1 000 000 = unchanged), reciprocal g00 = 1/K and g11 = K within 1 ppm (-- INV: Metric_Reciprocal), ship-to-world clock ratio sqrt(g00) with accumulated clock lag, effective inertial mass = rest mass * g00, vacuum refractive index n = K, apparent speed factor W = T^2 / 100 (milli-c), blueshift intensity (ppm), stability margin and collapse event (-- INV: Bubble_Collapse_Event), exact reactor energy accounting and pure pre-flight Energy_Rate_Per_Sec (-- INV: Energy_Balance), five transit modes with medium-dependent interlocks (-- INV: Transit_Interlock), and un-clamped medium-transit heating with hull hardening levels 0..3 and rate-based heat damage (-- INV: Heat_Rate_Not_Clamp).
- Crew load (kern/ufo_kern-crew.ads/.adb, kern/ufo_kern-recorder.adb, -- INV: Felt_Field_Gradient): rigid proper acceleration remains unchanged; Felt_Field reports only the tidal field-effect difference between feet and head over 1.87 m (0 when warp is off, growing with field strength and inversely with wall thickness when on, never clamped), recorded in Ch_Felt_Field.
- Optional Witness_Extreme performance profile (kern/ufo_kern-crafts.ads, kern/ufo_kern-motion.ads): Accel_Max = 96 000 um/tick^2 (~40.1 g, within 25..50 g), never the default and labelled as based on an informal estimate; Standard_Profile and Test_Profile remain unchanged.
- Save format v3 (kern/ufo_kern-save.ads/.adb): 10 new per-slot M6 fields (73 values/slot, 3 568 bytes total); older format versions (v1, v2) are refused with Bad_Version without conversion. Golden CLI expectations updated to v3 and verified byte-identical between native and WASM.
- Desktop cockpit M6 integration (kern/ufo_kern-cockpit.ads/.adb, host/ufo_host.ads/.adb, web/template.html -> web/index.html + web/version.txt, v0.6.0): Ada draw-list warp & metric panels (K, g00, g11, clock ratio + lag, n, energy rate, stability margin, R/s/T, log W gauge, reactor bar, hardening/heat/effective mass, blueshift gauge, rigid vs Felt_Field crew load), G warp toggle, V transit mode cycle, Warp Panel dialog with live Ada pre-flight energy planner and profile selector, WebGL2 blueshift tint and bubble-wall refractive distortion weakened under reduced motion.

## 14. M6 open design items (agreed by Robert, 2026-12-17)

### 14.1 Optional witness-extreme vehicle profile

- What: a third performance profile, Witness_Extreme, with a hull acceleration limit of about 25 to 50 g. It is an option the player has to choose and is clearly labelled as based on an informal estimate; Standard stays the default and Test (about 12 g, section 13.3) stays the profile backed by the hearing record.
- Source of the numbers (arithmetic on a witness estimate, not a measurement): in an informal interview, outside the hearing record, the witness estimated the 60-mile jump of claim h at 30 to 40 seconds. Rest to rest, a = 4 d / t^2 gives 4 * 96 560.64 m / (40 s)^2 = 241.4 m/s^2 = 24.6 g (statute miles, 40 s) up to 4 * 111 120 m / (30 s)^2 = 493.9 m/s^2 = 50.4 g (nautical miles, 30 s). Because the estimate is not in the hearing record, this profile is never the default and never a constant of the model.
- Crew load: the felt load (section 13.7) always shows the real load a human on board would feel. With the metric field off, the felt load equals the full rigid-craft load, so at 25 to 50 g the display shows far more than any human tolerance marker, and the record says so.
- Effect of the metric field: the felt load may be lower only when the M6 field lowers the craft's effective (inertial) mass, and only through the documented model of section 2.4 (effective inertial mass = rest mass times g00, with g00 = 1/K). The reduction is computed from g00 and the coupling rule that M6 decides for 13.7 (does the field act on every piece of matter inside equally?). It is never a clamp, a cap on the display or a separate fudge factor. If M6 decides that a lower effective mass does not reduce the felt load, the profile still flies and the crew load shows the full value.
- Test idea (written first and committed red, as for every contract): with the field off (K = 1 000 000 ppm), a flight-test manoeuvre in Witness_Extreme gives a felt load equal to the full rigid-craft load, sample by sample; with the field on, the felt load changes only through the effective-mass term derived from g00, and recomputing it from the recorded K reproduces it exactly. Selecting the profile while Auto or Flight_Test flies is refused like any Set_Performance.

## 15. Planned missions from headquarters (not implemented; agreed as a plan entry by Robert, 2026-12-18)

- Idea: headquarters gives the player tasks at strategic sites.
- Task kinds: tasks to trigger a launch of nuclear missiles, tasks to prevent such a launch, and tasks to observe only.
- Warhead state: whether a warhead is live or a dummy can remain unknown in the game. This is a game rule based on Robert's interpretation (docs/REFERENCES.md, section 9), not a sourced fact.
- Sites: all sites are fictional. Real locations of nuclear weapons and names of bases do not go into this repository (Robert, 2026-12-18).
- Status: plan entry only. Nothing of this is built. Building the missions is a separate milestone that needs Robert's Go.

### 13.19 As built (v0.6.1: orbital flight test, recorder-full status, destruction warning)

- Orbital flight test (`Ufo_Kern.Manoeuvres.Fly`, contract `Flight_Test_Reaches_Orbit`): after 60 s (3 840 ticks) of seeded atmospheric manoeuvres, the flight test climbs toward 105 km, switches to `Orbital` transit mode from 20 km altitude, sets hull hardening automatically during atmospheric passage so heat stays below `Heat_Tolerance` (the heat-damage rule in `Ufo_Kern.Metric` is unchanged), and continues flying seeded horizontal manoeuvres in vacuum above 100 km (settling at ~107.3 km for `Standard_Profile`) with 100% hull intact.
- Recorder capacity (`Ufo_Kern.Crafts.Record_Capacity`): increased from 1 024 samples (256 s) to 2 048 samples (512 s at 4 Hz) so a full flight test covers both ascent and ~113 s of orbital flight in space before stopping automatically with `Recorder_Full`. Host static IO buffer (`host/ufo_host.adb`) raised to 3.2 MB (fits within the 16 MB WASM initial memory). Save format version remains 3; all four golden CLI hashes remain unchanged.
- Event line (`Ufo_Kern.Cockpit.Evt_Recorder_Full = 23`, `web/template.html` `pollEvents`): kernel event `Recorder_Full` (`what === 4`) now updates the cockpit event line to `TEST ENDED: REC FULL` instead of leaving `FLIGHT TEST ACTIVE`.
- Destruction confirmation (`web/template.html`): before executing UI actions that risk hull damage and destruction (such as enabling warp in air with insufficient hardening, lowering hardening while hot, or configuring an unstable/underpowered warp bubble), a modal confirmation dialog asks `You really want to do this? Craft may be destroyed` (translated in DE, ES and FR). Cancelling sends no kernel command; confirming sends commands through the existing command path.
