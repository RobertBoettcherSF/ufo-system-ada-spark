--  Integer sine and cosine. Angles are in 1/65536 of a full turn; results
--  are in Q30 (2**30 = 1.0). Own polynomial, integers only.
package Ufo_Base.Trig with SPARK_Mode, Pure is

   Turn : constant := 65536;   --  one full turn in angle units
   Q30  : constant := 2**30;

   function Sin (A : I64) return I64
     with Post => abs Sin'Result <= Q30 + 16;
   --  Any A; only A mod Turn counts. Error against the true sine: a few
   --  Q30 units (the test allows 16).

   function Cos (A : I64) return I64
     with Post => abs Cos'Result <= Q30 + 16;

end Ufo_Base.Trig;
