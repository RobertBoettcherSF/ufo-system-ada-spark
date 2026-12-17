package body Ufo_Base.Hash with SPARK_Mode is

   function Of_Bytes (Data : Byte_Array) return U64 is
      H : U64 := Initial;
   begin
      for B of Data loop
         H := Add (H, B);
      end loop;
      return H;
   end Of_Bytes;

   function Hex (H : U64) return String is
      Digits_Text : constant String := "0123456789abcdef";
      R : String (1 .. 16) := [others => '0'];
      V : U64 := H;
   begin
      for I in reverse R'Range loop
         R (I) := Digits_Text (Integer (V mod 16) + 1);
         V := V / 16;
      end loop;
      return R;
   end Hex;

end Ufo_Base.Hash;
