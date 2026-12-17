--  Root of the simulation kernel: units, bounds and the shared value types.
--
--  Units (see docs/PLAN-flight-sim.md, section 10):
--    length    micrometres (um), integer
--    time      ticks; one tick is exactly 1/64 s
--    velocity  micrometres per tick
--    angles    Q30 fixed point (2**30 = 1.0); rates in Q30 radians per tick
--  The kernel uses integers only, so every compiler and the WASM build give
--  bit-identical results.
with Ufo_Base; use Ufo_Base;

package Ufo_Kern with SPARK_Mode, Pure is

   Ticks_Per_Second : constant := 64;
   Max_Slots        : constant := 6;

   Position_Limit : constant := 2**52;  --  um; the sector wraps at +-limit
   Velocity_Limit : constant := 2**29;  --  um per tick, per axis
   Demand_Limit   : constant := 2**28;  --  um per tick, per axis, craft frame
   Rate_Limit     : constant := 2**26;  --  Q30 radians per tick, per axis
   Q_One          : constant := 2**30;  --  1.0 in Q30

   Craft_Radius : constant := 4_000_000;  --  um (sphere of 4 m)
   Deck_Drop    : constant := 1_000_000;  --  um; the flat deck lies 1 m below the centre

   --  Headwind of 120 knots (61.733 m/s) along -X, in um per tick.
   Default_Wind_X : constant := -964_583;

   --  Vertical extent of the sector (M3): the sea below, a contact rule at
   --  the top. Heights are measured from the mean sea level (Z = 0).
   Sector_Top : constant := 150_000_000_000;   --  um (150 km), game parameter
   Sea_Bound  : constant := 1_100_000;         --  um; |sea height| never exceeds this

   subtype Coord is I64 range -Position_Limit .. Position_Limit - 1;
   subtype Speed is I64 range -Velocity_Limit .. Velocity_Limit;
   subtype Rate is I64 range -Rate_Limit .. Rate_Limit;
   subtype Quat_Part is I64 range -Q_One .. Q_One;
   subtype Tick_Count is I64 range 0 .. 2**40;

   type Slot_Index is range 1 .. Max_Slots;

   type Position_Vec is record
      X, Y, Z : Coord;
   end record;

   type Speed_Vec is record
      X, Y, Z : Speed;
   end record;

   type Rate_Vec is record
      X, Y, Z : Rate;
   end record;

   type Quat is record
      W, X, Y, Z : Quat_Part;
   end record;

   Zero_Speed : constant Speed_Vec := (0, 0, 0);
   Zero_Rate  : constant Rate_Vec := (0, 0, 0);
   Identity   : constant Quat := (Q_One, 0, 0, 0);

end Ufo_Kern;
