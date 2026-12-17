--  Integer helpers with explicit rounding and overflow preconditions.
package Ufo_Base.Ints with SPARK_Mode, Pure is

   --  Division rounding towards minus infinity (Ada "/" rounds towards zero).
   function Floor_Div (A, B : I64) return I64
     with Pre  => B > 0 and then A > I64'First,
          Post => Floor_Div'Result <= A / B
                  and then Floor_Div'Result >= A / B - 1;

   --  Largest R with R * R <= N.
   function Isqrt (N : I64) return I64
     with Pre  => N >= 0 and then N < 2**62,
          Post => Isqrt'Result in 0 .. 2**31 - 1
                  and then Isqrt'Result * Isqrt'Result <= N
                  and then (Isqrt'Result + 1) * (Isqrt'Result + 1) > N;

   --  Two's complement bits of a signed value, and back.
   function Hypot3 (X, Y, Z : I64) return I64
     with Pre  => abs X <= 2**60 and then abs Y <= 2**60 and then abs Z <= 2**60,
          Post => Hypot3'Result >= 0;
   --  Length of the vector (X, Y, Z). Exact (rounded down) while every
   --  component is at most 2**30; above that the components are scaled down
   --  by a power of two first, so the error is below 2 * 2**(scale).

   function To_U64 (V : I64) return U64;
   function To_I64 (V : U64) return I64
     with Post => To_U64 (To_I64'Result) = V;

end Ufo_Base.Ints;
