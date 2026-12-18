# Kernel contracts (kern-vertraege)

Every contract is a comment `-- INV: <Name>` in a specification under `kern/`,
one row in this table and one test procedure `Test_Inv_<Name>` under `tests/`.
`tools/inv_check` checks all three directions on every run of `./run-tests.sh`
and in the `inv` gate: no contract without row and test, no row or test without contract.

Where a contract can be stated as a Pre or Post condition, the specification
carries it too; the plain-Ada build checks those at run time (`-gnata`).

| INV | Package | Meaning | Test |
| --- | --- | --- | --- |
| Roundtrip_Identity | Ufo_Kern.Save | Decoding the bytes of Encode (W) gives Ok and exactly W; the hash survives the round trip. | Test_Inv_Roundtrip_Identity |
| Format_Version_Checked | Ufo_Kern.Save | Another magic or format version is refused (Bad_Magic, Bad_Version); nothing is converted or guessed. | Test_Inv_Format_Version_Checked |
| Bounds_Hold | Ufo_Kern.Save | Every decoded value is range-checked and the first bad index is reported; a world without occupied slot or with a non-unit attitude is refused; Step keeps every value in range. | Test_Inv_Bounds_Hold |
| Attitude_Unit_Length | Ufo_Kern.Attitude | Integrating any rates keeps the quaternion within 2**34 of unit length (|q|**2 = 2**60) for any number of ticks; tested over one million ticks. | Test_Inv_Attitude_Unit_Length |
| Slot_Switch_Keeps_Craft | Ufo_Kern.Commands | Human to AI and back keeps the craft exactly; only joining or leaving (from or to Empty) gives a fresh craft. | Test_Inv_Slot_Switch_Keeps_Craft |
| Mode_Toggle_Returns_Manual | Ufo_Kern.Commands | Toggle_Auto and Toggle_Flight_Test switch into their mode and back to Manual; the craft then holds station; stopping a flight test marks its export ready. | Test_Inv_Mode_Toggle_Returns_Manual |
| Tick_Is_Exact | Ufo_Kern.Sim | Each Step adds exactly one tick (1/64 s) and moves each occupied craft by exactly its velocity (the velocity of the new tick, after the motion law); a contact puts the craft back onto the surface it touched. | Test_Inv_Tick_Is_Exact |
| Command_Order | Ufo_Kern.Sim | Interleaving commands of different slots does not change the result; inside one slot the list order counts. | Test_Inv_Command_Order |
| Interlock_Refuses_Cleanly | Ufo_Kern.Sim | A refused command changes nothing; it only gives an event with its reason. | Test_Inv_Interlock_Refuses_Cleanly |
| Rotation_Leaves_Trajectory | Ufo_Kern.Sim | Turning the craft does not change its velocity or path; a translation is turned into the world frame once, when it is given. | Test_Inv_Rotation_Leaves_Trajectory |
| Seed_Reproduces_Run | Ufo_Kern.Sim | The same seed and the same human commands give the same world and hash, including the flight-test seeds. | Test_Inv_Seed_Reproduces_Run |
| Replay_Same_Hash | Ufo_Kern.Sim | Save and load in the middle of a run, then going on, gives the same hash as running straight through. | Test_Inv_Replay_Same_Hash |
| Sea_Height_Pure | Ufo_Kern.Sea | The sea height depends only on seed, place and tick; the same arguments give the same height, nothing is stored. | Test_Inv_Sea_Height_Pure |
| Sea_Height_Bounded | Ufo_Kern.Sea | The sea height stays inside -Sea_Bound .. Sea_Bound (1.1 m) for every seed, place and tick. | Test_Inv_Sea_Height_Bounded |
| No_Aero_Force | Ufo_Kern.Motion | The motion law never reads the wind: worlds that differ only in wind give the same craft states at every tick. | Test_Inv_No_Aero_Force |
| Hold_Against_Wind | Ufo_Kern.Motion | Hold_Station in the 120-knot headwind brings the craft to rest and then keeps its position exactly. | Test_Inv_Hold_Against_Wind |
| Velocity_Continuity | Ufo_Kern.Motion | Per tick and axis the velocity changes by at most Accel_Max and the acceleration by at most Jerk of the profile; Hull_Accel is the velocity change of the tick. Not covered: the vertical axis in a contact tick, a destruction, the Landed hover. | Test_Inv_Velocity_Continuity |
| Arrives_Exactly | Ufo_Kern.Motion | On one axis the law reaches the wanted velocity exactly with acceleration 0, never passes it, within abs (Wanted - V) / Accel_Max + 2 * Accel_Max / Jerk + 3 ticks. | Test_Inv_Arrives_Exactly |
| Rate_Continuity | Ufo_Kern.Motion | Per tick each turn rate changes by at most Turn_Accel and reaches its target exactly; turning alone does not move the craft. | Test_Inv_Rate_Continuity |
| Contact_Is_An_Event | Ufo_Kern.Sim | A craft that would end below the sea is put onto it, a downward speed turns into half of it upwards and costs one hull point per m/s; at the sector top it stops rising without damage. Each contact gives exactly one event; no contact, no event. | Test_Inv_Contact_Is_An_Event |
| Destroyed_Is_Final | Ufo_Kern.Sim | At hull 0 the craft stops, keeps place and attitude, leaves Auto or the flight test (export ready), gives one Craft_Destroyed event, and every later command except Noop and Set_Slot_Controller is refused with Craft_Destroyed. | Test_Inv_Destroyed_Is_Final |
| Felt_Is_Proper_Acceleration | Ufo_Kern.Crew | The felt load is Hull_Accel (in um/s**2) plus g upwards, turned into the craft frame: exactly g along the up axis when level and at rest, length g in any attitude. | Test_Inv_Felt_Is_Proper_Acceleration |
| Felt_Rotation_Terms | Ufo_Kern.Crew | Turning adds w x (w x r) and a x r at a point r: zero on the axis, growing with the distance and with the square of the rate. | Test_Inv_Felt_Rotation_Terms |
| Crew_Load_Never_Steers | Ufo_Kern.Crew | Nothing depends on the crew load: computing it every tick or never gives the same world, and loads above 9 g refuse nothing. | Test_Inv_Crew_Load_Never_Steers |
| Shape_Data_Consistent | Ufo_Kern.Shapes | For every hull kind the enclosing radius covers every half extent (and the half diagonal of box shapes), the deck lies inside, standing room is a pure function needing 2.0 m of head room, and the default 2.5 m cube has its exact documented sphere radius. | Test_Inv_Shape_Data_Consistent |
| Auto_Arrives | Ufo_Kern.Guidance | Auto reaches an air destination in any wind: at rest within 1 m in phase Arrived; after capture the distance never grows past 1 m. | Test_Inv_Auto_Arrives |
| Auto_Landing_Soft | Ufo_Kern.Guidance | A sea destination runs Cruise or Approach, Landing, Landed in order, none skipped or repeated; at the switch to Landed the vertical speed relative to the sea is at most 0.5 m/s and no contact happened. | Test_Inv_Auto_Landing_Soft |
| Landed_Hovers | Ufo_Kern.Guidance | A Landed craft keeps exactly the hover height (sea + radius + 1 m) at every tick, with no horizontal velocity. | Test_Inv_Landed_Hovers |
| Disturbance_Is_Pure | Ufo_Kern.Guidance | The whitewater patch depends only on seed, height above the sea and tick, and is zero from 20 m up. | Test_Inv_Disturbance_Is_Pure |
| Programme_From_Seed | Ufo_Kern.Manoeuvres | The flight-test programme depends only on the test seed (same kinds and parameters in any slot, place, profile and tick); no kind twice in a row. | Test_Inv_Programme_From_Seed |
| Manoeuvre_Ends_Defined | Ufo_Kern.Manoeuvres | Every manoeuvre runs its full main part, then settles; the next starts only at rest (velocity, acceleration, turn rates 0) with step 0. | Test_Inv_Manoeuvre_Ends_Defined |
| Spin_And_Rocking_Leave_Trajectory | Ufo_Kern.Manoeuvres | Axial_Spin and Rocking change only the attitude: with or without their turn rates the positions and velocities are the same. | Test_Inv_Spin_And_Rocking_Leave_Trajectory |
| Formation_Holds | Ufo_Kern.Formation | In steady flight of the leader every follower sits on its diamond corner within 1 m; distances to the centre and between neighbours are equal within 2 m. | Test_Inv_Formation_Holds |
| Sensor_Data_Never_Steers | Ufo_Kern.Crafts | Low_Observability, Detection_Range and the per-sensor responses never change position, velocity, attitude or any decision. | Test_Inv_Sensor_Data_Never_Steers |
| Sample_Rate_Exact | Ufo_Kern.Recorder | A track holds exactly one sample per 16 test ticks; sample k is taken at test tick 16 k. | Test_Inv_Sample_Rate_Exact |
| Recorder_Bounded_Visible | Ufo_Kern.Recorder | A track never holds more than Record_Capacity samples and never overwrites one; at the capacity the World stops the test with Recorder_Full and export ready. | Test_Inv_Recorder_Bounded_Visible |
| Recorder_Matches_Replay | Ufo_Kern.Recorder | Saving world and recorder mid-test and loading both gives the same recorder and hashes as a straight run. | Test_Inv_Recorder_Matches_Replay |
| Record_Roundtrip | Ufo_Kern.Flight_Record | Decoding an encoded flight record gives Ok, the same header and the same samples. | Test_Inv_Record_Roundtrip |
| Record_Checked | Ufo_Kern.Flight_Record | A wrong size, magic, version, channel table, header value or any changed byte (CRC-32) is refused with its status. | Test_Inv_Record_Checked |
| Music_Deterministic | Ufo_Kern.Music | Beat_Freq_Hz is a pure integer function of (Seed, Beat) that always returns a pitch from Scale, identical on native and WASM. | Test_Inv_Music_Deterministic |
| Cockpit_Draw_List_Valid | Ufo_Kern.Cockpit | Build_Cockpit is a pure integer function that emits a bounded list of valid draw primitives (opcodes 1 .. 4, colour ids 0 .. Max_Color) with stroke-font labels, never mutating the world. | Test_Inv_Cockpit_Draw_List_Valid |
| Metric_Reciprocal | Ufo_Kern.Metric | For every throttle T in 0 .. 1000, g00 * g11 / Ppm_One is within 1 ppm of 1, Clock_Ratio_Ppm = Isqrt (g00 * Ppm_One), Effective_Mass_Kg = Rest_Mass_Kg * g00 / Ppm_One, and Refractive_Index_Ppm = K. | Test_Inv_Metric_Reciprocal |
| Energy_Balance | Ufo_Kern.Metric | Energy_Rate_Per_Sec is pure and monotone in W, R, S and Hardening, and each tick accounts reactor energy exactly: Reactor_After = Reactor_Before - Spent + Recharged. | Test_Inv_Energy_Balance |
| Bubble_Collapse_Event | Ufo_Kern.Metric | Below Stability_Threshold or without reactor energy, an active warp bubble collapses with Bubble_Collapse event, hull damage, Warp_On = False, Warp_T = 0 and Transit = Hover_Hold. | Test_Inv_Bubble_Collapse_Event |
| Transit_Interlock | Ufo_Kern.Metric | Select_Mode and Set_Warp refuse any mode or throttle exceeding the medium's interlock limit with Interlock_Violated and leave the world unchanged. | Test_Inv_Transit_Interlock |
| Heat_Rate_Not_Clamp | Ufo_Kern.Metric | Moving a bubble wall through air or water heats the hull proportionally to density and apparent speed with no clamp; excess heat deals hull damage as a rate over time (Heat_Damage). | Test_Inv_Heat_Rate_Not_Clamp |
| Felt_Field_Gradient | Ufo_Kern.Crew | Felt_Field is 0 with warp off, grows with field strength and inversely with wall thickness over 1.87 m when on, leaves rigid load unchanged, and is never clamped. | Test_Inv_Felt_Field_Gradient |
| Flight_Test_Reaches_Orbit | Ufo_Kern.Manoeuvres | A full flight test climbs into space (> 100 km), switches to Orbital mode from 20 km, sets atmospheric hardening so heat stays below the limit with hull undamaged, continues flying in space, and stops on Recorder_Full. | Test_Inv_Flight_Test_Reaches_Orbit |
