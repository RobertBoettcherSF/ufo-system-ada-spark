--  The flight record: the export file of one flight test (sister format,
--  docs/FORMAT-flight-record.md). The kernel builds and checks the bytes;
--  the host writes and reads files.
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;
with Ufo_Kern.Recorder; use Ufo_Kern.Recorder;

package Ufo_Kern.Flight_Record with SPARK_Mode, Pure is

   Format_Version : constant := 1;
   Header_Size    : constant := 80;
   Entry_Size     : constant := 20;   --  per channel: 16-byte name, unit code, scale exponent
   Table_Size     : constant := Channel_Count * Entry_Size;

   type Unit_Code is
     (Unit_Tick, Unit_Micrometre, Unit_Micrometre_Per_Tick, Unit_Micrometre_Per_Tick2,
      Unit_Micrometre_Per_S2, Unit_Q30, Unit_Q30_Rad_Per_Tick, Unit_Enum);

   function Unit_Of (C : Channel) return Unit_Code;
   function Name_Of (C : Channel) return String
     with Post => Name_Of'Result'Length in 1 .. 16;

   type Header is record
      World_Seed : U64;
      Test_Seed  : U64;
      Slot       : Slot_Index;
      First_Tick : Tick_Count;
      Last_Tick  : Tick_Count;
      Stop_Hash  : U64;          --  world hash when the record was exported
      Over_Low   : Test_Count;
      Over_High  : Test_Count;
      Count      : Test_Count;   --  samples
   end record;

   function Size_Of (Count : Test_Count) return Positive is
     (Header_Size + Table_Size + 8 * Channel_Count * Natural (Count) + 4)
     with Pre => Count <= Record_Capacity;

   procedure Encode (H : Header; T : Track; Data : out Byte_Array)
     with Pre => H.Count = T.Count and then T.Count <= Record_Capacity
                 and then Data'First = 1 and then Data'Length = Size_Of (T.Count);

   type Decode_Status is (Ok, Bad_Size, Bad_Magic, Bad_Version, Bad_Crc, Bad_Value);

   -- INV: Record_Roundtrip
   --  Decoding the bytes of Encode (H, T) gives Ok, the same header and the
   --  same samples.

   -- INV: Record_Checked
   --  A record with a wrong size, magic, version, channel table or any
   --  changed byte (CRC-32) is refused with its status; nothing is guessed.
   procedure Decode (Data : Byte_Array; H : out Header; T : out Track; Status : out Decode_Status)
     with Pre => Data'First = 1 and then Data'Length < 2**30;

end Ufo_Kern.Flight_Record;
