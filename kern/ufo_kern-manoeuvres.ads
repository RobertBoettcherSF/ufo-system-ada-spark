--  Manoeuvres and the flight-test programme. A manoeuvre is a pure
--  function from (kind, parameters, step, profile) to a wanted velocity
--  (world frame) and wanted turn rates (craft frame). Our own definitions;
--  the sizes are drawn from the programme generator and scaled to the
--  profile, so one programme runs with Standard and with Test limits.
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;

package Ufo_Kern.Manoeuvres with SPARK_Mode, Pure is

   type Plan is record
      Demand      : Speed_Vec;
      Rate_Target : Rate_Vec;
   end record;

   function Main_Length (Par : Param_Array) return I64 is (2 * 64 * (2 + Par (2) mod 6));
   --  Ticks of the main part: twice T, with T from 2 to 7 seconds.

   function Plan_Of (Kind : Manoeuvre_Kind; Par : Param_Array; Step : I64; P : Performance) return Plan
     with Pre => Step in 0 .. Main_Length (Par) - 1;
   --  T = Main_Length / 2; v = Max_Speed * (1/4 .. 1/2) from Par (1);
   --  a = Par (3) is a direction (1/65536 turn); r = Turn_Max * (1/4 .. 1/2)
   --  from Par (4).
   --    Hover_Dart       hold for T, then leave along a at v
   --    Point_And_Climb  pitch at rate r for T (attitude only), then climb at v/2
   --    Drop_And_Climb   climb at v/4 for T, drop at v/2 for T/2, climb at v/4
   --    Sharp_Turn       along a at v for T, then along a + 45 .. 180 degrees
   --    J_Hook           along a at v for T, then the direction turns half a turn
   --    Retrograde_Orbit one clockwise circle (seen from above) at v/2
   --    Rocking          straight at v/4 while the roll rate swings with growing size
   --    Axial_Spin       straight at v/4 while turning about the up axis at r
   --    Sprint           along a at 9/10 of Max_Speed
   --    Speed_Match      the constant velocity of a virtual reference point
   --                     (direction Par (4), speed v/2), not a craft, not drawn

   procedure Start (C : in out Craft);
   --  First manoeuvre of a programme: Prog_Rng must hold the test seed.

   procedure Fly (C : in out Craft)
     with Pre => C.Man_Kind /= None;
   --  One tick of the programme: the main part sets Demand and Rate_Target
   --  from Plan_Of; after it the craft settles (both 0) until velocity,
   --  acceleration and turn rates are 0, then the next manoeuvre is drawn.

   -- INV: Programme_From_Seed
   --  The programme depends only on the test seed: the same seed gives the
   --  same kinds and parameters in the same order, in any slot and at any
   --  tick; the same kind never comes twice in a row.

   -- INV: Manoeuvre_Ends_Defined
   --  Every manoeuvre has a main part of exactly Main_Length ticks and then
   --  settles; the next one starts only when the craft rests (velocity,
   --  acceleration and turn rates 0), with step 0.

   -- INV: Spin_And_Rocking_Leave_Trajectory
   --  Axial_Spin and Rocking change only the attitude: flying their plan
   --  with or without the turn rates gives the same positions and velocities.


   Ascent_Start_Tick    : constant := 3_840;      --  60 s of atmospheric manoeuvres before orbital climb
   Orbital_Target_Alt_M : constant := 105_000;    --  target climb altitude in vacuum (> 100 km, < 150 km)
   Orbital_Climb_Speed  : constant := 15_625_000; --  1000 m/s climb cap for high-speed profiles

   -- INV: Flight_Test_Reaches_Orbit
   --  A full flight test climbs into space (above 100 km), switches to the
   --  Orbital transit mode from 20 km altitude, sets hardening during
   --  atmospheric passage so heat stays below the allowed limit without hull
   --  damage, continues flying in space, and stops cleanly on Recorder_Full.

end Ufo_Kern.Manoeuvres;
