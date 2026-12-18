with Ufo_Base.Ints; use Ufo_Base.Ints;
with Ufo_Base.Trig;
with Ufo_Kern.Attitude;
with Ufo_Kern.Sea;
with Ufo_Kern.Stroke_Font;
with Ufo_Kern.Metric;
with Ufo_Kern.Crew;

package body Ufo_Kern.Cockpit with SPARK_Mode is

   Empty_Op : constant Draw_Op := (0, 0, 0, 0, 0, 0, 0);

   --  Fixed-capacity string buffer so Build_Cockpit never uses the secondary stack.
   type Short_Text is record
      Len  : Natural range 0 .. 32 := 0;
      Data : String (1 .. 32) := [others => ' '];
   end record;

   procedure Put_Str (B : in out Short_Text; S : String) is
   begin
      for I in S'Range loop
         if B.Len < 32 then
            B.Len := B.Len + 1;
            B.Data (B.Len) := S (I);
         end if;
      end loop;
   end Put_Str;

   procedure Put_Int (B : in out Short_Text; V : I64;
                      Min_Digits : Positive := 1; Signed : Boolean := False) is
      Tmp : String (1 .. 16) := [others => '0'];
      Pos : Natural := Tmp'Last;
      A   : I64 := abs V;
      D   : Natural := 0;
   begin
      if A = 0 then
         Tmp (Pos) := '0';
         Pos := Pos - 1;
         D := 1;
      else
         while A > 0 and then Pos > 2 loop
            Tmp (Pos) := Character'Val (Character'Pos ('0') + Integer (A mod 10));
            A := A / 10;
            Pos := Pos - 1;
            D := D + 1;
         end loop;
      end if;
      while D < Min_Digits and then Pos > 2 loop
         Tmp (Pos) := '0';
         Pos := Pos - 1;
         D := D + 1;
      end loop;
      if V < 0 then
         Tmp (Pos) := '-';
         Pos := Pos - 1;
      elsif Signed then
         Tmp (Pos) := '+';
         Pos := Pos - 1;
      end if;
      Put_Str (B, Tmp (Pos + 1 .. Tmp'Last));
   end Put_Int;

   procedure Put_Dec1 (B : in out Short_Text; V : I64; Signed : Boolean := False) is
      A     : constant I64 := abs V;
      Whole : constant I64 := A / 10;
      Frac  : constant I64 := A mod 10;
   begin
      if V < 0 then
         Put_Str (B, "-");
      elsif Signed then
         Put_Str (B, "+");
      end if;
      Put_Int (B, Whole);
      Put_Str (B, ".");
      Put_Int (B, Frac);
   end Put_Dec1;

   procedure Put_Dec2 (B : in out Short_Text; V : I64) is
      A     : constant I64 := abs V;
      Whole : constant I64 := A / 100;
      Frac  : constant I64 := A mod 100;
   begin
      Put_Int (B, Whole);
      Put_Str (B, ".");
      Put_Int (B, Frac, Min_Digits => 2);
   end Put_Dec2;

   --  1 knot = 1852 m / 3600 s = 514_444.44 um/s = 8038.194 um/tick (at 64 Hz).
   function Um_Tick_To_Knots (V : I64) return I64 is
   begin
      return (abs V * 100 + 401_909) / 803_819;
   end Um_Tick_To_Knots;

   function Um_Tick_To_M_S (V : I64) return I64 is
   begin
      return V / 15_625;
   end Um_Tick_To_M_S;

   function Um_Tick_To_Dm_S (V : I64) return I64 is
   begin
      return (V * 10) / 15_625;
   end Um_Tick_To_Dm_S;

   function Atan_Octant_Deg10 (A, B : I64) return I64 is
      T : constant I64 := (A * 1_024) / B;
   begin
      return (T * (450 + (156 * (1_024 - T)) / 1_024) + 512) / 1_024;
   end Atan_Octant_Deg10;

   function Atan2_Deg10 (Y, X : I64) return I64 is
      AX  : constant I64 := abs X;
      AY  : constant I64 := abs Y;
      Ang : I64;
   begin
      if AX = 0 and then AY = 0 then
         return 0;
      end if;
      if AX >= AY then
         Ang := Atan_Octant_Deg10 (AY, AX);
      else
         Ang := 900 - Atan_Octant_Deg10 (AX, AY);
      end if;
      if X < 0 then
         Ang := 1_800 - Ang;
      end if;
      if Y < 0 then
         Ang := -Ang;
      end if;
      return Ang;
   end Atan2_Deg10;

   function Trig_Angle_From_Deg10 (Deg10 : I64) return I64 is
   begin
      return Floor_Div (Deg10 * Ufo_Base.Trig.Turn, 3_600);
   end Trig_Angle_From_Deg10;

   function Sin_Deg10 (Deg10 : I64) return I64 is
   begin
      return Ufo_Base.Trig.Sin (Trig_Angle_From_Deg10 (Deg10));
   end Sin_Deg10;

   function Cos_Deg10 (Deg10 : I64) return I64 is
   begin
      return Ufo_Base.Trig.Cos (Trig_Angle_From_Deg10 (Deg10));
   end Cos_Deg10;

   function Sound_Speed_M_S (Alt_M : I64) return I64 is
   begin
      if Alt_M <= 0 then
         return 340;
      elsif Alt_M >= 11_000 then
         return 295;
      else
         return 340 - (45 * Alt_M) / 11_000;
      end if;
   end Sound_Speed_M_S;

   function Hypot2 (A, B : I64) return I64 is
      SA : constant I64 := abs A;
      SB : constant I64 := abs B;
   begin
      if SA <= 2**30 and then SB <= 2**30 then
         return Isqrt (SA * SA + SB * SB);
      else
         return Isqrt ((SA / 64) * (SA / 64) + (SB / 64) * (SB / 64)) * 64;
      end if;
   end Hypot2;

   function Hypot3 (A, B, C : I64) return I64 is
      H : constant I64 := Hypot2 (A, B);
   begin
      return Hypot2 (H, C);
   end Hypot3;

   function Read_Telemetry (W : World; Slot : Slot_Index) return Telemetry is
      C     : Craft renames W.Slots (Slot).Ship;
      Unit  : constant I64 := Demand_Limit;  --  2**28
      Fwd   : constant Speed_Vec := Ufo_Kern.Attitude.To_World (C.Attitude, (Unit, 0, 0));
      Lft   : constant Speed_Vec := Ufo_Kern.Attitude.To_World (C.Attitude, (0, Unit, 0));
      Upv   : constant Speed_Vec := Ufo_Kern.Attitude.To_World (C.Attitude, (0, 0, Unit));
      Horiz : constant I64 := Hypot2 (Fwd.X, Fwd.Y);
      Pitch : constant I64 := Atan2_Deg10 (Fwd.Z, Horiz);
      Roll  : constant I64 := Atan2_Deg10 (Lft.Z, Upv.Z);
      Yaw0  : constant I64 := Atan2_Deg10 (-Fwd.Y, Fwd.X);
      Yaw   : constant I64 := (if Yaw0 < 0 then Yaw0 + 3_600 else Yaw0);

      GS_Um  : constant I64 := Hypot2 (C.Velocity.X, C.Velocity.Y);
      Air_X  : constant I64 := C.Velocity.X - W.Wind.X;
      Air_Y  : constant I64 := C.Velocity.Y - W.Wind.Y;
      Air_Z  : constant I64 := C.Velocity.Z - W.Wind.Z;
      Air_Um : constant I64 := Hypot3 (Air_X, Air_Y, Air_Z);
      Wnd_Um : constant I64 := Hypot2 (W.Wind.X, W.Wind.Y);

      Wnd_W0   : constant I64 := Atan2_Deg10 (-W.Wind.Y, W.Wind.X);
      Wnd_W    : constant I64 := (if Wnd_W0 < 0 then Wnd_W0 + 3_600 else Wnd_W0);
      Wnd_Rel0 : constant I64 := (Wnd_W - Yaw) mod 3_600;
      Wnd_Rel  : constant I64 := (if Wnd_Rel0 < 0 then Wnd_Rel0 + 3_600 else Wnd_Rel0) / 10;

      Baro_M : constant I64 := Floor_Div (C.Position.Z, 1_000_000);
      Sea_Um : constant I64 := Ufo_Kern.Sea.Height (W.Seed, C.Position.X, C.Position.Y, W.Tick);
      Rad_M  : constant I64 := Floor_Div (C.Position.Z - Sea_Um - C.Radius, 1_000_000);

      Sound_M_S : constant I64 := Sound_Speed_M_S (Baro_M);
      Air_M_S   : constant I64 := abs Um_Tick_To_M_S (Air_Um);
      Mach      : constant I64 := (Air_M_S * 100) / Sound_M_S;

      Q_Inv  : constant Quat := (W => C.Attitude.W, X => -C.Attitude.X,
                                 Y => -C.Attitude.Y, Z => -C.Attitude.Z);
      VX     : I64 := C.Velocity.X;
      VY     : I64 := C.Velocity.Y;
      VZ     : I64 := C.Velocity.Z;
      V_Crf  : Speed_Vec;
      Fpm_Ok : Boolean := False;
      Fpm_X  : I64 := 0;
      Fpm_Y  : I64 := 0;
   begin
      if abs VX > Demand_Limit or else abs VY > Demand_Limit or else abs VZ > Demand_Limit then
         VX := VX / 2;
         VY := VY / 2;
         VZ := VZ / 2;
      end if;
      V_Crf := Ufo_Kern.Attitude.To_World (Q_Inv, (VX, VY, VZ));
      if V_Crf.X > 10_000 then
         Fpm_Ok := True;
         Fpm_X  := Atan2_Deg10 (-V_Crf.Y, V_Crf.X);
         Fpm_Y  := Atan2_Deg10 (V_Crf.Z, V_Crf.X);
      end if;

      return (Pitch_Deg10     => Pitch,
              Roll_Deg10      => Roll,
              Yaw_Deg10       => Yaw,
              Ground_Speed_Kt => Um_Tick_To_Knots (GS_Um),
              Airspeed_Kt     => Um_Tick_To_Knots (Air_Um),
              Wind_Speed_Kt   => Um_Tick_To_Knots (Wnd_Um),
              Wind_Rel_Deg    => Wnd_Rel,
              Mach_100        => Mach,
              Baro_Alt_M      => Baro_M,
              Radar_Alt_M     => Rad_M,
              VSpeed_Dm_S     => Um_Tick_To_Dm_S (C.Velocity.Z),
              Fpm_Valid       => Fpm_Ok,
              Fpm_X_Deg10     => Fpm_X,
              Fpm_Y_Deg10     => Fpm_Y,
              Hull_Pct        => C.Hull,
              Mode            => C.Mode,
              Phase           => C.Phase,
              Transit         => C.Transit,
              Warp_On         => C.Warp_On,
              Bubble_R        => C.Bubble_R,
              Bubble_S        => C.Bubble_S,
              Warp_T          => C.Warp_T,
              K_Ppm           => Ufo_Kern.Metric.Field_K_Ppm (C.Warp_T, C.Warp_On),
              G00_Ppm         => Ufo_Kern.Metric.Metric_G00_Ppm (Ufo_Kern.Metric.Field_K_Ppm (C.Warp_T, C.Warp_On)),
              G11_Ppm         => Ufo_Kern.Metric.Metric_G11_Ppm (Ufo_Kern.Metric.Field_K_Ppm (C.Warp_T, C.Warp_On)),
              Clock_Ratio_Ppm => Ufo_Kern.Metric.Clock_Ratio_Ppm (Ufo_Kern.Metric.Field_K_Ppm (C.Warp_T, C.Warp_On)),
              Clock_Lag_Ms    => C.Clock_Lag / 64_000,
              Eff_Mass_Kg     => Ufo_Kern.Metric.Effective_Mass_Kg (Ufo_Kern.Metric.Field_K_Ppm (C.Warp_T, C.Warp_On)),
              Refractive_Ppm  => Ufo_Kern.Metric.Refractive_Index_Ppm (Ufo_Kern.Metric.Field_K_Ppm (C.Warp_T, C.Warp_On)),
              Warp_W_Mc       => Ufo_Kern.Metric.Apparent_W_Mc (C.Warp_T, C.Warp_On),
              Energy_Rate_S   => Ufo_Kern.Metric.Energy_Rate_Per_Sec
                                   (Ufo_Kern.Metric.Apparent_W_Mc (C.Warp_T, C.Warp_On),
                                    C.Bubble_R, C.Bubble_S, C.Hardening),
              Stability_Pm    => Ufo_Kern.Metric.Stability_Margin (C.Bubble_R, C.Bubble_S, C.Warp_T, C.Warp_On),
              Reactor_Pct     => (C.Reactor * 100) / Ufo_Kern.Metric.Reactor_Max,
              Hardening       => C.Hardening,
              Hull_Heat       => C.Hull_Heat,
              Blueshift_Ppm   => Ufo_Kern.Metric.Blueshift_Ppm (Ufo_Kern.Metric.Apparent_W_Mc (C.Warp_T, C.Warp_On)),
              Rigid_Load_Dg   => (Ufo_Kern.Crew.Load (C).Magnitude * 10) / Ufo_Kern.Crew.G,
              Felt_Field_Dg   => (Ufo_Kern.Crew.Load (C).Felt_Field * 10) / Ufo_Kern.Crew.G,
              Profile         => C.Profile);
   end Read_Telemetry;

   procedure Push (List : in out Draw_List; Op : Draw_Op) is
   begin
      if List.Count < Max_Draw_Ops then
         List.Count := List.Count + 1;
         List.Ops (List.Count) := Op;
      end if;
   end Push;

   procedure Rect (List : in out Draw_List; X, Y, W, H, Col : I64; Filled : Boolean) is
   begin
      Push (List, (Op_Rect, X, Y, W, H, Col, (if Filled then 1 else 0)));
   end Rect;

   procedure Line (List : in out Draw_List; X1, Y1, X2, Y2, Col : I64; Width : I64 := 1) is
   begin
      Push (List, (Op_Line, X1, Y1, X2, Y2, Col, Width));
   end Line;

   procedure Arc (List : in out Draw_List; CX, CY, R, S_Deg10, E_Deg10, Col : I64) is
   begin
      Push (List, (Op_Arc, CX, CY, R, S_Deg10, E_Deg10, Col));
   end Arc;

   procedure Circle (List : in out Draw_List; CX, CY, R, Col : I64;
                     Filled : Boolean := False; Width : I64 := 1) is
   begin
      Push (List, (Op_Circle, CX, CY, R, Col, (if Filled then 1 else 0), Width));
   end Circle;

   procedure Text (List : in out Draw_List; X, Y : I64; S : String;
                   Scale : I64; Col : I64; Width : I64 := 1) is
      Cur_X : I64 := X;
      Step  : constant I64 := (Ufo_Kern.Stroke_Font.Cell_W + 2) * Scale;
   begin
      for I in S'Range loop
         declare
            G : constant Ufo_Kern.Stroke_Font.Glyph := Ufo_Kern.Stroke_Font.Glyph_Of (S (I));
         begin
            for K in 1 .. G.Count loop
               declare
                  Seg : Ufo_Kern.Stroke_Font.Segment renames G.Segs (K);
               begin
                  Line (List,
                        Cur_X + I64 (Seg.X1) * Scale,
                        Y + I64 (Seg.Y1) * Scale,
                        Cur_X + I64 (Seg.X2) * Scale,
                        Y + I64 (Seg.Y2) * Scale,
                        Col, Width);
               end;
            end loop;
         end;
         Cur_X := Cur_X + Step;
      end loop;
   end Text;

   procedure Draw_Dial (List : in out Draw_List; CX, CY, R : I64;
                        Label : String; Val_Buf : Short_Text;
                        Needle_Deg10 : I64; Col : I64) is
      NX : constant I64 := CX + Floor_Div (Cos_Deg10 (Needle_Deg10 - 900) * (R - 8), Q_One);
      NY : constant I64 := CY + Floor_Div (Sin_Deg10 (Needle_Deg10 - 900) * (R - 8), Q_One);
   begin
      Circle (List, CX, CY, R, Col_Border, False, 2);
      Arc (List, CX, CY, R - 3, 0, 3_600, Col_Hud_Dim);
      Line (List, CX, CY - R, CX, CY - R + 6, Col_Hud, 1);
      Line (List, CX + R, CY, CX + R - 6, CY, Col_Hud_Dim, 1);
      Line (List, CX, CY + R, CX, CY + R - 6, Col_Hud_Dim, 1);
      Line (List, CX - R, CY, CX - R + 6, CY, Col_Hud_Dim, 1);
      Line (List, CX, CY, NX, NY, Col, 2);
      Circle (List, CX, CY, 3, Col, True, 1);
      Text (List, CX - I64 (Label'Length) * 6, CY - R - 18, Label, 2, Col_Muted, 1);
      Text (List, CX - I64 (Val_Buf.Len) * 6, CY + R + 8,
            Val_Buf.Data (1 .. Val_Buf.Len), 2, Col_Text, 1);
   end Draw_Dial;

   procedure Draw_Frame (List : in out Draw_List) is
   begin
      Rect (List, 0, 0, Canvas_W, 42, Col_Frame, True);
      Rect (List, 0, 42, 110, 426, Col_Frame, True);
      Rect (List, 1_170, 42, 110, 426, Col_Frame, True);
      Rect (List, 0, 468, Canvas_W, Canvas_H - 468, Col_Frame, True);
      Rect (List, 110, 42, 1_060, 426, Col_Border, False);
      Line (List, 0, 0, 110, 42, Col_Border, 2);
      Line (List, Canvas_W, 0, 1_170, 42, Col_Border, 2);
      Line (List, 0, 468, 110, 468, Col_Border, 2);
      Line (List, Canvas_W, 468, 1_170, 468, Col_Border, 2);
      Line (List, 116, 48, 148, 48, Col_Hud_Dim, 2);
      Line (List, 116, 48, 116, 80, Col_Hud_Dim, 2);
      Line (List, 1_164, 48, 1_132, 48, Col_Hud_Dim, 2);
      Line (List, 1_164, 48, 1_164, 80, Col_Hud_Dim, 2);
      Line (List, 116, 462, 148, 462, Col_Hud_Dim, 2);
      Line (List, 116, 462, 116, 430, Col_Hud_Dim, 2);
      Line (List, 1_164, 462, 1_132, 462, Col_Hud_Dim, 2);
      Line (List, 1_164, 462, 1_164, 430, Col_Hud_Dim, 2);
   end Draw_Frame;

   procedure Draw_Hud (List : in out Draw_List; T : Telemetry) is
      CX      : constant I64 := 640;
      CY      : constant I64 := 255;
      Hdg_Deg : constant I64 := T.Yaw_Deg10 / 10;
      Sin_R   : constant I64 := Sin_Deg10 (-T.Roll_Deg10);
      Cos_R   : constant I64 := Cos_Deg10 (-T.Roll_Deg10);
      B       : Short_Text;
   begin
      --  Heading tape (X: 440..840, Y: 52..84), 4 px per degree.
      Rect (List, 440, 52, 400, 32, Col_Panel_Bg, True);
      Line (List, 440, 84, 840, 84, Col_Hud, 1);
      for Off in -45 .. 45 loop
         declare
            Deg : constant I64 := ((Hdg_Deg + I64 (Off)) mod 360 + 360) mod 360;
            X   : constant I64 := CX + I64 (Off) * 4;
         begin
            if Deg mod 10 = 0 then
               Line (List, X, 74, X, 84, Col_Hud, 1);
               if Deg = 0 then
                  Text (List, X - 4, 57, "N", 2, Col_Accent, 1);
               elsif Deg = 90 then
                  Text (List, X - 4, 57, "E", 2, Col_Accent, 1);
               elsif Deg = 180 then
                  Text (List, X - 4, 57, "S", 2, Col_Accent, 1);
               elsif Deg = 270 then
                  Text (List, X - 4, 57, "W", 2, Col_Accent, 1);
               elsif Deg mod 30 = 0 then
                  B.Len := 0;
                  Put_Int (B, Deg / 10, Min_Digits => 2);
                  Text (List, X - 10, 58, B.Data (1 .. B.Len), 2, Col_Hud_Dim, 1);
               end if;
            elsif Deg mod 5 = 0 then
               Line (List, X, 79, X, 84, Col_Hud_Dim, 1);
            end if;
         end;
      end loop;
      Rect (List, CX - 32, 86, 64, 20, Col_Panel_Bg, True);
      Rect (List, CX - 32, 86, 64, 20, Col_Hud, False);
      B.Len := 0;
      Put_Int (B, Hdg_Deg, Min_Digits => 3);
      Text (List, CX - 18, 90, B.Data (1 .. B.Len), 2, Col_Text, 1);

      --  Artificial horizon and pitch ladder (-30 .. +30 deg every 10 deg).
      for Step in -3 .. 3 loop
         declare
            Mark_Deg10 : constant I64 := I64 (Step) * 100;
            Dy_Local   : constant I64 := ((T.Pitch_Deg10 - Mark_Deg10) * 4) / 10;
            Half_W     : constant I64 := (if Step = 0 then 120 else 56);
            Gap        : constant I64 := 22;
            Col        : constant I64 := (if Step = 0 then Col_Hud else Col_Hud_Dim);
            W          : constant I64 := (if Step = 0 then 2 else 1);
         begin
            if abs Dy_Local <= 135 then
               declare
                  LX1 : constant I64 := CX + Floor_Div ((-Half_W) * Cos_R - Dy_Local * Sin_R, Q_One);
                  LY1 : constant I64 := CY + Floor_Div ((-Half_W) * Sin_R + Dy_Local * Cos_R, Q_One);
                  LX2 : constant I64 := CX + Floor_Div ((-Gap) * Cos_R - Dy_Local * Sin_R, Q_One);
                  LY2 : constant I64 := CY + Floor_Div ((-Gap) * Sin_R + Dy_Local * Cos_R, Q_One);
                  RX1 : constant I64 := CX + Floor_Div (Gap * Cos_R - Dy_Local * Sin_R, Q_One);
                  RY1 : constant I64 := CY + Floor_Div (Gap * Sin_R + Dy_Local * Cos_R, Q_One);
                  RX2 : constant I64 := CX + Floor_Div (Half_W * Cos_R - Dy_Local * Sin_R, Q_One);
                  RY2 : constant I64 := CY + Floor_Div (Half_W * Sin_R + Dy_Local * Cos_R, Q_One);
               begin
                  Line (List, LX1, LY1, LX2, LY2, Col, W);
                  Line (List, RX1, RY1, RX2, RY2, Col, W);
                  if Step /= 0 and then abs (RX2 - CX) < 220 and then RY2 > 105 and then RY2 < 430 then
                     B.Len := 0;
                     Put_Int (B, I64 (Step) * 10, Signed => True);
                     Text (List, RX2 + 6, RY2 - 5, B.Data (1 .. B.Len), 2, Col_Hud_Dim, 1);
                  end if;
               end;
            end if;
         end;
      end loop;

      --  Fixed nose cross (boresight) at (CX, CY).
      Line (List, CX - 18, CY, CX - 6, CY, Col_Accent, 2);
      Line (List, CX + 6, CY, CX + 18, CY, Col_Accent, 2);
      Line (List, CX, CY - 10, CX, CY - 4, Col_Accent, 2);
      Line (List, CX, CY + 4, CX, CY + 10, Col_Accent, 2);
      Circle (List, CX, CY, 2, Col_Accent, True, 1);

      --  Flight-path marker.
      if T.Fpm_Valid then
         declare
            FX : constant I64 := CX + (T.Fpm_X_Deg10 * 5) / 10;
            FY : constant I64 := CY - (T.Fpm_Y_Deg10 * 5) / 10;
         begin
            if FX >= 160 and then FX <= 1_120 and then FY >= 100 and then FY <= 440 then
               Circle (List, FX, FY, 8, Col_Ok, False, 2);
               Line (List, FX - 18, FY, FX - 8, FY, Col_Ok, 2);
               Line (List, FX + 8, FY, FX + 18, FY, Col_Ok, 2);
               Line (List, FX, FY - 8, FX, FY - 15, Col_Ok, 2);
            else
               Text (List, CX - 36, 444, "FPM OFF", 2, Col_Warn, 1);
            end if;
         end;
      end if;

      --  Compact left & right HUD reference strips.
      Rect (List, 128, 224, 118, 62, Col_Panel_Bg, True);
      Rect (List, 128, 224, 118, 62, Col_Hud_Dim, False);
      B.Len := 0; Put_Str (B, "IAS "); Put_Int (B, T.Airspeed_Kt, Min_Digits => 3);
      Text (List, 136, 232, B.Data (1 .. B.Len), 2, Col_Hud, 1);
      B.Len := 0; Put_Str (B, "GS  "); Put_Int (B, T.Ground_Speed_Kt, Min_Digits => 3);
      Text (List, 136, 252, B.Data (1 .. B.Len), 2, Col_Text, 1);
      B.Len := 0; Put_Str (B, "M "); Put_Dec2 (B, T.Mach_100);
      Text (List, 136, 270, B.Data (1 .. B.Len), 2, Col_Accent, 1);

      Rect (List, 1_034, 224, 118, 62, Col_Panel_Bg, True);
      Rect (List, 1_034, 224, 118, 62, Col_Hud_Dim, False);
      B.Len := 0; Put_Str (B, "RAD "); Put_Int (B, T.Radar_Alt_M);
      Text (List, 1_042, 232, B.Data (1 .. B.Len), 2, Col_Hud, 1);
      B.Len := 0; Put_Str (B, "BAR "); Put_Int (B, T.Baro_Alt_M);
      Text (List, 1_042, 252, B.Data (1 .. B.Len), 2, Col_Text, 1);
      B.Len := 0; Put_Str (B, "VS "); Put_Dec1 (B, T.VSpeed_Dm_S, Signed => True);
      Text (List, 1_042, 270, B.Data (1 .. B.Len), 2, Col_Accent, 1);
   end Draw_Hud;

   procedure Put_Event_Label (B : in out Short_Text; Code : I64; Val : I64) is
   begin
      case Code is
         when Evt_Hold_Station     => Put_Str (B, "HOLD STATION");
         when Evt_Auto_On          => Put_Str (B, "AUTO ENGAGED");
         when Evt_Auto_Off         => Put_Str (B, "MANUAL CONTROL");
         when Evt_Flight_Test_On   => Put_Str (B, "FLIGHT TEST ACTIVE");
         when Evt_Flight_Test_Off  => Put_Str (B, "FLIGHT TEST STOPPED");
         when Evt_Surface_Contact  =>
            Put_Str (B, "SEA CONTACT -");
            Put_Int (B, Val);
            Put_Str (B, "%");
         when Evt_Top_Contact      => Put_Str (B, "SECTOR TOP CONTACT");
         when Evt_Destroyed        => Put_Str (B, "CRAFT DESTROYED");
         when Evt_Computer_Control => Put_Str (B, "COMPUTER HAS CONTROL");
         when Evt_No_Destination   => Put_Str (B, "NO DESTINATION SET");
         when Evt_Destination_Set  => Put_Str (B, "DESTINATION SET");
         when Evt_Spin_On          => Put_Str (B, "AXIAL SPIN ON");
         when Evt_Spin_Off         => Put_Str (B, "AXIAL SPIN OFF");
         when Evt_Paused           => Put_Str (B, "PAUSED");
         when Evt_Warp_On          => Put_Str (B, "WARP FIELD ON");
         when Evt_Warp_Off         => Put_Str (B, "WARP FIELD OFF");
         when Evt_Mode_Changed     => Put_Str (B, "TRANSIT MODE SET");
         when Evt_Interlock        => Put_Str (B, "INTERLOCK REFUSED");
         when Evt_Bubble_Collapse  =>
            Put_Str (B, "BUBBLE COLLAPSE -");
            Put_Int (B, Val);
            Put_Str (B, "%");
         when Evt_Heat_Damage      =>
            Put_Str (B, "HEAT DAMAGE -");
            Put_Int (B, Val);
            Put_Str (B, "%");
         when Evt_Hardening        =>
            Put_Str (B, "HARDENING LVL ");
            Put_Int (B, Val);
         when Evt_Profile          => Put_Str (B, "PROFILE CHANGED");
         when Evt_Recorder_Full    => Put_Str (B, "TEST ENDED: REC FULL");
         when others               => Put_Str (B, "NOMINAL");
      end case;
   end Put_Event_Label;

   procedure Put_Mode_Label (B : in out Short_Text; M : Flight_Mode; P : Auto_Phase) is
   begin
      case M is
         when Manual      => Put_Str (B, "MANUAL");
         when Flight_Test => Put_Str (B, "FLIGHT TEST");
         when Auto =>
            case P is
               when Idle     => Put_Str (B, "AUTO: IDLE");
               when Cruise   => Put_Str (B, "AUTO: CRUISE");
               when Approach => Put_Str (B, "AUTO: APPROACH");
               when Arrived  => Put_Str (B, "AUTO: ARRIVED");
               when Landing  => Put_Str (B, "AUTO: LANDING");
               when Landed   => Put_Str (B, "AUTO: LANDED");
            end case;
      end case;
   end Put_Mode_Label;


   procedure Put_Transit_Short (B : in out Short_Text; M : Transit_Mode) is
   begin
      case M is
         when Hover_Hold         => Put_Str (B, "HOVER");
         when Atmospheric_Cruise => Put_Str (B, "ATM");
         when Low_Dash           => Put_Str (B, "DASH");
         when Orbital            => Put_Str (B, "ORBIT");
         when Interstellar_Warp  => Put_Str (B, "WARP");
      end case;
   end Put_Transit_Short;

   --  Integer log10-like bar fill in 0 .. Max_W for W_Mc in 0 .. 10_000 (0.001c .. 10c).
   function Log_W_Bar (W_Mc : I64; Max_W : I64) return I64 is
   begin
      if W_Mc <= 0 then
         return 0;
      elsif W_Mc < 10 then
         return (W_Mc * Max_W) / 40;
      elsif W_Mc < 100 then
         return Max_W / 4 + ((W_Mc - 10) * Max_W) / 360;
      elsif W_Mc < 1_000 then
         return Max_W / 2 + ((W_Mc - 100) * Max_W) / 3_600;
      else
         return (3 * Max_W) / 4 + ((W_Mc - 1_000) * Max_W) / 36_000;
      end if;
   end Log_W_Bar;

   procedure Draw_Bar (List : in out Draw_List; X, Y, W, H, Fill, Col : I64) is
      F : constant I64 := (if Fill < 0 then 0 elsif Fill > W then W else Fill);
   begin
      Rect (List, X, Y, W, H, Col_Border, False);
      if F > 0 then
         Rect (List, X + 1, Y + 1, (if F > 2 then F - 2 else 1), H - 2, Col, True);
      end if;
   end Draw_Bar;

   procedure Draw_Warp_Panels (List : in out Draw_List; T : Telemetry) is
      B : Short_Text;
      Stb_Col : constant I64 :=
        (if T.Stability_Pm < 200 then Col_Alert
         elsif T.Stability_Pm < 350 then Col_Warn
         else Col_Ok);
      Pwr_Fill : constant I64 :=
        (if T.Energy_Rate_S <= 0 then 0
         elsif T.Energy_Rate_S >= 10_000_000 then 120
         else (T.Energy_Rate_S * 120) / 10_000_000);
      Stb_Clamped : constant I64 :=
        (if T.Stability_Pm < 0 then 0 elsif T.Stability_Pm > 1_000 then 1_000 else T.Stability_Pm);
   begin
      --  LEFT UPPER PANEL: Metric & Warp Bars (X: 124..416, Y: 52..216)
      Rect (List, 124, 52, 292, 164, Col_Panel_Bg, True);
      Rect (List, 124, 52, 292, 164, (if T.Warp_On then Col_Hud else Col_Border), False);
      Text (List, 134, 60, "WARP", 2, Col_Hud, 1);
      Text (List, 194, 60, (if T.Warp_On then "ON" else "OFF"), 2,
            (if T.Warp_On then Col_Ok else Col_Muted), 1);
      B.Len := 0; Put_Transit_Short (B, T.Transit);
      Text (List, 248, 60, B.Data (1 .. B.Len), 2, Col_Accent, 1);

      --  7 metric bars: K, G00, G11, CLK, N, PWR, STB (20 px row pitch)
      Text (List, 134, 80, "K", 1, Col_Muted, 1);
      Draw_Bar (List, 168, 79, 120, 10, ((T.K_Ppm - 1_000_000) * 120) / 1_000_000, Col_Hud);
      B.Len := 0; Put_Dec2 (B, T.K_Ppm / 10_000);
      Text (List, 296, 80, B.Data (1 .. B.Len), 1, Col_Text, 1);

      Text (List, 134, 98, "G00", 1, Col_Muted, 1);
      Draw_Bar (List, 168, 97, 120, 10, (T.G00_Ppm * 120) / 1_000_000, Col_Accent);
      B.Len := 0; Put_Dec2 (B, T.G00_Ppm / 10_000);
      Text (List, 296, 98, B.Data (1 .. B.Len), 1, Col_Text, 1);

      Text (List, 134, 116, "G11", 1, Col_Muted, 1);
      Draw_Bar (List, 168, 115, 120, 10, (T.G11_Ppm * 60) / 1_000_000, Col_Hud);
      B.Len := 0; Put_Dec2 (B, T.G11_Ppm / 10_000);
      Text (List, 296, 116, B.Data (1 .. B.Len), 1, Col_Text, 1);

      Text (List, 134, 134, "CLK", 1, Col_Muted, 1);
      Draw_Bar (List, 168, 133, 120, 10, (T.Clock_Ratio_Ppm * 120) / 1_000_000, Col_Ok);
      B.Len := 0; Put_Dec2 (B, T.Clock_Ratio_Ppm / 10_000);
      Put_Str (B, " -"); Put_Int (B, T.Clock_Lag_Ms); Put_Str (B, "MS");
      Text (List, 296, 134, B.Data (1 .. B.Len), 1, Col_Text, 1);

      Text (List, 134, 152, "N", 1, Col_Muted, 1);
      Draw_Bar (List, 168, 151, 120, 10, ((T.Refractive_Ppm - 1_000_000) * 120) / 1_000_000, Col_Sky_Ref);
      B.Len := 0; Put_Dec2 (B, T.Refractive_Ppm / 10_000);
      Text (List, 296, 152, B.Data (1 .. B.Len), 1, Col_Text, 1);

      Text (List, 134, 170, "PWR", 1, Col_Muted, 1);
      Draw_Bar (List, 168, 169, 120, 10, Pwr_Fill, Col_Warn);
      B.Len := 0; Put_Int (B, T.Energy_Rate_S / 1_000); Put_Str (B, "K/S");
      Text (List, 296, 170, B.Data (1 .. B.Len), 1, Col_Text, 1);

      Text (List, 134, 188, "STB", 1, Col_Muted, 1);
      Draw_Bar (List, 168, 187, 120, 10, (Stb_Clamped * 120) / 1_000, Stb_Col);
      B.Len := 0; Put_Int (B, T.Stability_Pm);
      Text (List, 296, 188, B.Data (1 .. B.Len), 1, Stb_Col, 1);

      --  RIGHT UPPER PANEL: Bubble, W (log), Reactor, Hardening & Crew Load (X: 864..1156, Y: 52..216)
      Rect (List, 864, 52, 292, 164, Col_Panel_Bg, True);
      Rect (List, 864, 52, 292, 164, (if T.Warp_On then Col_Hud else Col_Border), False);
      Text (List, 874, 60, "BUBBLE", 2, Col_Hud, 1);
      B.Len := 0;
      case T.Profile is
         when Standard_Profile => Put_Str (B, "STD");
         when Test_Profile     => Put_Str (B, "TEST");
         when Witness_Extreme  => Put_Str (B, "EXTREME");
      end case;
      Text (List, 1_056, 60, B.Data (1 .. B.Len), 2,
            (if T.Profile = Witness_Extreme then Col_Warn else Col_Muted), 1);

      B.Len := 0;
      Put_Str (B, "R "); Put_Dec1 (B, T.Bubble_R); Put_Str (B, "M S ");
      Put_Dec2 (B, T.Bubble_S); Put_Str (B, "M T "); Put_Int (B, T.Warp_T);
      Text (List, 874, 82, B.Data (1 .. B.Len), 1, Col_Text, 1);

      --  Apparent speed factor W on a logarithmic scale (0.001c .. 10c)
      Text (List, 874, 100, "W LOG", 1, Col_Muted, 1);
      Draw_Bar (List, 922, 99, 130, 10, Log_W_Bar (T.Warp_W_Mc, 130), Col_Hud);
      B.Len := 0; Put_Dec2 (B, T.Warp_W_Mc / 10); Put_Str (B, "C");
      Text (List, 1_060, 100, B.Data (1 .. B.Len), 1, Col_Hud, 1);

      --  Reactor bar + Hardening & Heat
      Text (List, 874, 118, "REACT", 1, Col_Muted, 1);
      Draw_Bar (List, 922, 117, 130, 10, (T.Reactor_Pct * 130) / 100,
                (if T.Reactor_Pct < 20 then Col_Alert else Col_Ok));
      B.Len := 0; Put_Int (B, T.Reactor_Pct); Put_Str (B, "%");
      Text (List, 1_060, 118, B.Data (1 .. B.Len), 1, Col_Text, 1);

      B.Len := 0;
      Put_Str (B, "HARD "); Put_Int (B, T.Hardening);
      Put_Str (B, " HEAT "); Put_Int (B, T.Hull_Heat / 1_000);
      Put_Str (B, "K MASS "); Put_Int (B, T.Eff_Mass_Kg);
      Text (List, 874, 138, B.Data (1 .. B.Len), 1,
            (if T.Hull_Heat > Ufo_Kern.Metric.Heat_Tolerance (T.Hardening) then Col_Alert else Col_Text), 1);

      --  Blueshift glow indicator
      Text (List, 874, 156, "BLUE", 1, Col_Muted, 1);
      Draw_Bar (List, 922, 155, 130, 10, (T.Blueshift_Ppm * 130) / 1_000_000, Col_Sky_Ref);
      B.Len := 0; Put_Int (B, T.Blueshift_Ppm / 10_000); Put_Str (B, "%");
      Text (List, 1_060, 156, B.Data (1 .. B.Len), 1, Col_Sky_Ref, 1);

      --  Crew load: rigid load unchanged + Felt_Field tidal difference over 1.87 m (never clamped)
      B.Len := 0;
      Put_Str (B, "RIGID "); Put_Dec1 (B, T.Rigid_Load_Dg); Put_Str (B, "G  FIELD ");
      Put_Dec1 (B, T.Felt_Field_Dg); Put_Str (B, "G");
      Text (List, 874, 178, B.Data (1 .. B.Len), 1,
            (if T.Rigid_Load_Dg > 90 then Col_Warn else Col_Text), 1);
      Text (List, 874, 196, "G:WARP  V:MODE", 1, Col_Muted, 1);
   end Draw_Warp_Panels;

   procedure Build_Cockpit
     (W            : World;
      Slot         : Slot_Index;
      Throttle_Pct : I64;
      Spin_On      : Boolean;
      Event_Code   : I64;
      Event_Val    : I64;
      List         : out Draw_List)
   is
      T        : constant Telemetry := Read_Telemetry (W, Slot);
      Thr_Show : constant I64 :=
        (if Throttle_Pct < 0 then 0 elsif Throttle_Pct > 100 then 100 else Throttle_Pct);
      B        : Short_Text;
   begin
      List := (Count => 0, Ops => [others => Empty_Op]);

      Draw_Frame (List);
      Draw_Hud (List, T);
      Draw_Warp_Panels (List, T);

      --  MODULE 1: Speed & Wind
      Rect (List, 24, 478, 272, 232, Col_Panel_Bg, True);
      Rect (List, 24, 478, 272, 232, Col_Border, False);
      Text (List, 36, 488, "SPEED AND WIND", 2, Col_Hud, 1);

      declare
         SCX : constant I64 := 106;
         SCY : constant I64 := 586;
         IAS_Sweep : constant I64 := (if T.Airspeed_Kt > 600 then 2_700 else (T.Airspeed_Kt * 2_700) / 600);
         GS_Sweep  : constant I64 := (if T.Ground_Speed_Kt > 600 then 2_700 else (T.Ground_Speed_Kt * 2_700) / 600);
      begin
         Arc (List, SCX, SCY, 64, 1_350, 4_050, Col_Border);
         Arc (List, SCX, SCY, 52, 1_350, 4_050, Col_Border);
         if IAS_Sweep > 0 then
            Arc (List, SCX, SCY, 64, 1_350, 1_350 + IAS_Sweep, Col_Hud);
         end if;
         if GS_Sweep > 0 then
            Arc (List, SCX, SCY, 52, 1_350, 1_350 + GS_Sweep, Col_Ok);
         end if;
         B.Len := 0; Put_Int (B, T.Ground_Speed_Kt, Min_Digits => 3);
         Text (List, SCX - 24, SCY - 14, B.Data (1 .. B.Len), 2, Col_Ok, 1);
         Text (List, SCX - 18, SCY + 4, "KT", 2, Col_Muted, 1);
      end;

      declare
         WCX : constant I64 := 234;
         WCY : constant I64 := 566;
         WR  : constant I64 := 36;
         WA  : constant I64 := T.Wind_Rel_Deg * 10 - 900;
         WX1 : constant I64 := WCX - Floor_Div (Cos_Deg10 (WA) * (WR - 10), Q_One);
         WY1 : constant I64 := WCY - Floor_Div (Sin_Deg10 (WA) * (WR - 10), Q_One);
         WX2 : constant I64 := WCX + Floor_Div (Cos_Deg10 (WA) * (WR - 8), Q_One);
         WY2 : constant I64 := WCY + Floor_Div (Sin_Deg10 (WA) * (WR - 8), Q_One);
      begin
         Circle (List, WCX, WCY, WR, Col_Border, False, 1);
         Line (List, WX1, WY1, WX2, WY2, Col_Accent, 2);
         Circle (List, WX2, WY2, 3, Col_Accent, True, 1);
         Text (List, WCX - 24, WCY - WR - 16, "WIND", 2, Col_Muted, 1);
         B.Len := 0; Put_Int (B, T.Wind_Speed_Kt, Min_Digits => 3); Put_Str (B, "KT");
         Text (List, WCX - 30, WCY + WR + 8, B.Data (1 .. B.Len), 2, Col_Accent, 1);
      end;

      B.Len := 0;
      Put_Str (B, "GS "); Put_Int (B, T.Ground_Speed_Kt, Min_Digits => 3);
      Put_Str (B, "  IAS "); Put_Int (B, T.Airspeed_Kt, Min_Digits => 3);
      Text (List, 36, 668, B.Data (1 .. B.Len), 2, Col_Text, 1);
      B.Len := 0; Put_Str (B, "MACH "); Put_Dec2 (B, T.Mach_100);
      Text (List, 36, 688, B.Data (1 .. B.Len), 2, Col_Hud, 1);

      --  MODULE 2: Three-Axis Rotation Angle Display
      Rect (List, 306, 478, 328, 232, Col_Panel_Bg, True);
      Rect (List, 306, 478, 328, 232, Col_Border, False);
      Text (List, 318, 488, "ROTATION ANGLES", 2, Col_Hud, 1);

      B.Len := 0; Put_Int (B, T.Pitch_Deg10 / 10, Signed => True);
      Draw_Dial (List, 364, 584, 38, "PITCH", B, T.Pitch_Deg10, Col_Hud);
      B.Len := 0; Put_Int (B, T.Roll_Deg10 / 10, Signed => True);
      Draw_Dial (List, 470, 584, 38, "ROLL", B, T.Roll_Deg10, Col_Accent);
      B.Len := 0; Put_Int (B, T.Yaw_Deg10 / 10, Min_Digits => 3);
      Draw_Dial (List, 576, 584, 38, "YAW", B, T.Yaw_Deg10, Col_Ok);

      Rect (List, 318, 672, 304, 26, (if Spin_On then Col_Accent else Col_Border), False);
      Text (List, 330, 679,
            (if Spin_On then "AXIAL SPIN: ON (X)" else "AXIAL SPIN: OFF (X)"),
            2, (if Spin_On then Col_Accent else Col_Muted), 1);

      --  MODULE 3: Throttle Bar, Hull State, Flight Mode & Event Line
      Rect (List, 644, 478, 300, 232, Col_Panel_Bg, True);
      Rect (List, 644, 478, 300, 232, Col_Border, False);
      Text (List, 656, 488, "CRAFT AND MODE", 2, Col_Hud, 1);

      Rect (List, 660, 514, 28, 120, Col_Border, False);
      declare
         Fill_H : constant I64 := (Thr_Show * 116) / 100;
      begin
         if Fill_H > 0 then
            Rect (List, 662, 632 - Fill_H, 24, Fill_H, Col_Hud, True);
         end if;
      end;
      Text (List, 654, 642, "THR", 2, Col_Muted, 1);
      B.Len := 0; Put_Int (B, Thr_Show); Put_Str (B, "%");
      Text (List, 654, 658, B.Data (1 .. B.Len), 2, Col_Text, 1);

      declare
         Hull_Col : constant I64 :=
           (if T.Hull_Pct = 0 then Col_Alert
            elsif T.Hull_Pct < 30 then Col_Alert
            elsif T.Hull_Pct < 65 then Col_Warn
            else Col_Ok);
         Hull_Sweep : constant I64 := (I64 (T.Hull_Pct) * 3_600) / 100;
      begin
         Circle (List, 746, 558, 36, Col_Border, False, 2);
         if Hull_Sweep > 0 then
            Arc (List, 746, 558, 36, -900, -900 + Hull_Sweep, Hull_Col);
         end if;
         Text (List, 722, 546, "HULL", 2, Col_Muted, 1);
         B.Len := 0; Put_Int (B, I64 (T.Hull_Pct)); Put_Str (B, "%");
         Text (List, 722, 562, B.Data (1 .. B.Len), 2, Hull_Col, 1);
      end;

      B.Len := 0; Put_Mode_Label (B, T.Mode, T.Phase);
      Text (List, 796, 526, B.Data (1 .. B.Len), 2,
            (if T.Mode = Manual then Col_Ok else Col_Accent), 1);
      B.Len := 0; Put_Str (B, "TICK "); Put_Int (B, W.Tick);
      Text (List, 796, 552, B.Data (1 .. B.Len), 2, Col_Muted, 1);
      if T.Hull_Pct = 0 then
         Text (List, 796, 578, "DESTROYED", 2, Col_Alert, 1);
      end if;

      declare
         Ev_Col : constant I64 :=
           (if Event_Code = Evt_Destroyed or else Event_Code = Evt_Surface_Contact then Col_Alert
            elsif Event_Code = Evt_Computer_Control or else Event_Code = Evt_No_Destination then Col_Warn
            elsif Event_Code = Evt_None then Col_Hud_Dim
            else Col_Accent);
      begin
         Rect (List, 656, 676, 276, 24, Ev_Col, False);
         B.Len := 0; Put_Event_Label (B, Event_Code, Event_Val);
         Text (List, 664, 682, B.Data (1 .. B.Len), 2, Ev_Col, 1);
      end;

      --  MODULE 4: Radar & Barometric Altitude Tape + Vertical Speed
      Rect (List, 954, 478, 302, 232, Col_Panel_Bg, True);
      Rect (List, 954, 478, 302, 232, Col_Border, False);
      Text (List, 966, 488, "ALTITUDE AND VS", 2, Col_Hud, 1);

      Rect (List, 968, 514, 48, 152, Col_Border, False);
      declare
         Mid_Y : constant I64 := 590;
         Base  : constant I64 := (T.Baro_Alt_M / 100) * 100;
      begin
         for K in -3 .. 3 loop
            declare
               Mark_M : constant I64 := Base + I64 (K) * 100;
               Y      : constant I64 := Mid_Y - ((Mark_M - T.Baro_Alt_M) * 20) / 100;
            begin
               if Y >= 518 and then Y <= 662 then
                  Line (List, 968, Y, 984, Y, Col_Hud_Dim, 1);
               end if;
            end;
         end loop;
         Line (List, 968, Mid_Y, 1_016, Mid_Y, Col_Hud, 2);
      end;

      Rect (List, 1_030, 514, 20, 152, Col_Border, False);
      Line (List, 1_030, 590, 1_050, 590, Col_Hud_Dim, 1);
      declare
         Raw_H : constant I64 := (T.VSpeed_Dm_S * 72) / 1_000;
         Bar_H : constant I64 :=
           (if Raw_H > 72 then 72 elsif Raw_H < -72 then -72 else Raw_H);
      begin
         if Bar_H > 0 then
            Rect (List, 1_032, 590 - Bar_H, 16, Bar_H, Col_Ok, True);
         elsif Bar_H < 0 then
            Rect (List, 1_032, 590, 16, -Bar_H, Col_Warn, True);
         end if;
      end;

      Text (List, 1_064, 520, "RADAR ALT", 2, Col_Muted, 1);
      B.Len := 0; Put_Int (B, T.Radar_Alt_M); Put_Str (B, " M");
      Text (List, 1_064, 538, B.Data (1 .. B.Len), 2,
            (if T.Radar_Alt_M < 25 then Col_Warn else Col_Hud), 1);
      Text (List, 1_064, 568, "BARO ALT", 2, Col_Muted, 1);
      B.Len := 0; Put_Int (B, T.Baro_Alt_M); Put_Str (B, " M");
      Text (List, 1_064, 586, B.Data (1 .. B.Len), 2, Col_Text, 1);
      Text (List, 1_064, 616, "VERT SPEED", 2, Col_Muted, 1);
      B.Len := 0; Put_Dec1 (B, T.VSpeed_Dm_S, Signed => True); Put_Str (B, " M/S");
      Text (List, 1_064, 634, B.Data (1 .. B.Len), 2, Col_Accent, 1);
      Text (List, 966, 680, "TAPE 100M", 2, Col_Muted, 1);
   end Build_Cockpit;

end Ufo_Kern.Cockpit;
