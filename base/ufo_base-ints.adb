package body Ufo_Base.Ints with SPARK_Mode is

   function Floor_Div (A, B : I64) return I64 is
      Q : constant I64 := A / B;
   begin
      if A rem B < 0 then
         return Q - 1;
      else
         return Q;
      end if;
   end Floor_Div;

   function Isqrt (N : I64) return I64 is
      Num : I64 := N;
      Res : I64 := 0;
      Bit : I64 := 2**60;
   begin
      while Bit > Num loop
         Bit := Bit / 4;
      end loop;
      while Bit /= 0 loop
         if Num >= Res + Bit then
            Num := Num - (Res + Bit);
            Res := Res / 2 + Bit;
         else
            Res := Res / 2;
         end if;
         Bit := Bit / 4;
      end loop;
      return Res;
   end Isqrt;

   function To_U64 (V : I64) return U64 is
   begin
      if V >= 0 then
         return U64 (V);
      else
         return U64'Last - U64 (-(V + 1));
      end if;
   end To_U64;

   function To_I64 (V : U64) return I64 is
   begin
      if V <= U64 (I64'Last) then
         return I64 (V);
      else
         return -I64 (U64'Last - V) - 1;
      end if;
   end To_I64;

end Ufo_Base.Ints;
