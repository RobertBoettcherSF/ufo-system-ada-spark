--  Little-endian writer and reader of 64-bit values over a byte buffer.
--  Pos is the index of the next byte; each call moves it by 8.
package Ufo_Base.Codec with SPARK_Mode, Pure is

   procedure Put_U64 (Buf : in out Byte_Array; Pos : in out Positive; V : U64)
     with Pre  => Buf'Last < Positive'Last and then Pos >= Buf'First and then Pos + 7 <= Buf'Last,
          Post => Pos = Pos'Old + 8;

   procedure Get_U64 (Buf : Byte_Array; Pos : in out Positive; V : out U64)
     with Pre  => Buf'Last < Positive'Last and then Pos >= Buf'First and then Pos + 7 <= Buf'Last,
          Post => Pos = Pos'Old + 8;

   procedure Put_I64 (Buf : in out Byte_Array; Pos : in out Positive; V : I64)
     with Pre  => Buf'Last < Positive'Last and then Pos >= Buf'First and then Pos + 7 <= Buf'Last,
          Post => Pos = Pos'Old + 8;

   procedure Get_I64 (Buf : Byte_Array; Pos : in out Positive; V : out I64)
     with Pre  => Buf'Last < Positive'Last and then Pos >= Buf'First and then Pos + 7 <= Buf'Last,
          Post => Pos = Pos'Old + 8;

end Ufo_Base.Codec;
