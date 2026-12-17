with Ufo_Kern.Attitude;

package body Ufo_Kern.Motion with SPARK_Mode is

   function Brake (A, J : I64) return I64 is
      X : constant I64 := abs A;
      M : constant I64 := (if X = 0 then 0 else (X - 1) / J);
      B : constant I64 := M * X - J * (M * (M + 1) / 2);
   begin
      return (if A < 0 then -B else B);
   end Brake;

   --  Largest X in Lo .. Hi with X + Brake (X) <= E, or Lo when there is none.
   function Choose (E, Lo, Hi, J : I64) return I64
     with Pre => Lo <= Hi and then abs Lo <= 2**20 and then abs Hi <= 2**20
                 and then J in 1 .. 2**20
   is
      A : I64 := Lo;
      B : I64 := Hi;
      M : I64;
   begin
      if Hi + Brake (Hi, J) <= E then
         return Hi;
      elsif Lo + Brake (Lo, J) > E then
         return Lo;
      end if;
      --  Now A fits and B does not.
      while B - A > 1 loop
         M := A + (B - A) / 2;
         if M + Brake (M, J) <= E then
            A := M;
         else
            B := M;
         end if;
      end loop;
      return A;
   end Choose;

   function Next_Accel (V, A, Wanted : I64; L : Limits) return I64 is
      E  : constant I64 := Wanted - V;
      Lo : constant I64 := I64'Max (A - L.Jerk, -L.Accel_Max);
      Hi : constant I64 := I64'Min (A + L.Jerk, L.Accel_Max);
   begin
      if E >= 0 then
         return Choose (E, Lo, Hi, L.Jerk);
      else
         return -Choose (-E, -Hi, -Lo, L.Jerk);
      end if;
   end Next_Accel;

   procedure Translate (C : in out Craft) is
      L  : constant Limits := Limits_Of (C.Profile);
      AX : constant I64 := Next_Accel (C.Velocity.X, C.Accel_State.X, C.Demand.X, L);
      AY : constant I64 := Next_Accel (C.Velocity.Y, C.Accel_State.Y, C.Demand.Y, L);
      AZ : constant I64 := Next_Accel (C.Velocity.Z, C.Accel_State.Z, C.Demand.Z, L);
   begin
      C.Accel_State := (AX, AY, AZ);
      C.Hull_Accel := (AX, AY, AZ);
      C.Velocity := (C.Velocity.X + AX, C.Velocity.Y + AY, C.Velocity.Z + AZ);
   end Translate;

   function Slew (Rate, Target, Step : I64) return I64 is
     (if Target - Rate > Step then Step
      elsif Target - Rate < -Step then -Step
      else Target - Rate);

   procedure Rotate (C : in out Craft) is
      T  : constant I64 := Limits_Of (C.Profile).Turn_Accel;
      DX : constant I64 := Slew (C.Rates.X, C.Rate_Target.X, T);
      DY : constant I64 := Slew (C.Rates.Y, C.Rate_Target.Y, T);
      DZ : constant I64 := Slew (C.Rates.Z, C.Rate_Target.Z, T);
   begin
      C.Rate_Accel := (DX, DY, DZ);
      C.Rates := (C.Rates.X + DX, C.Rates.Y + DY, C.Rates.Z + DZ);
      Ufo_Kern.Attitude.Integrate (C.Attitude, C.Rates);
   end Rotate;

end Ufo_Kern.Motion;
