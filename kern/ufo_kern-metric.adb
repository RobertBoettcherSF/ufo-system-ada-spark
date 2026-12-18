with Ufo_Base.Ints; use Ufo_Base.Ints;

package body Ufo_Kern.Metric with SPARK_Mode is

   function Medium_At (Alt_M : I64) return Medium_Kind is
   begin
      if Alt_M <= 0 then
         return Water;
      elsif Alt_M < 100_000 then
         return Air;
      else
         return Vacuum;
      end if;
   end Medium_At;

   function Density_Ppm (Alt_M : I64) return I64 is
   begin
      if Alt_M <= 0 then
         return Ppm_One;
      elsif Alt_M >= 100_000 then
         return 0;
      else
         declare
            D : constant I64 := (1_225 * (100_000 - Alt_M)) / 100_000;
         begin
            return (if D > 0 then D else 1);
         end;
      end if;
   end Density_Ppm;

   function Max_Throttle (Mode : Transit_Mode; Alt_M : I64) return I64 is
      Med : constant Medium_Kind := Medium_At (Alt_M);
   begin
      case Mode is
         when Hover_Hold =>
            return 0;
         when Atmospheric_Cruise =>
            return (case Med is
                       when Water  => 100,
                       when Air    => 300,
                       when Vacuum => 300);
         when Low_Dash =>
            return (case Med is
                       when Water  => 200,
                       when Air    => 600,
                       when Vacuum => -1);
         when Orbital =>
            if Alt_M < 20_000 then
               return -1;
            else
               return 800;
            end if;
         when Interstellar_Warp =>
            if Med /= Vacuum then
               return -1;
            else
               return T_Max_Permille;
            end if;
      end case;
   end Max_Throttle;

   function Field_K_Ppm (T : Warp_Throttle; Warp_On : Boolean) return I64 is
   begin
      if not Warp_On then
         return Ppm_One;
      else
         return Ppm_One + T * 1_000;
      end if;
   end Field_K_Ppm;

   function Metric_G11_Ppm (K : I64) return I64 is
   begin
      return K;
   end Metric_G11_Ppm;

   function Metric_G00_Ppm (K : I64) return I64 is
   begin
      return (1_000_000_000_000 + K / 2) / K;
   end Metric_G00_Ppm;

   function Clock_Ratio_Ppm (K : I64) return I64 is
      G00 : constant I64 := Metric_G00_Ppm (K);
   begin
      return Isqrt (G00 * Ppm_One);
   end Clock_Ratio_Ppm;

   function Effective_Mass_Kg (K : I64) return I64 is
      G00 : constant I64 := Metric_G00_Ppm (K);
   begin
      return (Rest_Mass_Kg * G00) / Ppm_One;
   end Effective_Mass_Kg;

   function Refractive_Index_Ppm (K : I64) return I64 is
   begin
      return K;
   end Refractive_Index_Ppm;

   function Apparent_W_Mc (T : Warp_Throttle; Warp_On : Boolean) return I64 is
   begin
      if not Warp_On then
         return 0;
      else
         return (T * T) / 100;
      end if;
   end Apparent_W_Mc;

   function Blueshift_Ppm (W_Mc : I64) return I64 is
   begin
      return Isqrt (W_Mc * 100) * 1_000;
   end Blueshift_Ppm;

   function Stability_Margin (R : Bubble_Radius; S : Bubble_Wall;
                              T : Warp_Throttle; Warp_On : Boolean) return I64 is
   begin
      if not Warp_On then
         return 1_000;
      else
         return (S * 1_000) / (S + 50) - (T * R) / 250;
      end if;
   end Stability_Margin;

   function Energy_Rate_Per_Sec (W_Mc      : I64;
                                 R         : Bubble_Radius;
                                 S         : Bubble_Wall;
                                 Hardening : Hardening_Level) return I64 is
      W_Term    : constant I64 := (W_Mc * W_Mc) / 100;
      Warp_Cost : constant I64 := (W_Term * R * R * S) / 10_000;
      Hard_Cost : constant I64 := Hardening * 50_000;
   begin
      return Warp_Cost + Hard_Cost;
   end Energy_Rate_Per_Sec;

   function Heat_Tolerance (H : Hardening_Level) return I64 is
   begin
      case H is
         when 0 => return 10_000;
         when 1 => return 40_000;
         when 2 => return 100_000;
         when 3 => return 250_000;
      end case;
   end Heat_Tolerance;

   procedure Step_Metric (C              : in out Craft;
                          Alt_M          : I64;
                          Collapsed      : out Boolean;
                          Heat_Dmg_Pts   : out I64;
                          Spent_Out      : out I64;
                          Recharged_Out  : out I64) is
      W_Mc      : constant I64 := Apparent_W_Mc (C.Warp_T, C.Warp_On);
      Rate_S    : constant I64 := Energy_Rate_Per_Sec (W_Mc, C.Bubble_R, C.Bubble_S, C.Hardening);
      Spend     : I64 := Rate_S / Ticks_Per_Second;
      Margin    : constant I64 := Stability_Margin (C.Bubble_R, C.Bubble_S, C.Warp_T, C.Warp_On);
      Rech      : I64;
      K         : I64;
      Lag_Add   : I64;
      Dens      : constant I64 := Density_Ppm (Alt_M);
      W_After   : I64;
      Heat_In   : I64;
      Cool      : I64;
      Next_Heat : I64;
      Tol       : I64;
      Total_Acc : I64;
   begin
      Collapsed := False;
      Heat_Dmg_Pts := 0;
      Spent_Out := 0;
      Recharged_Out := 0;

      if C.Warp_On and then (Margin < Stability_Threshold or else C.Reactor < Spend) then
         Collapsed := True;
         C.Warp_On := False;
         C.Warp_T := 0;
         C.Transit := Hover_Hold;
         if C.Hull > Collapse_Damage then
            C.Hull := C.Hull - Collapse_Damage;
         else
            C.Hull := 0;
         end if;
         Spend := 0;
      else
         if C.Reactor < Spend then
            C.Hardening := 0;
            Spend := 0;
         end if;
         C.Reactor := C.Reactor - Spend;
      end if;
      Spent_Out := Spend;

      Rech := I64'Min (Recharge_Per_Tick, Reactor_Max - C.Reactor);
      C.Reactor := C.Reactor + Rech;
      Recharged_Out := Rech;

      if C.Warp_On then
         K := Field_K_Ppm (C.Warp_T, True);
         Lag_Add := Ppm_One - Clock_Ratio_Ppm (K);
         if C.Clock_Lag <= Clock_Lag_Range'Last - Lag_Add then
            C.Clock_Lag := C.Clock_Lag + Lag_Add;
         end if;
      end if;

      W_After := Apparent_W_Mc (C.Warp_T, C.Warp_On);
      Heat_In := (Dens * W_After) / 1_000;
      Cool := 200 + C.Hull_Heat / 64;
      Next_Heat := C.Hull_Heat + Heat_In - Cool;
      if Next_Heat <= 0 then
         C.Hull_Heat := 0;
      elsif Next_Heat > Heat_Max_Bound then
         C.Hull_Heat := Heat_Max_Bound;
      else
         C.Hull_Heat := Next_Heat;
      end if;

      Tol := Heat_Tolerance (C.Hardening);
      if C.Hull_Heat > Tol then
         Total_Acc := C.Heat_Dmg_Acc + (C.Hull_Heat - Tol);
         Heat_Dmg_Pts := Total_Acc / Heat_Dmg_Step;
         C.Heat_Dmg_Acc := Total_Acc mod Heat_Dmg_Step;
         if Heat_Dmg_Pts > 0 then
            if C.Hull > Heat_Dmg_Pts then
               C.Hull := C.Hull - Heat_Dmg_Pts;
            else
               C.Hull := 0;
            end if;
         end if;
      end if;
   end Step_Metric;

end Ufo_Kern.Metric;
