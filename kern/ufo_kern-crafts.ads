--  One craft: its motion state, its flight mode and its flight-test record.
package Ufo_Kern.Crafts with SPARK_Mode, Pure is

   type Flight_Mode is (Manual, Auto, Flight_Test);
   --  Manual: the pilot's commands steer. Auto: the computer flies to the
   --  destination (M2: it holds station). Flight_Test ("Auto 2"): telemetry is
   --  recorded until the pilot toggles the test off.

   type Destination_Kind is (In_Air, On_Surface);
   --  A destination on the surface makes Auto finish with a landing.

   type Auto_Phase is (Idle, Cruise, Approach, Landing, Landed);

   subtype Radius_Range is I64 range 1 .. 100_000_000;
   subtype Hull_Range is I64 range 0 .. 100;
   subtype Test_Count is I64 range 0 .. 2**40;

   Sample_Interval : constant := 16;  --  ticks between flight-test samples (4 Hz)

   type Craft is record
      Radius          : Radius_Range;
      Position        : Position_Vec;
      Velocity        : Speed_Vec;   --  world frame
      Demand          : Speed_Vec;   --  world frame, set by commands
      Attitude        : Quat;        --  craft frame to world frame
      Rates           : Rate_Vec;    --  craft frame
      Hull            : Hull_Range;
      Mode            : Flight_Mode;
      Has_Destination : Boolean;
      Destination     : Position_Vec;
      Dest_Kind       : Destination_Kind;
      Phase           : Auto_Phase;
      Test_Seed       : U64;         --  drawn from the world generator at test start
      Test_Ticks      : Test_Count;
      Test_Samples    : Test_Count;
      Export_Ready    : Boolean;     --  set when a flight test is stopped
   end record;

   function New_Craft (Slot : Slot_Index) return Craft
     with Post => New_Craft'Result.Mode = Manual
                  and then New_Craft'Result.Attitude = Identity
                  and then New_Craft'Result.Velocity = Zero_Speed;
   --  Start place: slot N is 100 m * (N - 1) along +X, 500 m up.

end Ufo_Kern.Crafts;
