# Glossary

One term, one meaning, one identifier. A new term is added here before it is used in code, data or the user interface; no synonyms.

Terms marked "planned" belong to the flight-simulation kernel (docs/PLAN-flight-sim.md) and do not exist in the code yet.

| Term | Meaning | Identifier |
| --- | --- | --- |
| Craft state | The record that holds everything the legacy model knows about the craft. | Ufo_System.UAP_State |
| Propulsion mode | How the craft moves: hold position, atmospheric travel, or interstellar travel. | Ufo_System.Propulsion_Mode (Hover, Atmospheric_Cruise, Interstellar) |
| Wind | Speed of the air relative to the ground, in knots; has no effect on the craft's path in the planned model. | UAP_State.Current_Wind, Ufo_System.Knots |
| Wind compensation | The legacy command that stores a wind speed; refused in vacuum unless the wind is 0. | Ufo_System.Compensate_Wind |
| Rotation | Spin about the craft's own axis; separate from travel direction. | UAP_State.Is_Rotating, Ufo_System.Engage_Rotation |
| Hull integrity | Remaining hull strength in percent. | UAP_State.Hull_Integrity |
| Comfort range | Core temperature band of 18 to 25 C that the climate control aims for. | Ufo_System.Human_Min_Temp, Human_Max_Temp |
| Critical temperature | Temperature above 30 C that triggers emergency cooling. | Ufo_System.Human_Critical_Temp |
| Control step | One call of the temperature control: 1 C towards the comfort range, or 5 C by emergency cooling. | Ufo_System.Regulate_Temperature |
| Emergency cooling | Removes exactly 5 C; allowed only above the critical temperature. | Ufo_System.Emergency_Cooling |
| Environment | Nearest body, distance, pressure and obstacle of the craft's surroundings. | Ufo_System.Environment_State |
| Tick (planned) | One fixed simulation step of 1/64 second. | Kern tick |
| World (planned) | The complete serialisable game state. | Kern World |
| Slot (planned) | One of up to six player positions; human or AI. | Kern Slot |
| Command (planned) | The only way to change the World; used by local play, network play and loading. | Kern Command |
| Event (planned) | A report produced by a step, for example a refused command or a surface contact. | Kern Event |
| Interlock (planned) | A rule that refuses a command with a reason instead of changing it. | Kern interlock |
| Field stiffness K (planned) | How strongly the local vacuum is reshaped; 1 means not reshaped. | Kern warp field |
| Metric factors g00 and g11 (planned) | Time factor and space factor of the reshaped vacuum; reciprocal in the simple model. | Kern warp field |
| Warp factor W (planned) | Apparent speed of the craft as a multiple of the speed of light. | Kern warp field |
| Dimension throttle (planned) | The pilot's setting that drives the field stiffness. | Kern warp field |
| Bubble radius and wall thickness (planned) | Size of the reshaped region and the thickness of its boundary. | Kern warp field |
| Hull hardening (planned) | Level 0 to 3 that raises the heat the hull tolerates in medium transit. | Kern craft |
