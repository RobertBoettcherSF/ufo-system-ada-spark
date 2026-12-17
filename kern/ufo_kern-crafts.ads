--  One craft: its motion state, its flight mode, its flight-test record,
--  its formation place and its sensor data.
package Ufo_Kern.Crafts with SPARK_Mode, Pure is

   type Flight_Mode is (Manual, Auto, Flight_Test);
   --  Manual: the pilot's commands steer. Auto: the computer flies to the
   --  destination or keeps the formation place. Flight_Test ("Auto 2"): the
   --  test programme flies and telemetry is recorded until the pilot toggles
   --  the test off.

   type Destination_Kind is (In_Air, On_Surface);
   --  A destination on the surface makes Auto finish with a landing.

   type Auto_Phase is (Idle, Cruise, Approach, Arrived, Landing, Landed);
   --  Arrived: an air destination is reached and held. Landed: the craft
   --  hovers at the hover clearance above the sea.

   type Performance is (Standard_Profile, Test_Profile);
   --  Vehicle limits (Ufo_Kern.Motion): Standard is the default; Test is the
   --  optional witness-scale profile.

   type Hull_Shape is
     (Sphere, Capsule, Cube_In_Sphere, Flat_Square,
      Tetrahedron, Cube, Octahedron, Dodecahedron, Icosahedron);

   type Manoeuvre_Kind is
     (None, Hover_Dart, Point_And_Climb, Drop_And_Climb, Sharp_Turn, J_Hook,
      Retrograde_Orbit, Rocking, Axial_Spin, Sprint, Speed_Match);

   type Corner is (No_Corner, Front, Left, Right, Rear);
   type Leader_Place is (At_Centre, At_Front);

   type Sensor_Kind is (Radar, Infrared, Optical);
   type Sensor_Response is (Normal, Invisible, Jammed, Glitch);
   type Sensor_Effects is array (Sensor_Kind) of Sensor_Response;
   --  Data for later sensors (M7, M8): how each kind of sensor sees this
   --  craft. No number is attached in M3.

   subtype Radius_Range is I64 range 1 .. 100_000_000;
   subtype Hull_Range is I64 range 0 .. 100;     --  0 means Destroyed
   subtype Test_Count is I64 range 0 .. 2**40;
   subtype Accel is I64 range -2**20 .. 2**20;   --  motion-law acceleration, um per tick**2
   subtype Delta_V is I64 range -2**30 .. 2**30; --  velocity change of one tick
   subtype Rate_Delta is I64 range -2**27 .. 2**27;
   subtype Leader_Index is I64 range 0 .. Max_Slots;   --  0: no formation
   subtype Spacing_Range is I64 range 0 .. 10_000_000_000;
   subtype Detection_Distance is I64 range 0 .. Position_Limit;   --  0: not set
   subtype Param is I64 range 0 .. 65_535;
   type Param_Array is array (1 .. 4) of Param;

   type Accel_Vec is record
      X, Y, Z : Accel;
   end record;

   type Delta_V_Vec is record
      X, Y, Z : Delta_V;
   end record;

   type Rate_Delta_Vec is record
      X, Y, Z : Rate_Delta;
   end record;

   Sample_Interval : constant := 16;    --  ticks between flight-test samples (4 Hz)
   Record_Capacity : constant := 1_024; --  samples per flight test (256 s); then the test stops

   type Craft is record
      Radius          : Radius_Range;    --  enclosing sphere (contact); fixed by Shape except for Sphere
      Shape           : Hull_Shape;
      Position        : Position_Vec;
      Velocity        : Speed_Vec;       --  world frame
      Accel_State     : Accel_Vec;       --  motion-law acceleration, world frame
      Demand          : Speed_Vec;       --  wanted velocity, world frame
      Hull_Accel      : Delta_V_Vec;     --  velocity change of the last tick
      Attitude        : Quat;            --  craft frame to world frame
      Rates           : Rate_Vec;        --  turn rates, craft frame
      Rate_Target     : Rate_Vec;        --  wanted turn rates, craft frame
      Rate_Accel      : Rate_Delta_Vec;  --  turn-rate change of the last tick
      Hull            : Hull_Range;
      Profile         : Performance;
      Mode            : Flight_Mode;
      Has_Destination : Boolean;
      Destination     : Position_Vec;
      Dest_Kind       : Destination_Kind;
      Phase           : Auto_Phase;
      Test_Seed       : U64;             --  drawn from the world generator at test start
      Test_Ticks      : Test_Count;
      Test_Samples    : Test_Count;
      Export_Ready    : Boolean;         --  set when a flight test stops
      Prog_Rng        : U64;             --  programme generator, starts at Test_Seed
      Man_Kind        : Manoeuvre_Kind;
      Man_Step        : Test_Count;
      Man_Par         : Param_Array;
      Leader          : Leader_Index;    --  formation leader slot, 0: none
      Place           : Corner;
      Leader_At       : Leader_Place;
      Spacing         : Spacing_Range;   --  um from the diamond centre
      Heading_X       : Quat_Part;       --  travel heading (Q30 unit vector), the
      Heading_Y       : Quat_Part;       --  frame of a formation led by this craft
      Low_Observability : Boolean;
      Detection_Range : Detection_Distance;
      Sensors         : Sensor_Effects;
   end record;

   function Is_Destroyed (C : Craft) return Boolean is (C.Hull = 0);

   -- INV: Sensor_Data_Never_Steers
   --  Low_Observability, Detection_Range and Sensors are data for later
   --  sensors only: setting them never changes position, velocity,
   --  attitude or any decision of the kernel.

   function New_Craft (Slot : Slot_Index) return Craft
     with Post => New_Craft'Result.Mode = Manual
                  and then New_Craft'Result.Attitude = Identity
                  and then New_Craft'Result.Velocity = Zero_Speed;
   --  Start place: slot N is 100 m * (N - 1) along +X, 500 m up; the default
   --  hull of Ufo_Kern.Shapes (2.5 m cube in a clear sphere), Standard
   --  profile, heading +X, all sensors Normal.

end Ufo_Kern.Crafts;
