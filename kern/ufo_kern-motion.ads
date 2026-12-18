--  The motion law of a craft: translation and rotation, one tick at a time.
--
--  The craft moves by its own drive only. There is no lift, no drag and no
--  wind force: the law never reads the wind. The vehicle limits below are a
--  documented vehicle rule (game parameters), not measured data: a command
--  above a limit is refused (Out_Of_Range), nothing is cut back.
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;

package Ufo_Kern.Motion with SPARK_Mode, Pure is

   type Limits is record
      Accel_Max  : I64;   --  um per tick**2, per axis
      Jerk       : I64;   --  um per tick**3, per axis
      Max_Speed  : I64;   --  um per tick, length of a wanted velocity
      Cruise     : I64;   --  um per tick, travel speed of Auto
      Turn_Max   : I64;   --  Q30 rad per tick, per axis
      Turn_Accel : I64;   --  Q30 rad per tick**2, per axis
   end record;

   --  Standard: 4800 um/tick**2 (about 2.0 g), 300 m/s, 2 rad/s.
   --  Test: 28800 um/tick**2 (about 12.0 g), about 4.3 km/s, 4 rad/s.
   --  (1 um/tick**2 = 4096 um/s**2; g = 9.80665 m/s**2.)
   function Limits_Of (P : Performance) return Limits is
     (case P is
         when Standard_Profile => (Accel_Max => 4_800, Jerk => 300, Max_Speed => 4_687_500,
                           Cruise => 4_687_500, Turn_Max => 2**25, Turn_Accel => 2**20),
         when Test_Profile     => (Accel_Max => 28_800, Jerk => 1_800, Max_Speed => 2**26,
                           Cruise => 50_000_000, Turn_Max => 2**26, Turn_Accel => 2**22),
         when Witness_Extreme  => (Accel_Max => 96_000, Jerk => 6_000, Max_Speed => 2**27,
                           Cruise => 100_000_000, Turn_Max => 2**26, Turn_Accel => 2**22));

   function Brake (A, J : I64) return I64
     with Pre => abs A <= 2**20 and then J in 1 .. 2**20;
   --  Velocity still added while an acceleration A is brought back to 0 at
   --  full jerk J (A - J, A - 2 J, ... while above 0; odd in A).

   function Next_Accel (V, A, Wanted : I64; L : Limits) return I64
     with Pre  => abs V <= Velocity_Limit and then abs Wanted <= Velocity_Limit
                  and then abs A <= L.Accel_Max
                  and then L.Jerk in 1 .. L.Accel_Max and then L.Accel_Max <= 2**20,
          Post => abs Next_Accel'Result <= L.Accel_Max
                  and then abs (Next_Accel'Result - A) <= L.Jerk;
   --  The acceleration of the next tick on one axis: inside the jerk window
   --  around A, the largest one (towards Wanted) after which braking at full
   --  jerk still ends at Wanted or before it. When even the smallest one
   --  passes Wanted, that one is taken and the next ticks come back.

   -- INV: No_Aero_Force
   --  The law never reads the wind: two worlds that differ only in their
   --  wind give the same craft states at every tick.

   -- INV: Hold_Against_Wind
   --  Hold_Station in a 120-knot headwind brings the craft to rest and then
   --  keeps its position exactly, tick after tick.

   -- INV: Velocity_Continuity
   --  Every tick each axis changes its velocity by at most Accel_Max and
   --  its acceleration by at most Jerk of the craft's profile; Hull_Accel is
   --  the velocity change of the tick. Not covered: the vertical axis in a
   --  tick with a contact (Ufo_Kern.Sim), the destruction of a craft, and
   --  the Landed hover, which follows the sea.

   -- INV: Arrives_Exactly
   --  On one axis, from velocity V at rest acceleration towards a wanted
   --  velocity, the law reaches the wanted velocity with acceleration 0
   --  exactly, never passes it, and needs at most
   --  |Wanted - V| / Accel_Max + 2 * Accel_Max / Jerk + 3 ticks.
   procedure Translate (C : in out Craft);
   --  One tick of the translation law on all three axes: sets Accel_State,
   --  Velocity and Hull_Accel.

   -- INV: Rate_Continuity
   --  Every tick each turn rate changes by at most Turn_Accel of the
   --  profile and reaches its target exactly; the attitude follows the rates.
   procedure Rotate (C : in out Craft);
   --  One tick of the rotation law: rates move towards Rate_Target by at
   --  most Turn_Accel per axis (Rate_Accel is the change), then the attitude
   --  turns by the new rates.

end Ufo_Kern.Motion;
