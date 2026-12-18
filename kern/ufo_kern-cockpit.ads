--  Cockpit telemetry and integer draw-list builder for the primary desktop
--  instruments (M5). Computes attitude, speeds, Mach, altitudes, vertical
--  speed, wind arrow, flight-path marker, hull state and event line in
--  integers only; JavaScript only draws the emitted primitives.
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;
with Ufo_Kern.Worlds; use Ufo_Kern.Worlds;

package Ufo_Kern.Cockpit with SPARK_Mode, Pure is

   Canvas_W     : constant := 1_280;
   Canvas_H     : constant := 720;
   Max_Draw_Ops : constant := 8_192;

   --  Primitive opcodes (shared with JS renderer):
   --    Op_Rect   : A=X,  B=Y,  C=W,  D=H,  E=Color, F=Filled (0/1)
   --    Op_Line   : A=X1, B=Y1, C=X2, D=Y2, E=Color, F=Width
   --    Op_Arc    : A=CX, B=CY, C=R,  D=Start_Deg10, E=End_Deg10, F=Color
   --    Op_Circle : A=CX, B=CY, C=R,  D=Color, E=Filled (0/1), F=Width
   Op_Rect   : constant := 1;
   Op_Line   : constant := 2;
   Op_Arc    : constant := 3;
   Op_Circle : constant := 4;

   --  Semantic colour indices (0 .. Max_Color):
   Col_Panel_Bg : constant := 0;
   Col_Frame    : constant := 1;
   Col_Border   : constant := 2;
   Col_Hud      : constant := 3;
   Col_Hud_Dim  : constant := 4;
   Col_Accent   : constant := 5;
   Col_Ok       : constant := 6;
   Col_Warn     : constant := 7;
   Col_Alert    : constant := 8;
   Col_Text     : constant := 9;
   Col_Muted    : constant := 10;
   Col_Sky_Ref  : constant := 11;
   Max_Color    : constant := 11;

   --  Event line codes passed from the host:
   Evt_None              : constant := 0;
   Evt_Hold_Station      : constant := 1;
   Evt_Auto_On           : constant := 2;
   Evt_Auto_Off          : constant := 3;
   Evt_Flight_Test_On    : constant := 4;
   Evt_Flight_Test_Off   : constant := 5;
   Evt_Surface_Contact   : constant := 6;
   Evt_Top_Contact       : constant := 7;
   Evt_Destroyed         : constant := 8;
   Evt_Computer_Control  : constant := 9;
   Evt_No_Destination    : constant := 10;
   Evt_Destination_Set   : constant := 11;
   Evt_Spin_On           : constant := 12;
   Evt_Spin_Off          : constant := 13;
   Evt_Paused            : constant := 14;
   Evt_Warp_On           : constant := 15;
   Evt_Warp_Off          : constant := 16;
   Evt_Mode_Changed      : constant := 17;
   Evt_Interlock         : constant := 18;
   Evt_Bubble_Collapse   : constant := 19;
   Evt_Heat_Damage       : constant := 20;
   Evt_Hardening         : constant := 21;
   Evt_Profile           : constant := 22;
   Evt_Recorder_Full     : constant := 23;

   type Draw_Op is record
      Kind, A, B, C, D, E, F : I64;
   end record;

   type Draw_Op_Array is array (1 .. Max_Draw_Ops) of Draw_Op;

   type Draw_List is record
      Count : Natural range 0 .. Max_Draw_Ops;
      Ops   : Draw_Op_Array;
   end record;

   type Telemetry is record
      Pitch_Deg10     : I64;   --  -900 .. 900 (nose up positive)
      Roll_Deg10      : I64;   --  -1800 .. 1800 (right wing down positive)
      Yaw_Deg10       : I64;   --  0 .. 3599 (heading degrees * 10, 0 = +X)
      Ground_Speed_Kt : I64;   --  horizontal ground speed in knots
      Airspeed_Kt     : I64;   --  apparent airspeed |V - Wind| in knots
      Wind_Speed_Kt   : I64;   --  wind speed in knots
      Wind_Rel_Deg    : I64;   --  0 .. 359, wind vector direction relative to nose
      Mach_100        : I64;   --  Mach number * 100
      Baro_Alt_M      : I64;   --  altitude above mean sea level in metres
      Radar_Alt_M     : I64;   --  clearance above sea wave surface in metres
      VSpeed_Dm_S     : I64;   --  vertical speed in 0.1 m/s
      Fpm_Valid       : Boolean;
      Fpm_X_Deg10     : I64;   --  horizontal flight-path angle from nose (deg * 10)
      Fpm_Y_Deg10     : I64;   --  vertical flight-path angle from nose (deg * 10)
      Hull_Pct        : Hull_Range;
      Mode            : Flight_Mode;
      Phase           : Auto_Phase;
      Transit         : Transit_Mode;
      Warp_On         : Boolean;
      Bubble_R        : Bubble_Radius;
      Bubble_S        : Bubble_Wall;
      Warp_T          : Warp_Throttle;
      K_Ppm           : I64;
      G00_Ppm         : I64;
      G11_Ppm         : I64;
      Clock_Ratio_Ppm : I64;
      Clock_Lag_Ms    : I64;
      Eff_Mass_Kg     : I64;
      Refractive_Ppm  : I64;
      Warp_W_Mc       : I64;
      Energy_Rate_S   : I64;
      Stability_Pm    : I64;
      Reactor_Pct     : I64;
      Hardening       : Hardening_Level;
      Hull_Heat       : I64;
      Blueshift_Ppm   : I64;
      Rigid_Load_Dg   : I64;   --  rigid crew load in 0.1 g (never clamped)
      Felt_Field_Dg   : I64;   --  Felt_Field over 1.87 m in 0.1 g (never clamped)
      Profile         : Performance;
   end record;

   function Sound_Speed_M_S (Alt_M : I64) return I64
     with Post => Sound_Speed_M_S'Result in 295 .. 340;
   --  Own simple piecewise-linear sound-speed-versus-altitude rule (m/s).

   function Read_Telemetry (W : World; Slot : Slot_Index) return Telemetry;

   -- INV: Cockpit_Draw_List_Valid
   --  Build_Cockpit is a pure integer function that emits a bounded list of
   --  valid draw primitives (opcodes 1 .. 4, colour ids 0 .. Max_Color) with
   --  stroke-font labels, never mutating the world.
   procedure Build_Cockpit
     (W            : World;
      Slot         : Slot_Index;
      Throttle_Pct : I64;
      Spin_On      : Boolean;
      Event_Code   : I64;
      Event_Val    : I64;
      List         : out Draw_List);

end Ufo_Kern.Cockpit;
