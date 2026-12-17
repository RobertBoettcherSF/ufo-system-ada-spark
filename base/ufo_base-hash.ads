--  64-bit FNV-1a hash (own implementation of the published algorithm).
package Ufo_Base.Hash with SPARK_Mode, Pure is
   Initial : constant U64 := 16#CBF2_9CE4_8422_2325#;
   Prime   : constant U64 := 16#0000_0100_0000_01B3#;

   function Add (H : U64; B : Byte) return U64 is ((H xor U64 (B)) * Prime);
   function Of_Bytes (Data : Byte_Array) return U64;

   --  Sixteen lower-case hexadecimal digits.
   function Hex (H : U64) return String
     with Post => Hex'Result'Length = 16 and then Hex'Result'First = 1;
end Ufo_Base.Hash;
