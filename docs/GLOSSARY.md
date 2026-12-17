# Glossary

One term, one meaning, one identifier. A new term is added here before it is used in code, data or the user interface; no synonyms.

Terms marked "planned" belong to later milestones (docs/PLAN-flight-sim.md) and do not exist in the code yet.

| Term | Meaning | Identifier |
| --- | --- | --- |
| Tick | One fixed simulation step of exactly 1/64 second. | Ufo_Kern.Ticks_Per_Second, World.Tick |
| World | The complete serialisable game state: tick, seed, generator state, wind, six slots. | Ufo_Kern.Worlds.World |
| Seed | The explicit number a run starts from; kept in the world, every save and every export. | World.Seed |
| Slot | One of six player positions; Empty, Human or AI. | Ufo_Kern.Worlds.Slot, Controller_Kind |
| Craft | One sphere craft with its motion, mode and flight-test record. | Ufo_Kern.Crafts.Craft |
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
| Auto phase | Progress of Auto: Idle, Cruise, Approach, Landing, Landed (guidance from M3). | Ufo_Kern.Crafts.Auto_Phase |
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
