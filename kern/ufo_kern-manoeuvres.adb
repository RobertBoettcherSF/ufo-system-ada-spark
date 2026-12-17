with Ufo_Base.Ints; use Ufo_Base.Ints;
with Ufo_Base.Rng;
with Ufo_Base.Trig;
with Ufo_Kern.Motion;

package body Ufo_Kern.Manoeuvres with SPARK_Mode is

   function Along (A, Speed : I64) return Speed_Vec is
     (Floor_Div (Speed * Ufo_Base.Trig.Cos (A), 2**30), Floor_Div (Speed * Ufo_Base.Trig.Sin (A), 2**30), 0);

   function Plan_Of (Kind : Manoeuvre_Kind; Par : Param_Array; Step : I64; P : Performance) return Plan is
      L  : constant Ufo_Kern.Motion.Limits := Ufo_Kern.Motion.Limits_Of (P);
      T  : constant I64 := Main_Length (Par) / 2;
      V  : constant I64 := L.Max_Speed / 4 + L.Max_Speed / 4 * Par (1) / 65_536;
      A  : constant I64 := Par (3);
      R  : constant I64 := L.Turn_Max / 4 + L.Turn_Max / 4 * Par (4) / 65_536;
      First : constant Boolean := Step < T;
   begin
      case Kind is
         when None =>
            return (Zero_Speed, Zero_Rate);
         when Hover_Dart =>
            return ((if First then Zero_Speed else Along (A, V)), Zero_Rate);
         when Point_And_Climb =>
            return (if First then (Zero_Speed, (0, R, 0)) else ((0, 0, V / 2), Zero_Rate));
         when Drop_And_Climb =>
            return ((if First then (0, 0, V / 4)
                     elsif Step < T + T / 2 then (0, 0, -(V / 2))
                     else (0, 0, V / 4)), Zero_Rate);
         when Sharp_Turn =>
            return ((if First then Along (A, V) else Along (A + 8_192 + Par (4) mod 24_577, V)), Zero_Rate);
         when J_Hook =>
            return ((if First then Along (A, V) else Along (A + 32_768 * (Step - T) / T, V)), Zero_Rate);
         when Retrograde_Orbit =>
            return (Along (A - 65_536 * Step / (2 * T), V / 2), Zero_Rate);
         when Rocking =>
            declare
               K : constant I64 := Step * 8 / (2 * T);   --  0 .. 7
            begin
               return (Along (A, V / 4), ((if K mod 2 = 0 then R else -R) * (K + 1) / 8, 0, 0));
            end;
         when Axial_Spin =>
            return (Along (A, V / 4), (0, 0, R));
         when Sprint =>
            return (Along (A, L.Max_Speed / 10 * 9), Zero_Rate);
         when Speed_Match =>
            return (Along (Par (4), V / 2), Zero_Rate);
      end case;
   end Plan_Of;

   procedure Draw_Params (C : in out Craft) is
      X : U64;
   begin
      for I in C.Man_Par'Range loop
         Ufo_Base.Rng.Next (C.Prog_Rng, X);
         C.Man_Par (I) := To_I64 (X mod 65_536);
      end loop;
      C.Man_Step := 0;
   end Draw_Params;

   procedure Start (C : in out Craft) is
      X : U64;
   begin
      Ufo_Base.Rng.Next (C.Prog_Rng, X);
      C.Man_Kind := Manoeuvre_Kind'Val (1 + To_I64 (X mod 10));
      Draw_Params (C);
   end Start;

   procedure Fly (C : in out Craft) is
      Len : constant I64 := Main_Length (C.Man_Par);
      X   : U64;
   begin
      if C.Man_Step < Len then
         declare
            P : constant Plan := Plan_Of (C.Man_Kind, C.Man_Par, C.Man_Step, C.Profile);
         begin
            C.Demand := P.Demand;
            C.Rate_Target := P.Rate_Target;
         end;
         C.Man_Step := C.Man_Step + 1;
      else
         C.Demand := Zero_Speed;
         C.Rate_Target := Zero_Rate;
         if C.Velocity = Zero_Speed and then C.Accel_State = (0, 0, 0) and then C.Rates = Zero_Rate then
            Ufo_Base.Rng.Next (C.Prog_Rng, X);
            C.Man_Kind :=
              Manoeuvre_Kind'Val (1 + (Manoeuvre_Kind'Pos (C.Man_Kind) - 1 + 1 + To_I64 (X mod 9)) mod 10);
            Draw_Params (C);
         else
            C.Man_Step := C.Man_Step + 1;
         end if;
      end if;
   end Fly;

end Ufo_Kern.Manoeuvres;
