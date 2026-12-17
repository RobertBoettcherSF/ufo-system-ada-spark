with Ufo_Base.Crc32;
with Ufo_Base.Ints; use Ufo_Base.Ints;
with Ufo_Kern.Save;

package body Ufo_Kern.Flight_Record with SPARK_Mode => Off is
   --  Body outside SPARK for now (byte loops); contracts checked at run time.

   function Unit_Of (C : Channel) return Unit_Code is
     (case C is
         when Ch_Tick | Ch_Man_Step => Unit_Tick,
         when Ch_Pos_X | Ch_Pos_Y | Ch_Pos_Z | Ch_Altitude => Unit_Micrometre,
         when Ch_Vel_X | Ch_Vel_Y | Ch_Vel_Z | Ch_Ground_Speed | Ch_Airspeed => Unit_Micrometre_Per_Tick,
         when Ch_Hull_Acc_X | Ch_Hull_Acc_Y | Ch_Hull_Acc_Z => Unit_Micrometre_Per_Tick2,
         when Ch_Felt_X | Ch_Felt_Y | Ch_Felt_Z | Ch_Felt_Peak | Ch_Felt_Edge | Ch_Head_Feet
            | Ch_Felt_Field => Unit_Micrometre_Per_S2,
         when Ch_Att_W | Ch_Att_X | Ch_Att_Y | Ch_Att_Z => Unit_Q30,
         when Ch_Rate_X | Ch_Rate_Y | Ch_Rate_Z => Unit_Q30_Rad_Per_Tick,
         when Ch_Mode | Ch_Phase | Ch_Man_Kind => Unit_Enum);

   --  Scale exponent: the decimal SI prefix of the unit (micro: -6).
   function Scale_Of (U : Unit_Code) return I64 is
     (case U is
         when Unit_Micrometre | Unit_Micrometre_Per_Tick | Unit_Micrometre_Per_Tick2
            | Unit_Micrometre_Per_S2 => -6,
         when others => 0);

   function Name_Of (C : Channel) return String is
      Img : constant String := Channel'Image (C);   --  "CH_POS_X"
   begin
      return Img (Img'First + 3 .. Img'Last);
   end Name_Of;

   type Writer is record
      Pos : Positive := 1;
   end record;

   procedure Put_Bytes (Data : in out Byte_Array; W : in out Writer; V : U64; N : Positive) is
      X : U64 := V;
   begin
      for I in 1 .. N loop
         Data (W.Pos) := Byte (X mod 256);
         X := X / 256;
         W.Pos := W.Pos + 1;
      end loop;
   end Put_Bytes;

   function Get_Bytes (Data : Byte_Array; Pos : in out Positive; N : Positive) return U64 is
      X : U64 := 0;
   begin
      for I in reverse 0 .. N - 1 loop
         X := X * 256 + U64 (Data (Pos + I));
      end loop;
      Pos := Pos + N;
      return X;
   end Get_Bytes;

   Magic : constant String := "UFTR";

   procedure Encode (H : Header; T : Track; Data : out Byte_Array) is
      W   : Writer;
      Crc : Ufo_Base.Crc32.U32 := Ufo_Base.Crc32.Initial;
   begin
      Data := [others => 0];
      for Ch of Magic loop
         Put_Bytes (Data, W, Character'Pos (Ch), 1);
      end loop;
      Put_Bytes (Data, W, Format_Version, 2);
      Put_Bytes (Data, W, 0, 2);                                  --  flags
      Put_Bytes (Data, W, H.World_Seed, 8);
      Put_Bytes (Data, W, H.Test_Seed, 8);
      Put_Bytes (Data, W, Ufo_Kern.Save.Format_Version, 2);
      Put_Bytes (Data, W, U64 (H.Slot), 2);
      Put_Bytes (Data, W, Ufo_Kern.Crafts.Sample_Interval, 2);
      Put_Bytes (Data, W, Ticks_Per_Second, 2);
      Put_Bytes (Data, W, To_U64 (H.First_Tick), 8);
      Put_Bytes (Data, W, To_U64 (H.Last_Tick), 8);
      Put_Bytes (Data, W, H.Stop_Hash, 8);
      Put_Bytes (Data, W, To_U64 (H.Over_Low), 8);
      Put_Bytes (Data, W, To_U64 (H.Over_High), 8);
      Put_Bytes (Data, W, Channel_Count, 2);
      Put_Bytes (Data, W, 0, 2);                                  --  reserved
      Put_Bytes (Data, W, To_U64 (H.Count), 4);
      pragma Assert (W.Pos = Header_Size + 1);
      for C in Channel loop
         declare
            N : constant String := Name_Of (C);
         begin
            for I in 1 .. 16 loop
               Put_Bytes (Data, W, (if I <= N'Length then Character'Pos (N (N'First + I - 1)) else 0), 1);
            end loop;
            Put_Bytes (Data, W, Unit_Code'Pos (Unit_Of (C)), 2);
            Put_Bytes (Data, W, To_U64 (Scale_Of (Unit_Of (C))) mod 65_536, 2);
         end;
      end loop;
      for I in 1 .. Natural (T.Count) loop
         for V of T.Samples (I) loop
            Put_Bytes (Data, W, To_U64 (V), 8);
         end loop;
      end loop;
      for I in 1 .. W.Pos - 1 loop
         Crc := Ufo_Base.Crc32.Add (Crc, Data (I));
      end loop;
      Put_Bytes (Data, W, U64 (Ufo_Base.Crc32.Final (Crc)), 4);
      pragma Assert (W.Pos = Data'Last + 1);
   end Encode;

   procedure Decode (Data : Byte_Array; H : out Header; T : out Track; Status : out Decode_Status) is
      Pos : Positive := 1;
      X   : U64;
      N   : I64;
      Crc : Ufo_Base.Crc32.U32 := Ufo_Base.Crc32.Initial;
   begin
      H := (World_Seed => 0, Test_Seed => 0, Slot => 1, First_Tick => 0, Last_Tick => 0, Stop_Hash => 0,
            Over_Low => 0, Over_High => 0, Count => 0);
      T := Empty_Track;
      if Data'Length < Header_Size + Table_Size + 4 then
         Status := Bad_Size;
         return;
      end if;
      for I in Magic'Range loop
         if Data (I) /= Character'Pos (Magic (I)) then
            Status := Bad_Magic;
            return;
         end if;
      end loop;
      Pos := 5;
      if Get_Bytes (Data, Pos, 2) /= Format_Version then
         Status := Bad_Version;
         return;
      end if;
      Pos := 77;
      N := To_I64 (Get_Bytes (Data, Pos, 4));
      if N > Record_Capacity or else Data'Length /= Size_Of (N) then
         Status := Bad_Size;
         return;
      end if;
      for I in 1 .. Data'Length - 4 loop
         Crc := Ufo_Base.Crc32.Add (Crc, Data (I));
      end loop;
      Pos := Data'Length - 3;
      if Get_Bytes (Data, Pos, 4) /= U64 (Ufo_Base.Crc32.Final (Crc)) then
         Status := Bad_Crc;
         return;
      end if;
      Status := Bad_Value;
      Pos := 7;
      if Get_Bytes (Data, Pos, 2) /= 0 then   --  flags
         return;
      end if;
      H.World_Seed := Get_Bytes (Data, Pos, 8);
      H.Test_Seed := Get_Bytes (Data, Pos, 8);
      if Get_Bytes (Data, Pos, 2) /= Ufo_Kern.Save.Format_Version then
         return;
      end if;
      X := Get_Bytes (Data, Pos, 2);
      if X not in 1 .. Max_Slots then
         return;
      end if;
      H.Slot := Slot_Index (X);
      if Get_Bytes (Data, Pos, 2) /= Ufo_Kern.Crafts.Sample_Interval
        or else Get_Bytes (Data, Pos, 2) /= Ticks_Per_Second
      then
         return;
      end if;
      N := To_I64 (Get_Bytes (Data, Pos, 8));
      if N not in Tick_Count then
         return;
      end if;
      H.First_Tick := N;
      N := To_I64 (Get_Bytes (Data, Pos, 8));
      if N not in H.First_Tick .. Tick_Count'Last then
         return;
      end if;
      H.Last_Tick := N;
      H.Stop_Hash := Get_Bytes (Data, Pos, 8);
      N := To_I64 (Get_Bytes (Data, Pos, 8));
      if N not in Test_Count then
         return;
      end if;
      H.Over_Low := N;
      N := To_I64 (Get_Bytes (Data, Pos, 8));
      if N not in 0 .. H.Over_Low then
         return;
      end if;
      H.Over_High := N;
      if Get_Bytes (Data, Pos, 2) /= Channel_Count or else Get_Bytes (Data, Pos, 2) /= 0 then
         return;
      end if;
      H.Count := To_I64 (Get_Bytes (Data, Pos, 4));
      for C in Channel loop
         declare
            Name : constant String := Name_Of (C);
         begin
            for I in 1 .. 16 loop
               if U64 (Data (Pos + I - 1)) /=
                 (if I <= Name'Length then Character'Pos (Name (Name'First + I - 1)) else 0)
               then
                  return;
               end if;
            end loop;
            Pos := Pos + 16;
            if Get_Bytes (Data, Pos, 2) /= Unit_Code'Pos (Unit_Of (C))
              or else Get_Bytes (Data, Pos, 2) /= To_U64 (Scale_Of (Unit_Of (C))) mod 65_536
            then
               return;
            end if;
         end;
      end loop;
      T.Test_Seed := H.Test_Seed;
      T.First_Tick := H.First_Tick;
      T.Last_Tick := H.Last_Tick;
      T.Count := H.Count;
      T.Over_Low := H.Over_Low;
      T.Over_High := H.Over_High;
      for I in 1 .. Natural (H.Count) loop
         for V of T.Samples (I) loop
            V := To_I64 (Get_Bytes (Data, Pos, 8));
         end loop;
      end loop;
      Status := Ok;
   end Decode;

end Ufo_Kern.Flight_Record;
