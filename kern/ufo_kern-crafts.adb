with Ufo_Kern.Shapes;

package body Ufo_Kern.Crafts with SPARK_Mode is

   function New_Craft (Slot : Slot_Index) return Craft is
     (Radius            => Ufo_Kern.Shapes.Default_Radius,
      Shape             => Ufo_Kern.Shapes.Default_Shape,
      Position          => (X => (I64 (Slot) - 1) * 100_000_000, Y => 0, Z => 500_000_000),
      Velocity          => Zero_Speed,
      Accel_State       => (0, 0, 0),
      Demand            => Zero_Speed,
      Hull_Accel        => (0, 0, 0),
      Attitude          => Identity,
      Rates             => Zero_Rate,
      Rate_Target       => Zero_Rate,
      Rate_Accel        => (0, 0, 0),
      Hull              => 100,
      Profile           => Standard_Profile,
      Mode              => Manual,
      Has_Destination   => False,
      Destination       => (0, 0, 0),
      Dest_Kind         => In_Air,
      Phase             => Idle,
      Test_Seed         => 0,
      Test_Ticks        => 0,
      Test_Samples      => 0,
      Export_Ready      => False,
      Prog_Rng          => 0,
      Man_Kind          => None,
      Man_Step          => 0,
      Man_Par           => [others => 0],
      Leader            => 0,
      Place             => No_Corner,
      Leader_At         => At_Centre,
      Spacing           => 0,
      Heading_X         => Q_One,
      Heading_Y         => 0,
      Low_Observability => False,
      Detection_Range   => 0,
      Sensors           => [others => Normal]);

end Ufo_Kern.Crafts;
