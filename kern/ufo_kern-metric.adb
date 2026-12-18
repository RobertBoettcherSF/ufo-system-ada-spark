package body Ufo_Kern.Metric with SPARK_Mode is

   function Medium_At (Alt_M : I64) return Medium_Kind is
      pragma Unreferenced (Alt_M);
   begin
      return Air;
   end Medium_At;

   function Density_Ppm (Alt_M : I64) return I64 is
      pragma Unreferenced (Alt_M);
   begin
      return 0;
   end Density_Ppm;

   function Max_Throttle (Mode : Transit_Mode; Alt_M : I64) return I64 is
      pragma Unreferenced (Mode, Alt_M);
   begin
      return 0;
   end Max_Throttle;

   function Field_K_Ppm (T : Warp_Throttle; Warp_On : Boolean) return I64 is
      pragma Unreferenced (T, Warp_On);
   begin
      return Ppm_One;
   end Field_K_Ppm;

   function Metric_G11_Ppm (K : I64) return I64 is
   begin
      return K;
   end Metric_G11_Ppm;

   function Metric_G00_Ppm (K : I64) return I64 is
      pragma Unreferenced (K);
   begin
      return Ppm_One;
   end Metric_G00_Ppm;

   function Clock_Ratio_Ppm (K : I64) return I64 is
      pragma Unreferenced (K);
   begin
      return Ppm_One;
   end Clock_Ratio_Ppm;

   function Effective_Mass_Kg (K : I64) return I64 is
      pragma Unreferenced (K);
   begin
      return Rest_Mass_Kg;
   end Effective_Mass_Kg;

   function Refractive_Index_Ppm (K : I64) return I64 is
   begin
      return K;
   end Refractive_Index_Ppm;

   function Apparent_W_Mc (T : Warp_Throttle; Warp_On : Boolean) return I64 is
      pragma Unreferenced (T, Warp_On);
   begin
      return 0;
   end Apparent_W_Mc;

   function Blueshift_Ppm (W_Mc : I64) return I64 is
      pragma Unreferenced (W_Mc);
   begin
      return 0;
   end Blueshift_Ppm;

   function Stability_Margin (R : Bubble_Radius; S : Bubble_Wall;
                              T : Warp_Throttle; Warp_On : Boolean) return I64 is
      pragma Unreferenced (R, S, T, Warp_On);
   begin
      return 500;
   end Stability_Margin;

   function Energy_Rate_Per_Sec (W_Mc      : I64;
                                 R         : Bubble_Radius;
                                 S         : Bubble_Wall;
                                 Hardening : Hardening_Level) return I64 is
      pragma Unreferenced (W_Mc, R, S, Hardening);
   begin
      return 0;
   end Energy_Rate_Per_Sec;

   function Heat_Tolerance (H : Hardening_Level) return I64 is
      pragma Unreferenced (H);
   begin
      return 10_000;
   end Heat_Tolerance;

   procedure Step_Metric (C              : in out Craft;
                          Alt_M          : I64;
                          Collapsed      : out Boolean;
                          Heat_Dmg_Pts   : out I64;
                          Spent_Out      : out I64;
                          Recharged_Out  : out I64) is
      pragma Unreferenced (C, Alt_M);
   begin
      Collapsed := False;
      Heat_Dmg_Pts := 0;
      Spent_Out := 0;
      Recharged_Out := 0;
   end Step_Metric;

end Ufo_Kern.Metric;
