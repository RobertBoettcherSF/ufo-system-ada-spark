--  The one command path. Local input, network input, AI decisions and
--  replays all become Command values; Validate decides, Apply changes the
--  world. Nothing else changes a world.
with Ufo_Kern.Worlds; use Ufo_Kern.Worlds;

package Ufo_Kern.Commands with SPARK_Mode, Pure is

   type Command_Kind is
     (Noop,
      Set_Translation,      --  P1..P3: wanted velocity in the craft frame, um per tick
      Set_Rotation,         --  P1..P3: wanted turn rates in the craft frame, Q30 rad per tick
      Hold_Station,         --  stop moving and turning (wanted velocity and rates 0)
      Set_Slot_Controller,  --  P1: 0 Empty, 1 Human, 2 AI (lobby, host only)
      Set_Destination,      --  P1..P3: world position; P4: 0 in the air (height 10 m ..
                            --  Sector_Top - 100 m), 1 on the sea surface (height 0)
      Toggle_Auto,          --  Manual <-> Auto (needs a destination)
      Toggle_Flight_Test,   --  Manual <-> Flight_Test; stopping marks the export ready
      Set_Performance,      --  P1: 0 Standard, 1 Test (Manual and at rest only)
      Set_Hull_Shape,       --  P1: shape (Hull_Shape'Pos); P2: radius for Sphere, else 0 (tick 0 only)
      --  Host commands (lobby and scenario; only the host, From_Human, gives them):
      Set_Formation,        --  P1: leader slot (0 leaves); P2: corner 1 Front, 2 Left, 3 Right,
                            --  4 Rear; P3: leader 0 at the centre, 1 on the front corner;
                            --  P4: spacing in um, 1 m .. 10 km (all 0 to leave)
      Set_AI_Profile,       --  P1: 0 Idle, 1 Patrol, 2 Follow
      Set_Low_Observability,  --  P1: 0 or 1; P2: detection range in um (0: not set)
      Set_Sensor_Effect,    --  P1: 0 radar, 1 infrared, 2 optical; P2: 0 Normal, 1 Invisible,
                            --  2 Jammed, 3 Glitch
      Select_Mode,          --  P1: Transit_Mode'Pos (0..4)
      Set_Warp,             --  P1: 0 off / 1 on; P2: R (dm); P3: s (cm); P4: T (permille)
      Set_Hardening);       --  P1: hardening level 0 .. 3
                            --  2 Jammed, 3 Glitch

   type Command is record
      Slot           : I64;   --  raw slot number from outside; checked by Validate
      Kind           : Command_Kind;
      P1, P2, P3, P4 : I64;
   end record;

   type Source_Kind is (From_Human, From_AI);

   type Refusal is
     (None,                  --  accepted
      Bad_Slot,              --  slot number outside 1 .. 6
      Empty_Slot,            --  nobody controls this slot
      Wrong_Controller,      --  the source does not control this slot
      Out_Of_Range,          --  a parameter is outside its range
      Computer_Has_Control,  --  manual command while Auto or Flight_Test flies
      No_Destination,        --  Auto needs a destination
      Mode_Busy,             --  the other automatic mode is running
      Last_Occupied_Slot,    --  the last occupied slot cannot be emptied
      Not_At_Rest,           --  the profile changes only while the craft rests
      Craft_Destroyed,       --  the craft of this slot is destroyed
      Not_New_Game,          --  the hull shape is chosen before the first tick only
      Bad_Formation,         --  self, empty or following leader, chain, taken or mismatched corner
      Interlock_Violated);   --  transit mode or warp throttle exceeds the medium interlock

   Max_Commands : constant := 64;   --  per tick
   type Command_List is array (Positive range <>) of Command;

   function Validate (W : World; C : Command; Source : Source_Kind) return Refusal;
   --  Set_Translation: each value at most Demand_Limit and the length of
   --  (P1, P2, P3) at most Max_Speed of the profile; Set_Rotation: each value
   --  at most Turn_Max of the profile (Ufo_Kern.Motion.Limits_Of).

   -- INV: Slot_Switch_Keeps_Craft
   --  Switching a slot between Human and AI keeps its craft exactly; only a
   --  change from or to Empty gives the slot a fresh craft.

   -- INV: Mode_Toggle_Returns_Manual
   --  Toggle_Auto and Toggle_Flight_Test each switch to their mode and back to
   --  Manual; on the way back the craft holds station, and stopping a flight
   --  test marks its export ready.
   procedure Apply (W : in out World; C : Command)
     with Pre  => Validate (W, C, From_Human) = None or else Validate (W, C, From_AI) = None,
          Post => W.Tick = W.Tick'Old and then W.Seed = W.Seed'Old
                  and then Occupied (W) >= 1;

end Ufo_Kern.Commands;
