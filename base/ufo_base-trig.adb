package body Ufo_Base.Trig with SPARK_Mode is

   Quarter     : constant := Turn / 4;
   Half_Pi_Q30 : constant := 1_686_629_713;   --  pi / 2 in Q30

   --  Sine of X (Q30 radians, 0 .. pi/2) by the series up to the 13th power,
   --  evaluated from the inside out (Horner form).
   function Sin_First_Quarter (X : I64) return I64
     with Pre => X in 0 .. Half_Pi_Q30
   is
      X2 : constant I64 := X * X / Q30;
      T  : I64 := Q30;
   begin
      for K in reverse I64 range 1 .. 6 loop
         T := Q30 - (X2 * T) / (Q30 * (2 * K) * (2 * K + 1));
         pragma Loop_Invariant (T in 0 .. Q30);
      end loop;
      return X * T / Q30;
   end Sin_First_Quarter;

   function Sin (A : I64) return I64 is
      R : constant I64 := A mod Turn;
      Q : constant I64 := R / Quarter;
      F : constant I64 := R mod Quarter;
      G : constant I64 := (if Q = 0 or else Q = 2 then F else Quarter - F);
      S : constant I64 := Sin_First_Quarter (G * Half_Pi_Q30 / Quarter);
   begin
      return (if Q >= 2 then -S else S);
   end Sin;

   function Cos (A : I64) return I64 is (Sin (A mod Turn + Quarter));

end Ufo_Base.Trig;
