--  What the crew feels: the proper acceleration at points inside the craft,
--  in the craft frame, in um per s**2. Read-only: nothing in the kernel
--  reads these values to steer.
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;

package Ufo_Kern.Crew with SPARK_Mode, Pure is

   G : constant := 9_806_650;   --  standard gravity, um per s**2

   --  Marks for the display and the flight record, from general knowledge:
   --  around 3 g most untrained people start to struggle, around 9 g is the
   --  limit trained pilots in pressure suits reach for short times.
   Mark_Low  : constant := 3 * G;
   Mark_High : constant := 9 * G;

   type Felt_Vec is record
      X, Y, Z : I64;
   end record;

   type Point is record   --  um in the craft frame, centre at 0
      X, Y, Z : I64;
   end record;

   function Person_Middle (C : Craft) return Point;
   --  Middle of a standing person (1.87 m tall) on the deck of C's hull.

   function Felt (C : Craft; P : Point) return Felt_Vec
     with Pre => abs P.X <= 2**27 and then abs P.Y <= 2**27 and then abs P.Z <= 2**27;


   type Crew_Load is record
      Middle    : Felt_Vec;   --  at Person_Middle
      Magnitude : I64;        --  length of Middle
      Edge_Max  : I64;        --  largest length at eight points on the usable deck edge
                              --  (round deck: every eighth turn; square deck: sides and corners)
      Head_Feet  : I64;        --  length of the difference head minus feet
      Felt_Field : I64;        --  tidal field-effect difference over 1.87 m (0 when warp off)
   end record;

   function Load (C : Craft) return Crew_Load;

   -- INV: Felt_Is_Proper_Acceleration
   --  The felt acceleration is the hull's acceleration (Hull_Accel, scaled
   --  to um/s**2) plus g upwards, turned into the craft frame: at rest it is
   --  g straight down the craft's up axis when level, and its length is g in
   --  any attitude (within rounding).

   -- INV: Felt_Rotation_Terms
   --  Turning adds the centripetal term w x (w x r) and the Euler term
   --  a x r at a point r: zero on the turn axis, growing with the distance
   --  from it and with the square of the rate.

   -- INV: Crew_Load_Never_Steers
   --  No command, refusal or motion depends on the crew load: a run gives
   --  the same world whether the load is computed every tick or never, and
   --  loads far above Mark_High refuse nothing.

   -- INV: Felt_Field_Gradient
   --  Felt_Field is 0 when the warp field is off, grows with field strength
   --  and inversely with bubble wall thickness over 1.87 m when on, leaves
   --  rigid crew load unchanged, and is never clamped.

end Ufo_Kern.Crew;
