# Glossary

One term, one meaning, one identifier. A new term is added here before it is used in code, data or the user interface; no synonyms.

Terms marked "planned" belong to later milestones (docs/PLAN-flight-sim.md) and do not exist in the code yet.

| Term | Meaning | Identifier |
| --- | --- | --- |
| Tick | One fixed simulation step of exactly 1/64 second. | Ufo_Kern.Ticks_Per_Second, World.Tick |
| World | The complete serialisable game state: tick, seed, generator state, wind, six slots. | Ufo_Kern.Worlds.World |
| Seed | The explicit number a run starts from; kept in the world, every save and every export. | World.Seed |
| Slot | One of six player positions; Empty, Human or AI. | Ufo_Kern.Worlds.Slot, Controller_Kind |
| Craft | One craft with its motion, mode, hull shape and flight-test record. | Ufo_Kern.Crafts.Craft |
| Command | The only way to change the World; used by local play, network play, the AI and replays. | Ufo_Kern.Commands.Command |
| Refusal | The reason a command was not applied; the world stays unchanged. | Ufo_Kern.Commands.Refusal |
| Interlock | A rule that refuses a command with a reason instead of changing it. | Ufo_Kern.Commands.Validate |
| Event | The report of one command in a step: accepted, or refused with its reason. | Ufo_Kern.Sim.Event |
| Step | One tick of the world: commands, AI, motion, tick counter. | Ufo_Kern.Sim.Step |
| Demand | The velocity the pilot asked for, turned into the world frame when given. | Craft.Demand |
| Attitude | Orientation of the craft as a unit quaternion (Q30). | Craft.Attitude, Ufo_Kern.Attitude |
| Turn rates | Rotation speed about the three craft axes, Q30 radians per tick. | Craft.Rates |
| Hold station | Stop moving and turning. | Hold_Station |
| Wind | Speed of the air over the ground; it moves no craft (no lift, no drag). | World.Wind |
| Hull integrity | Remaining hull strength in percent. | Craft.Hull |
| Flight mode | Who flies: the pilot (Manual), the computer to a destination (Auto) or the test programme (Flight_Test). | Ufo_Kern.Crafts.Flight_Mode |
| Destination | A world position for Auto; on the surface it means Auto ends with a landing. | Craft.Destination, Destination_Kind |
| Auto phase | Progress of Auto: Idle, Cruise, Approach, Landing, Landed . | Ufo_Kern.Crafts.Auto_Phase |
| Flight test | Recorded test flight ("Auto 2"); stopping it marks the export ready. | Flight_Test, Test_Seed, Test_Samples, Export_Ready |
| Computer pilot | AI that decides inside Step and is not logged. | Ufo_Kern.Pilots.Decide |
| Save | The world as fixed 64-bit little-endian values with magic and format version. | Ufo_Kern.Save.Encode, Decode |
| State hash | FNV-1a over the save bytes; equal hashes mean equal worlds. | Ufo_Kern.Save.World_Hash |
| Sector | The flying area; in M2 it wraps on every axis. | Ufo_Kern.Position_Limit |
| Contract | A rule of the kernel: "-- INV: Name" in a spec, a row in docs/kern-vertraege.md, a test. | tools/inv_check |
| Field stiffness K (planned) | How strongly the local vacuum is reshaped; 1 means not reshaped. | Kern warp field |
| Metric factors g00 and g11 (planned) | Time factor and space factor of the reshaped vacuum; reciprocal in the simple model. | Kern warp field |
| Warp factor W (planned) | Apparent speed of the craft as a multiple of the speed of light. | Kern warp field |
| Dimension throttle (planned) | The pilot's setting that drives the field stiffness. | Kern warp field |
| Bubble radius and wall thickness (planned) | Size of the reshaped region and the thickness of its boundary. | Kern warp field |
| Hull hardening (planned) | Level 0 to 3 that raises the heat the hull tolerates in medium transit. | Kern craft |
| Witness estimate | A number taken from testimony: unmeasured and unverified; never used as a physical constant. | docs/PLAN-flight-sim.md, section 13 |
| Performance profile | The craft's limits for acceleration, jerk, turn rate and turn acceleration: Standard or Test. | Ufo_Kern.Motion, Set_Performance |
| Hull acceleration | How fast the craft's coordinate velocity changes, in the world frame. | Ufo_Kern.Crafts.Hull_Accel |
| Felt load | What a person standing on the deck feels: proper acceleration plus the rotation terms; kept separate from the hull acceleration. | Ufo_Kern.Crew |
| Manoeuvre | A pure rule from kind, parameters and step to a demand and turn rates; used by flight tests, AI and macros. | Ufo_Kern.Manoeuvres |
| Flight programme | The repeating list of manoeuvres a flight test draws from its test seed. | Ufo_Kern.Manoeuvres.Plan_Of |
| Recorder | The kernel object that stores flight-test samples; it is not part of the World. | Ufo_Kern.Recorder |
| Flight record | The exported file of a flight test: header with seeds and channels, integer samples, CRC-32. | docs/FORMAT-flight-record.md |
| Hull shape | The form of the hull as data (kind plus dimensions): sphere, capsule, cube in sphere, flat square or a Platonic solid; chosen before the first tick. | Ufo_Kern.Shapes.Geometry, Craft.Shape |
| Default hull | A 2.5 m cube (0.1 m wall, 2.3 m inside) in a clear sphere touching its corners, radius 2 165 064 um; decided 2026-12-17. | Ufo_Kern.Shapes.Default_Shape, Default_Radius |
| Enclosing sphere | The sphere around any hull; the only geometry used for contact, hover clearance and the sector top. | Craft.Radius |
| Standing room | Deck area with at least 2.0 m head room (1.87 m person plus 0.13 m). | Ufo_Kern.Shapes.Has_Standing_Room |
| Sector top | The upper boundary of the flying area; a contact rule like the sea, not a clamp. | Ufo_Kern.Sector_Top, Ufo_Kern.Sim |
| Surface disturbance | The whitewater patch a hovering craft's field makes on the sea: centre, radius and intensity as data; drawn in M5. | Ufo_Kern.Guidance.Disturbance_Of |
| Low observability | A per-craft flag that later sensors read; it never changes motion. | Ufo_Kern.Crafts, Set_Low_Observability |
| Detection range | A per-craft distance for future AI and multiplayer sensors; 0 means not set. | Ufo_Kern.Crafts, Set_Low_Observability |
| Formation | Followers kept at fixed offsets in a leader's frame; the diamond option puts four craft at equal distances. | Ufo_Kern.Formation, Set_Formation |
| Sensor effect | What one sensor (radar, infrared, optical) shows of a craft: normal, invisible, jammed or glitching; data only, read by later sensors. | Ufo_Kern.Crafts, Set_Sensor_Effect |
| Computer profile | What a computer pilot does: Idle, Patrol (a loop of four waypoints) or Follow (keep a formation place). | Ufo_Kern.Worlds.AI_Profile |
| Host ABI | Integer-only interface between the Ada kernel and a JS or native host (no game logic). | Ufo_Host |
| Draw list | Bounded array of integer graphics primitives (rect, line, arc, circle) computed in Ada and drawn by JS. | Ufo_Kern.Cockpit.Draw_List |
| Stroke font | Own vector glyph set on a 4 x 6 integer grid emitted as line segments; no named font. | Ufo_Kern.Stroke_Font |
| Music sequence | Pure integer pitch function of (Seed, Beat) at 120 BPM from an own eight-note scale. | Ufo_Kern.Music.Beat_Freq_Hz |
