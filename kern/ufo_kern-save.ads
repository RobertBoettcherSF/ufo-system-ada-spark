--  Save format and state hash. The world is written as a fixed sequence of
--  64-bit little-endian integers (layout in docs/PLAN-flight-sim.md, 10.4).
--  The same bytes serve save files, network snapshots and the state hash.
with Ufo_Kern.Worlds; use Ufo_Kern.Worlds;

package Ufo_Kern.Save with SPARK_Mode, Pure is

   Magic          : constant := 16#5546_4F57_4F52_4C44#;
   Format_Version : constant := 1;

   Header_Values : constant := 8;   --  magic, version, tick, seed, generator, wind x/y/z
   Slot_Values   : constant := 31;
   Value_Count   : constant := Header_Values + Max_Slots * Slot_Values;
   Encoded_Size  : constant := 8 * Value_Count;

   subtype Encoded_World is Byte_Array (1 .. Encoded_Size);

   type Decode_Status is (Ok, Bad_Magic, Bad_Version, Bad_Value);

   procedure Encode (W : World; Data : out Encoded_World);

   -- INV: Roundtrip_Identity
   --  Decoding the bytes of Encode (W) gives Status = Ok and exactly W.

   -- INV: Format_Version_Checked
   --  Bytes with another magic or another format version are refused with
   --  Bad_Magic or Bad_Version; nothing is guessed or converted.

   -- INV: Bounds_Hold
   --  Every decoded value is checked against its range (Bad_Value, with the
   --  1-based value index in Bad_Index); a world with no occupied slot is
   --  refused too, and so is an attitude that is not of unit length
   --  (Ufo_Kern.Attitude.Is_Unit). Step keeps every value inside the same ranges.
   procedure Decode (Data      : Encoded_World;
                     W         : out World;
                     Status    : out Decode_Status;
                     Bad_Index : out Natural)
     with Post => (if Status = Ok then Bad_Index = 0 and then Occupied (W) >= 1
                   else Bad_Index in 1 .. Value_Count);
   --  On a refusal W is the world New_World (0, [1 => Human, others => Empty]).

   function World_Hash (W : World) return U64;
   --  FNV-1a over the bytes of Encode (W).

end Ufo_Kern.Save;
