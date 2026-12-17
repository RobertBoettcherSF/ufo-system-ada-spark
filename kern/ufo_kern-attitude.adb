with Ufo_Base.Ints; use Ufo_Base.Ints;

package body Ufo_Kern.Attitude with SPARK_Mode is

   function To_World (Q : Quat; V : Speed_Vec) return Speed_Vec is
      --  t = 2 (qv x v); v' = v + w t + qv x t, all in Q30.
      TX : constant I64 := Floor_Div (2 * (Q.Y * V.Z - Q.Z * V.Y), Q_One);
      TY : constant I64 := Floor_Div (2 * (Q.Z * V.X - Q.X * V.Z), Q_One);
      TZ : constant I64 := Floor_Div (2 * (Q.X * V.Y - Q.Y * V.X), Q_One);
   begin
      return (X => V.X + Floor_Div (Q.W * TX + Q.Y * TZ - Q.Z * TY, Q_One),
              Y => V.Y + Floor_Div (Q.W * TY + Q.Z * TX - Q.X * TZ, Q_One),
              Z => V.Z + Floor_Div (Q.W * TZ + Q.X * TY - Q.Y * TX, Q_One));
   end To_World;

   procedure Integrate (Q : in out Quat; R : Rate_Vec) is
      --  q (0, w): products of Q30 values with Q30 rates; dividing by 2**31
      --  returns to Q30 and applies the factor 1/2.
      W1 : constant I64 := Q.W + Floor_Div (-(Q.X * R.X + Q.Y * R.Y + Q.Z * R.Z), 2**31);
      X1 : constant I64 := Q.X + Floor_Div (Q.W * R.X + Q.Y * R.Z - Q.Z * R.Y, 2**31);
      Y1 : constant I64 := Q.Y + Floor_Div (Q.W * R.Y + Q.Z * R.X - Q.X * R.Z, 2**31);
      Z1 : constant I64 := Q.Z + Floor_Div (Q.W * R.Z + Q.X * R.Y - Q.Y * R.X, 2**31);
      N  : constant I64 := Isqrt (W1 * W1 + X1 * X1 + Y1 * Y1 + Z1 * Z1);
   begin
      Q := (W => Floor_Div (W1 * Q_One, N),
            X => Floor_Div (X1 * Q_One, N),
            Y => Floor_Div (Y1 * Q_One, N),
            Z => Floor_Div (Z1 * Q_One, N));
   end Integrate;

end Ufo_Kern.Attitude;
