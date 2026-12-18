package body Ufo_Kern.Cockpit with SPARK_Mode is

   Empty_Op : constant Draw_Op := (0, 0, 0, 0, 0, 0, 0);

   function Sound_Speed_M_S (Alt_M : I64) return I64 is
      pragma Unreferenced (Alt_M);
   begin
      return 340;
   end Sound_Speed_M_S;

   function Read_Telemetry (W : World; Slot : Slot_Index) return Telemetry is
      pragma Unreferenced (W, Slot);
   begin
      return (Pitch_Deg10     => 0,
              Roll_Deg10      => 0,
              Yaw_Deg10       => 0,
              Ground_Speed_Kt => 0,
              Airspeed_Kt     => 0,
              Wind_Speed_Kt   => 0,
              Wind_Rel_Deg    => 0,
              Mach_100        => 0,
              Baro_Alt_M      => 0,
              Radar_Alt_M     => 0,
              VSpeed_Dm_S     => 0,
              Fpm_Valid       => False,
              Fpm_X_Deg10     => 0,
              Fpm_Y_Deg10     => 0,
              Hull_Pct        => 0,
              Mode            => Manual,
              Phase           => Idle);
   end Read_Telemetry;

   procedure Build_Cockpit
     (W            : World;
      Slot         : Slot_Index;
      Throttle_Pct : I64;
      Spin_On      : Boolean;
      Event_Code   : I64;
      Event_Val    : I64;
      List         : out Draw_List)
   is
      pragma Unreferenced (W, Slot, Throttle_Pct, Spin_On, Event_Code, Event_Val);
   begin
      List := (Count => 0, Ops => [others => Empty_Op]);
   end Build_Cockpit;

end Ufo_Kern.Cockpit;
