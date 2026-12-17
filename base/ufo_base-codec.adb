with Ufo_Base.Ints;

package body Ufo_Base.Codec with SPARK_Mode is

   procedure Put_U64 (Buf : in out Byte_Array; Pos : in out Positive; V : U64) is
      W : U64 := V;
   begin
      for I in 0 .. 7 loop
         Buf (Pos + I) := Byte (W mod 256);
         W := W / 256;
      end loop;
      Pos := Pos + 8;
   end Put_U64;

   procedure Get_U64 (Buf : Byte_Array; Pos : in out Positive; V : out U64) is
      W : U64 := 0;
   begin
      for I in reverse 0 .. 7 loop
         W := W * 256 + U64 (Buf (Pos + I));
      end loop;
      V := W;
      Pos := Pos + 8;
   end Get_U64;

   procedure Put_I64 (Buf : in out Byte_Array; Pos : in out Positive; V : I64) is
   begin
      Put_U64 (Buf, Pos, Ufo_Base.Ints.To_U64 (V));
   end Put_I64;

   procedure Get_I64 (Buf : Byte_Array; Pos : in out Positive; V : out I64) is
      W : U64;
   begin
      Get_U64 (Buf, Pos, W);
      V := Ufo_Base.Ints.To_I64 (W);
   end Get_I64;

end Ufo_Base.Codec;
