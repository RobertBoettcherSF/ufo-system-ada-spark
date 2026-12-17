--  CRC-32 as used by zip and PNG (reflected polynomial 16#EDB88320#,
--  start value all ones, result inverted). Own bitwise implementation.
package Ufo_Base.Crc32 with SPARK_Mode, Pure is

   type U32 is mod 2**32;

   Initial : constant U32 := 16#FFFF_FFFF#;

   function Add (C : U32; B : Byte) return U32;
   function Final (C : U32) return U32 is (C xor 16#FFFF_FFFF#);
   function Of_Bytes (Data : Byte_Array) return U32;

end Ufo_Base.Crc32;
