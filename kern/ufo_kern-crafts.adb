package body Ufo_Kern.Crafts with SPARK_Mode is

   function New_Craft (Slot : Slot_Index) return Craft is
     (Radius          => Craft_Radius,
      Position        => (X => (I64 (Slot) - 1) * 100_000_000, Y => 0, Z => 500_000_000),
      Velocity        => Zero_Speed,
      Demand          => Zero_Speed,
      Attitude        => Identity,
      Rates           => Zero_Rate,
      Hull            => 100,
      Mode            => Manual,
      Has_Destination => False,
      Destination     => (0, 0, 0),
      Dest_Kind       => In_Air,
      Phase           => Idle,
      Test_Seed       => 0,
      Test_Ticks      => 0,
      Test_Samples    => 0,
      Export_Ready    => False);

end Ufo_Kern.Crafts;
