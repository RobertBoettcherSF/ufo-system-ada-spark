--  Auto: guidance to the destination, landing, the Landed hover and the
--  surface disturbance below a low craft. All distances in um, speeds in um
--  per tick. The numbers are game parameters.
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;

package Ufo_Kern.Guidance with SPARK_Mode, Pure is

   Capture_Radius  : constant := 500_000;      --  0.5 m: close enough to stop
   Capture_Speed   : constant := 15_625;       --  1 m/s: slow enough to stop
   Arrive_Tol      : constant := 1_000_000;    --  1 m: where an arrived craft rests
   Approach_Height : constant := 30_000_000;   --  30 m above mean sea: start of a landing
   Clearance       : constant := 1_000_000;    --  1 m: hover gap of Landed (sphere to sea)
   Descent_Max     : constant := 156_250;      --  10 m/s: fastest landing descent
   Land_Tol        : constant := 100_000;      --  0.1 m
   Touch_Speed     : constant := 7_812;        --  0.5 m/s: vertical speed relative to the sea
   Air_Low         : constant := 10_000_000;   --  lowest air destination, 10 m
   Air_High        : constant := Sector_Top - 100_000_000;   --  highest air destination

   function Toward (Dx, Dy, Dz, Speed : I64) return Speed_Vec
     with Pre => abs Dx <= 2**54 and then abs Dy <= 2**54 and then abs Dz <= 2**54
                 and then Speed in 0 .. 2**27;
   --  A velocity of length Speed (rounded down per axis) along (Dx, Dy, Dz);
   --  zero for the zero vector.

   function Allowed_Speed (Distance : I64; C : Craft) return I64
     with Pre => Distance >= 0;
   --  The largest speed that still stops in Distance: the least of the
   --  cruise speed, sqrt (2 * (Accel_Max / 2) * Distance) and
   --  Distance / (2 * Accel_Max / Jerk) (the last one ends the approach
   --  without hunting around the target).

   function Hover_Height (Seed : U64; C : Craft; Tick : Tick_Count) return I64;
   --  Height of the craft centre when Landed: local sea + radius + Clearance.

   procedure Steer (Seed : U64; Tick : Tick_Count; C : in out Craft)
     with Pre => C.Mode = Auto and then C.Has_Destination;
   --  Sets the wanted velocity and the phase for one tick. Cruise and
   --  Approach fly to the destination (an On_Surface destination: to the
   --  point Approach_Height above it). Inside Capture_Radius and below
   --  Capture_Speed an air destination becomes Arrived (wanted velocity 0)
   --  and a surface destination becomes Landing: a vertical descent towards
   --  Hover_Height, at most Descent_Max, following the moving sea; within
   --  Land_Tol and Touch_Speed (relative to the sea) it becomes Landed.

   type Disturbance is record
      Radius    : I64;   --  um, on the sea below the craft centre
      Intensity : I64;   --  0 .. 1000 (per mille)
   end record;

   Disturb_Height : constant := 20_000_000;   --  20 m above the sea: none above
   Disturb_Radius : constant := 12_000_000;   --  12 m at the lowest

   function Disturbance_Of (Seed : U64; Height_Above_Sea : I64; Tick : Tick_Count) return Disturbance
     with Post => Disturbance_Of'Result.Intensity in 0 .. 1000
                  and then Disturbance_Of'Result.Radius in 0 .. Disturb_Radius;
   --  The whitewater patch the craft's field stirs: data only, drawn in M5.
   --  Height_Above_Sea is measured from the sea surface to the lowest point
   --  of the enclosing sphere.

   -- INV: Auto_Arrives
   --  In Auto an air destination is reached in any wind: the craft comes
   --  to rest (velocity and acceleration 0) within Arrive_Tol of it, in phase
   --  Arrived, and its distance never grows past Arrive_Tol after capture.

   -- INV: Auto_Landing_Soft
   --  A surface destination goes through Cruise or Approach, Landing and
   --  Landed in this order, none skipped and none repeated, and at the
   --  switch to Landed the vertical speed relative to the sea is at most
   --  Touch_Speed and no contact has happened.

   -- INV: Landed_Hovers
   --  A Landed craft keeps exactly Hover_Height over the local sea at every
   --  tick and has no horizontal velocity.

   -- INV: Disturbance_Is_Pure
   --  The disturbance depends only on the seed, the height above the sea
   --  and the tick, and is zero from Disturb_Height up.

end Ufo_Kern.Guidance;
