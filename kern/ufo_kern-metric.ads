--  Simplified spacetime-metric and warp-bubble game model (M6).
--  Inspired by general ideas in docs/REFERENCES.md (sections 1 and 2);
--  not evidence that such a drive is possible. All quantities are integers.
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;

package Ufo_Kern.Metric with SPARK_Mode, Pure is

   Ppm_One             : constant := 1_000_000;
   Rest_Mass_Kg        : constant := 10_000;

   R_Min_Dm            : constant := 50;      --  5.0 m
   R_Max_Dm            : constant := 500;     --  50.0 m
   R_Ref_Dm            : constant := 100;     --  10.0 m reference radius

   S_Min_Cm            : constant := 10;      --  0.10 m
   S_Max_Cm            : constant := 500;     --  5.00 m
   S_Ref_Cm            : constant := 100;     --  1.00 m reference wall

   T_Max_Permille      : constant := 1_000;   --  0 .. 1000 permille
   Stability_Threshold : constant := 200;     --  permille; below this the bubble collapses
   Collapse_Damage     : constant := 15;      --  hull points lost on bubble collapse

   Reactor_Max         : constant := 1_000_000_000;
   Recharge_Per_Tick   : constant := 10_000;
   Heat_Dmg_Step       : constant := 100_000;
   Heat_Max_Bound      : constant := 1_000_000_000;

   type Medium_Kind is (Water, Air, Vacuum);

   function Medium_At (Alt_M : I64) return Medium_Kind;
   --  Water at or below 0 m, Air below 100 000 m, Vacuum from 100 000 m up.

   function Density_Ppm (Alt_M : I64) return I64
     with Post => Density_Ppm'Result in 0 .. Ppm_One;
   --  Medium density in ppm of water (Water = 1_000_000, sea-level Air = 1_225, Vacuum = 0).

   function Max_Throttle (Mode : Transit_Mode; Alt_M : I64) return I64
     with Post => Max_Throttle'Result in -1 .. T_Max_Permille;
   --  Maximum allowed extra-dimension throttle T for Mode at Alt_M.
   --  Returns -1 when Mode itself is not permitted at Alt_M (interlock violation).

   function Mode_Allowed (Mode : Transit_Mode; Alt_M : I64) return Boolean is
     (Max_Throttle (Mode, Alt_M) >= 0);

   -- INV: Metric_Reciprocal
   --  For every throttle T in 0 .. 1000, g00 * g11 / Ppm_One is within 1 ppm
   --  of Ppm_One, Clock_Ratio_Ppm = Isqrt (g00 * Ppm_One), Effective_Mass_Kg
   --  = Rest_Mass_Kg * g00 / Ppm_One, and Refractive_Index_Ppm = K.
   function Field_K_Ppm (T : Warp_Throttle; Warp_On : Boolean) return I64
     with Post => Field_K_Ppm'Result in Ppm_One .. 2 * Ppm_One;

   function Metric_G11_Ppm (K : I64) return I64
     with Pre  => K in Ppm_One .. 2 * Ppm_One,
          Post => Metric_G11_Ppm'Result = K;

   function Metric_G00_Ppm (K : I64) return I64
     with Pre  => K in Ppm_One .. 2 * Ppm_One,
          Post => Metric_G00_Ppm'Result in 500_000 .. Ppm_One;

   function Clock_Ratio_Ppm (K : I64) return I64
     with Pre  => K in Ppm_One .. 2 * Ppm_One,
          Post => Clock_Ratio_Ppm'Result in 707_106 .. Ppm_One;

   function Effective_Mass_Kg (K : I64) return I64
     with Pre  => K in Ppm_One .. 2 * Ppm_One,
          Post => Effective_Mass_Kg'Result in 5_000 .. Rest_Mass_Kg;

   function Refractive_Index_Ppm (K : I64) return I64
     with Pre  => K in Ppm_One .. 2 * Ppm_One,
          Post => Refractive_Index_Ppm'Result = K;

   function Apparent_W_Mc (T : Warp_Throttle; Warp_On : Boolean) return I64
     with Post => Apparent_W_Mc'Result in 0 .. 10_000;
   --  Apparent speed factor W in milli-c (1_000 = 1.000 c); grows with T**2.

   function Blueshift_Ppm (W_Mc : I64) return I64
     with Pre  => W_Mc in 0 .. 10_000,
          Post => Blueshift_Ppm'Result in 0 .. Ppm_One;
   --  Blueshift glow intensity in ppm (0 .. 1_000_000), grows with W.

   function Stability_Margin (R : Bubble_Radius; S : Bubble_Wall;
                              T : Warp_Throttle; Warp_On : Boolean) return I64;
   --  Bubble stability margin in permille; below Stability_Threshold the bubble collapses.

   -- INV: Energy_Balance
   --  Energy_Rate_Per_Sec is a pure integer function monotone in W, R, S and
   --  Hardening (also driving the pre-flight planner), and each tick accounts
   --  reactor energy exactly: Reactor_After = Reactor_Before - Spent + Recharged.
   function Energy_Rate_Per_Sec (W_Mc      : I64;
                                 R         : Bubble_Radius;
                                 S         : Bubble_Wall;
                                 Hardening : Hardening_Level) return I64
     with Pre  => W_Mc in 0 .. 10_000,
          Post => Energy_Rate_Per_Sec'Result >= 0;

   function Heat_Tolerance (H : Hardening_Level) return I64
     with Post => Heat_Tolerance'Result > 0;

   -- INV: Bubble_Collapse_Event
   --  When Warp_On is True and either Stability_Margin falls below
   --  Stability_Threshold or the reactor cannot cover the tick's spend, the
   --  bubble collapses: Collapse_Event is True, hull loses Collapse_Damage,
   --  Warp_On becomes False, Warp_T becomes 0 and Transit drops to Hover_Hold.

   -- INV: Transit_Interlock
   --  Select_Mode and Set_Warp refuse any mode or throttle exceeding the
   --  medium's interlock limit with Interlock_Violated and leave the world
   --  unchanged.

   -- INV: Heat_Rate_Not_Clamp
   --  Moving a bubble wall through air or water heats the hull proportionally
   --  to density and apparent speed with no clamp; excess heat above
   --  Heat_Tolerance (Hardening) deals hull damage as a rate over time
   --  (emitting Heat_Damage).
   procedure Step_Metric (C              : in out Craft;
                          Alt_M          : I64;
                          Collapsed      : out Boolean;
                          Heat_Dmg_Pts   : out I64;
                          Spent_Out      : out I64;
                          Recharged_Out  : out I64);

end Ufo_Kern.Metric;
