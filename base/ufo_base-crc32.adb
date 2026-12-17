package body Ufo_Base.Crc32 with SPARK_Mode is

   function Add (C : U32; B : Byte) return U32 is
      R : U32 := C xor U32 (B);
   begin
      for I in 1 .. 8 loop
         if (R and 1) = 1 then
            R := (R / 2) xor 16#EDB8_8320#;
         else
            R := R / 2;
         end if;
      end loop;
      return R;
   end Add;

   function Of_Bytes (Data : Byte_Array) return U32 is
      C : U32 := Initial;
   begin
      for B of Data loop
         C := Add (C, B);
      end loop;
      return Final (C);
   end Of_Bytes;

end Ufo_Base.Crc32;
