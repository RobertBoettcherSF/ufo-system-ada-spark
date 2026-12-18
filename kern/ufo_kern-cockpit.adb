with Ufo_Base.Ints; use Ufo_Base.Ints;
with Ufo_Base.Trig;
with Ufo_Kern.Attitude;
with Ufo_Kern.Sea;
with Ufo_Kern.Stroke_Font;

package body Ufo_Kern.Cockpit with SPARK_Mode is

   Empty_Op : constant Draw_Op := (0, 0, 0, 0, 0, 0, 0);

   --  1 knot = 1852 m / 3600 s = 514_444.44 um/s = 8038.194 um/tick (at 64 Hz).
   --  knots = round(|v| * 100 / 803_819)
   function Um_Tick_To_Knots (V : I64) return I64 is
   begin
      return (abs V * 100 + 401_909) / 803_819;
   end Um_Tick_To_Knots;

   --  1 m/s = 1_000_000 / 64 = 15_625 um/tick.
   function Um_Tick_To_M_S (V : I64) return I64 is
   begin
      return V / 15_625;
   end Um_Tick_To_M_S;

   function Um_Tick_To_Dm_S (V : I64) return I64 is
   begin
      return (V * 10) / 15_625;
   end Um_Tick_To_Dm_S;

   --  Integer atan2 in tenths of a degree (-1800 .. 1800).
   function Atan_Octant_Deg10 (A, B : I64) return I64 is
      --  0 <= A <= B, B > 0.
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

      Q_Inv : constant Quat := (W => C.Attitude.W, X => -C.Attitude.X,
                                Y => -C.Attitude.Y, Z => -C.Attitude.Z);
      VX    : I64 := C.Velocity.X;
      VY    : I64 := C.Velocity.Y;
      VZ    : I64 := C.Velocity.Z;
      V_Crf : Speed_Vec;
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
              Phase           => C.Phase);
   end Read_Telemetry;

   --  Draw-list emit helpers.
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

   function Fmt_Int (V : I64; Min_Digits : Positive := 1; Signed : Boolean := False) return String is
      Buf : String (1 .. 16) := [others => '0'];
      Pos : Natural := Buf'Last;
      A   : I64 := abs V;
      D   : Natural := 0;
   begin
      if A = 0 then
         Buf (Pos) := '0';
         Pos := Pos - 1;
         D := 1;
      else
         while A > 0 and then Pos > 2 loop
            Buf (Pos) := Character'Val (Character'Pos ('0') + Integer (A mod 10));
            A := A / 10;
            Pos := Pos - 1;
            D := D + 1;
         end loop;
      end if;
      while D < Min_Digits and then Pos > 2 loop
         Buf (Pos) := '0';
         Pos := Pos - 1;
         D := D + 1;
      end loop;
      if V < 0 then
         Buf (Pos) := '-';
         Pos := Pos - 1;
      elsif Signed then
         Buf (Pos) := '+';
         Pos := Pos - 1;
      end if;
      return Buf (Pos + 1 .. Buf'Last);
   end Fmt_Int;

   function Fmt_Dec1 (V : I64; Signed : Boolean := False) return String is
      A    : constant I64 := abs V;
      Whole : constant I64 := A / 10;
      Frac  : constant I64 := A mod 10;
      Sign  : constant String :=
        (if V < 0 then "-" elsif Signed then "+" else "");
   begin
      return Sign & Fmt_Int (Whole) & "." & Fmt_Int (Frac);
   end Fmt_Dec1;

   function Fmt_Dec2 (V : I64) return String is
      A     : constant I64 := abs V;
      Whole : constant I64 := A / 100;
      Frac  : constant I64 := A mod 100;
   begin
      return Fmt_Int (Whole) & "." & Fmt_Int (Frac, Min_Digits => 2);
   end Fmt_Dec2;

   --  Draw an attitude dial (Section 11) with ring, ticks, needle, label and value.
   procedure Draw_Dial (List : in out Draw_List; CX, CY, R : I64;
                        Label : String; Val_Text : String;
                        Needle_Deg10 : I64; Col : I64) is
      NX : constant I64 := CX + Floor_Div (Cos_Deg10 (Needle_Deg10 - 900) * (R - 8), Q_One);
      NY : constant I64 := CY + Floor_Div (Sin_Deg10 (Needle_Deg10 - 900) * (R - 8), Q_One);
   begin
      Circle (List, CX, CY, R, Col_Border, False, 2);
      Arc (List, CX, CY, R - 3, 0, 3_600, Col_Hud_Dim);
      --  Four cardinal ticks (N, E, S, W).
      Line (List, CX, CY - R, CX, CY - R + 6, Col_Hud, 1);
      Line (List, CX + R, CY, CX + R - 6, CY, Col_Hud_Dim, 1);
      Line (List, CX, CY + R, CX, CY + R - 6, Col_Hud_Dim, 1);
      Line (List, CX - R, CY, CX - R + 6, CY, Col_Hud_Dim, 1);
      --  Needle.
      Line (List, CX, CY, NX, NY, Col, 2);
      Circle (List, CX, CY, 3, Col, True, 1);
      --  Label above and value below.
      Text (List, CX - I64 (Label'Length) * 6, CY - R - 18, Label, 2, Col_Muted, 1);
      Text (List, CX - I64 (Val_Text'Length) * 6, CY + R + 8, Val_Text, 2, Col_Text, 1);
   end Draw_Dial;

   --  Draw the cube interior frame & front window border.
   procedure Draw_Frame (List : in out Draw_List) is
   begin
      --  Outer cube interior walls framing the front window (110..1170, 42..468).
      Rect (List, 0, 0, Canvas_W, 42, Col_Frame, True);
      Rect (List, 0, 42, 110, 426, Col_Frame, True);
      Rect (List, 1_170, 42, 110, 426, Col_Frame, True);
      Rect (List, 0, 468, Canvas_W, Canvas_H - 468, Col_Frame, True);
      --  Window bezel & cube corner struts.
      Rect (List, 110, 42, 1_060, 426, Col_Border, False);
      Line (List, 0, 0, 110, 42, Col_Border, 2);
      Line (List, Canvas_W, 0, 1_170, 42, Col_Border, 2);
      Line (List, 0, 468, 110, 468, Col_Border, 2);
      Line (List, Canvas_W, 468, 1_170, 468, Col_Border, 2);
      --  Window subtle inner corner brackets.
      Line (List, 116, 48, 148, 48, Col_Hud_Dim, 2);
      Line (List, 116, 48, 116, 80, Col_Hud_Dim, 2);
      Line (List, 1_164, 48, 1_132, 48, Col_Hud_Dim, 2);
      Line (List, 1_164, 48, 1_164, 80, Col_Hud_Dim, 2);
      Line (List, 116, 462, 148, 462, Col_Hud_Dim, 2);
      Line (List, 116, 462, 116, 430, Col_Hud_Dim, 2);
      Line (List, 1_164, 462, 1_132, 462, Col_Hud_Dim, 2);
      Line (List, 1_164, 462, 1_164, 430, Col_Hud_Dim, 2);
   end Draw_Frame;

   --  Draw HUD heading tape, artificial horizon, pitch ladder, nose cross, FPM.
   procedure Draw_Hud (List : in out Draw_List; T : Telemetry) is
      CX : constant I64 := 640;
      CY : constant I64 := 255;
      Hdg_Deg : constant I64 := T.Yaw_Deg10 / 10;
      Sin_R   : constant I64 := Sin_Deg10 (-T.Roll_Deg10);
      Cos_R   : constant I64 := Cos_Deg10 (-T.Roll_Deg10);
   begin
      --  Heading tape (X: 440..840, Y: 54..82), 4 px per degree.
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
                  Text (List, X - 10, 58, Fmt_Int (Deg / 10, Min_Digits => 2), 2, Col_Hud_Dim, 1);
               end if;
            elsif Deg mod 5 = 0 then
               Line (List, X, 79, X, 84, Col_Hud_Dim, 1);
            end if;
         end;
      end loop;
      --  Center heading lubber box.
      Rect (List, CX - 32, 86, 64, 20, Col_Panel_Bg, True);
      Rect (List, CX - 32, 86, 64, 20, Col_Hud, False);
      Text (List, CX - 18, 90, Fmt_Int (Hdg_Deg, Min_Digits => 3), 2, Col_Text, 1);

      --  Artificial horizon and pitch ladder (-30 .. +30 deg every 10 deg).
      --  4 px per degree of pitch.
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
               --  Left rung (-Half_W .. -Gap) and right rung (Gap .. Half_W), rotated by -Roll.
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
                     Text (List, RX2 + 6, RY2 - 5, Fmt_Int (I64 (Step) * 10, Signed => True), 2, Col_Hud_Dim, 1);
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

      --  Flight-path marker (circle + wings) when forward motion is valid.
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
      Text (List, 136, 232, "IAS " & Fmt_Int (T.Airspeed_Kt, Min_Digits => 3), 2, Col_Hud, 1);
      Text (List, 136, 252, "GS  " & Fmt_Int (T.Ground_Speed_Kt, Min_Digits => 3), 2, Col_Text, 1);
      Text (List, 136, 270, "M " & Fmt_Dec2 (T.Mach_100), 2, Col_Accent, 1);

      Rect (List, 1_034, 224, 118, 62, Col_Panel_Bg, True);
      Rect (List, 1_034, 224, 118, 62, Col_Hud_Dim, False);
      Text (List, 1_042, 232, "RAD " & Fmt_Int (T.Radar_Alt_M), 2, Col_Hud, 1);
      Text (List, 1_042, 252, "BAR " & Fmt_Int (T.Baro_Alt_M), 2, Col_Text, 1);
      Text (List, 1_042, 270, "VS " & Fmt_Dec1 (T.VSpeed_Dm_S, Signed => True), 2, Col_Accent, 1);
   end Draw_Hud;

   function Event_Label (Code : I64; Val : I64) return String is
   begin
      case Code is
         when Evt_Hold_Station     => return "HOLD STATION";
         when Evt_Auto_On          => return "AUTO ENGAGED";
         when Evt_Auto_Off         => return "MANUAL CONTROL";
         when Evt_Flight_Test_On   => return "FLIGHT TEST ACTIVE";
         when Evt_Flight_Test_Off  => return "FLIGHT TEST STOPPED";
         when Evt_Surface_Contact  => return "SEA CONTACT -" & Fmt_Int (Val) & "%";
         when Evt_Top_Contact      => return "SECTOR TOP CONTACT";
         when Evt_Destroyed        => return "CRAFT DESTROYED";
         when Evt_Computer_Control => return "COMPUTER HAS CONTROL";
         when Evt_No_Destination   => return "NO DESTINATION SET";
         when Evt_Destination_Set  => return "DESTINATION SET";
         when Evt_Spin_On          => return "AXIAL SPIN ON";
         when Evt_Spin_Off         => return "AXIAL SPIN OFF";
         when Evt_Paused           => return "PAUSED";
         when others               => return "NOMINAL";
      end case;
   end Event_Label;

   function Mode_Label (M : Flight_Mode; P : Auto_Phase) return String is
   begin
      case M is
         when Manual => return "MODE: MANUAL";
         when Flight_Test => return "MODE: FLIGHT TEST";
         when Auto =>
            case P is
               when Idle     => return "AUTO: IDLE";
               when Cruise   => return "AUTO: CRUISE";
               when Approach => return "AUTO: APPROACH";
               when Arrived  => return "AUTO: ARRIVED";
               when Landing  => return "AUTO: LANDING";
               when Landed   => return "AUTO: LANDED";
            end case;
      end case;
   end Mode_Label;

   procedure Build_Cockpit
     (W            : World;
      Slot         : Slot_Index;
      Throttle_Pct : I64;
      Spin_On      : Boolean;
      Event_Code   : I64;
      Event_Val    : I64;
      List         : out Draw_List)
   is
      T : constant Telemetry := Read_Telemetry (W, Slot);
      Thr_Show : constant I64 :=
        (if Throttle_Pct < 0 then 0 elsif Throttle_Pct > 100 then 100 else Throttle_Pct);
   begin
      List := (Count => 0, Ops => [others => Empty_Op]);

      Draw_Frame (List);
      Draw_Hud (List, T);

      --  ====================================================================
      --  MODULE 1: Ground Speed & Apparent Airspeed Arc + Wind Arrow + Mach
      --  X: 24 .. 296, Y: 478 .. 710
      --  ====================================================================
      Rect (List, 24, 478, 272, 232, Col_Panel_Bg, True);
      Rect (List, 24, 478, 272, 232, Col_Border, False);
      Text (List, 36, 488, "SPEED AND WIND", 2, Col_Hud, 1);

      --  Airspeed & Ground Speed concentric arc gauge (Section 11).
      declare
         SCX : constant I64 := 106;
         SCY : constant I64 := 586;
         --  Full arc sweep: 135 deg to 405 deg (270 deg = 600 kt scale).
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
         Text (List, SCX - 24, SCY - 14, Fmt_Int (T.Ground_Speed_Kt, Min_Digits => 3), 2, Col_Ok, 1);
         Text (List, SCX - 18, SCY + 4, "KT", 2, Col_Muted, 1);
      end;

      --  Wind arrow dial.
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
         Circle (List, WX2, WCY + Floor_Div (Sin_Deg10 (WA) * (WR - 8), Q_One), 3, Col_Accent, True, 1);
         Text (List, WCX - 24, WCY - WR - 16, "WIND", 2, Col_Muted, 1);
         Text (List, WCX - 30, WCY + WR + 8, Fmt_Int (T.Wind_Speed_Kt, Min_Digits => 3) & "KT", 2, Col_Accent, 1);
      end;

      --  Numeric speed & Mach strip.
      Text (List, 36, 668, "GS " & Fmt_Int (T.Ground_Speed_Kt, Min_Digits => 3)
                           & "  IAS " & Fmt_Int (T.Airspeed_Kt, Min_Digits => 3), 2, Col_Text, 1);
      Text (List, 36, 688, "MACH " & Fmt_Dec2 (T.Mach_100), 2, Col_Hud, 1);

      --  ====================================================================
      --  MODULE 2: Three-Axis Rotation Angle Display (Section 11 attitude dials)
      --  X: 306 .. 634, Y: 478 .. 710
      --  ====================================================================
      Rect (List, 306, 478, 328, 232, Col_Panel_Bg, True);
      Rect (List, 306, 478, 328, 232, Col_Border, False);
      Text (List, 318, 488, "ROTATION ANGLES", 2, Col_Hud, 1);

      Draw_Dial (List, 364, 584, 38, "PITCH",
                 Fmt_Int (T.Pitch_Deg10 / 10, Signed => True),
                 T.Pitch_Deg10, Col_Hud);
      Draw_Dial (List, 470, 584, 38, "ROLL",
                 Fmt_Int (T.Roll_Deg10 / 10, Signed => True),
                 T.Roll_Deg10, Col_Accent);
      Draw_Dial (List, 576, 584, 38, "YAW",
                 Fmt_Int (T.Yaw_Deg10 / 10, Min_Digits => 3),
                 T.Yaw_Deg10, Col_Ok);

      --  Spin status indicator.
      Rect (List, 318, 672, 304, 26, (if Spin_On then Col_Accent else Col_Border), False);
      Text (List, 330, 679,
            (if Spin_On then "AXIAL SPIN: ON (X)" else "AXIAL SPIN: OFF (X)"),
            2, (if Spin_On then Col_Accent else Col_Muted), 1);

      --  ====================================================================
      --  MODULE 3: Throttle Bar, Hull State, Flight Mode & Event Line
      --  X: 644 .. 944, Y: 478 .. 710
      --  ====================================================================
      Rect (List, 644, 478, 300, 232, Col_Panel_Bg, True);
      Rect (List, 644, 478, 300, 232, Col_Border, False);
      Text (List, 656, 488, "CRAFT AND MODE", 2, Col_Hud, 1);

      --  Throttle vertical bar (Section 11 thrust bar).
      Rect (List, 660, 514, 28, 120, Col_Border, False);
      declare
         Fill_H : constant I64 := (Thr_Show * 116) / 100;
      begin
         if Fill_H > 0 then
            Rect (List, 662, 632 - Fill_H, 24, Fill_H, Col_Hud, True);
         end if;
      end;
      Text (List, 654, 642, "THR", 2, Col_Muted, 1);
      Text (List, 654, 658, Fmt_Int (Thr_Show) & "%", 2, Col_Text, 1);

      --  Hull state ring & bar.
      declare
         Hull_Col : constant I64 :=
           (if T.Hull_Pct = 0 then Col_Alert
            elsif T.Hull_Pct < 30 then Col_Alert
            elsif T.Hull_Pct < 65 then Col_Warn
            else Col_Ok);
         Hull_Sweep : constant I64 := (I64 (T.Hull_Pct) * 3_600) / 100;
      begin
         Circle (List, 760, 558, 36, Col_Border, False, 2);
         if Hull_Sweep > 0 then
            Arc (List, 760, 558, 36, -900, -900 + Hull_Sweep, Hull_Col);
         end if;
         Text (List, 736, 546, "HULL", 2, Col_Muted, 1);
         Text (List, 736, 562, Fmt_Int (I64 (T.Hull_Pct)) & "%", 2, Hull_Col, 1);
      end;

      --  Mode & phase readout.
      Text (List, 814, 526, Mode_Label (T.Mode, T.Phase), 2,
            (if T.Mode = Manual then Col_Ok else Col_Accent), 1);
      Text (List, 814, 552, "TICK " & Fmt_Int (W.Tick), 2, Col_Muted, 1);
      if T.Hull_Pct = 0 then
         Text (List, 814, 578, "DESTROYED", 2, Col_Alert, 1);
      end if;

      --  Event line box.
      declare
         Ev_Col : constant I64 :=
           (if Event_Code = Evt_Destroyed or else Event_Code = Evt_Surface_Contact then Col_Alert
            elsif Event_Code = Evt_Computer_Control or else Event_Code = Evt_No_Destination then Col_Warn
            elsif Event_Code = Evt_None then Col_Hud_Dim
            else Col_Accent);
      begin
         Rect (List, 656, 676, 276, 24, Ev_Col, False);
         Text (List, 664, 682, Event_Label (Event_Code, Event_Val), 2, Ev_Col, 1);
      end;

      --  ====================================================================
      --  MODULE 4: Radar & Barometric Altitude Tape + Vertical Speed
      --  X: 954 .. 1256, Y: 478 .. 710
      --  ====================================================================
      Rect (List, 954, 478, 302, 232, Col_Panel_Bg, True);
      Rect (List, 954, 478, 302, 232, Col_Border, False);
      Text (List, 966, 488, "ALTITUDE AND VS", 2, Col_Hud, 1);

      --  Vertical altitude tape (Section 11 altitude bar), 0 .. 2000 m window around Baro_Alt_M.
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
         --  Center altitude pointer.
         Line (List, 968, Mid_Y, 1_016, Mid_Y, Col_Hud, 2);
      end;

      --  Vertical speed bipolar bar (X: 1030..1050, Y: 514..666, center Y=590).
      Rect (List, 1_030, 514, 20, 152, Col_Border, False);
      Line (List, 1_030, 590, 1_050, 590, Col_Hud_Dim, 1);
      declare
         --  Scale: +/- 100 m/s (1000 dm/s) = 72 px.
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

      --  Numeric altitude & VSpeed readouts.
      Text (List, 1_064, 520, "RADAR ALT", 2, Col_Muted, 1);
      Text (List, 1_064, 538, Fmt_Int (T.Radar_Alt_M) & " M", 2,
            (if T.Radar_Alt_M < 25 then Col_Warn else Col_Hud), 1);
      Text (List, 1_064, 568, "BARO ALT", 2, Col_Muted, 1);
      Text (List, 1_064, 586, Fmt_Int (T.Baro_Alt_M) & " M", 2, Col_Text, 1);
      Text (List, 1_064, 616, "VERT SPEED", 2, Col_Muted, 1);
      Text (List, 1_064, 634, Fmt_Dec1 (T.VSpeed_Dm_S, Signed => True) & " M/S", 2, Col_Accent, 1);
      Text (List, 966, 680, "TAPE 100M", 2, Col_Muted, 1);
   end Build_Cockpit;

end Ufo_Kern.Cockpit;
