--  Save format and state hash. The world is written as a fixed sequence of
--  64-bit little-endian integers (layout in docs/PLAN-flight-sim.md, 10.4).
--  The same bytes serve save files, network snapshots and the state hash.
with Ufo_Kern.Worlds; use Ufo_Kern.Worlds;

package Ufo_Kern.Save with SPARK_Mode, Pure is

   Magic          : constant := 16#5546_4F57_4F52_4C44#;
   Format_Version : constant := 3;   --  3: M6 metric, warp bubble, reactor, transit mode, heat, hardening

   Header_Values : constant := 8;   --  magic, version, tick, seed, generator, wind x/y/z
   Slot_Values   : constant := 73;

   --  Position of each field inside a slot block (1-based). Value index of
   --  field F of slot S: Index (S, F). The order is the order of Encode.
   F_Kind         : constant := 1;
   F_AI_Profile   : constant := 2;
   F_Radius       : constant := 3;
   F_Shape        : constant := 4;
   F_Position     : constant := 5;    --  x, y, z
   F_Velocity     : constant := 8;
   F_Accel        : constant := 11;
   F_Demand       : constant := 14;
   F_Hull_Accel   : constant := 17;
   F_Attitude     : constant := 20;   --  w, x, y, z
   F_Rates        : constant := 24;
   F_Rate_Target  : constant := 27;
   F_Rate_Accel   : constant := 30;
   F_Hull         : constant := 33;
   F_Profile      : constant := 34;
   F_Mode         : constant := 35;
   F_Has_Dest     : constant := 36;
   F_Destination  : constant := 37;
   F_Dest_Kind    : constant := 40;
   F_Phase        : constant := 41;
   F_Test_Seed    : constant := 42;
   F_Test_Ticks   : constant := 43;
   F_Test_Samples : constant := 44;
   F_Export_Ready : constant := 45;
   F_Prog_Rng     : constant := 46;
   F_Man_Kind     : constant := 47;
   F_Man_Step     : constant := 48;
   F_Man_Par      : constant := 49;   --  four values
   F_Leader       : constant := 53;
   F_Place        : constant := 54;
   F_Leader_At    : constant := 55;
   F_Spacing      : constant := 56;
   F_Heading      : constant := 57;   --  x, y
   F_Low_Obs      : constant := 59;
   F_Detect_Range : constant := 60;
   F_Sensors      : constant := 61;   --  radar, infrared, optical
   F_Transit      : constant := 64;
   F_Warp_On      : constant := 65;
   F_Bubble_R     : constant := 66;
   F_Bubble_S     : constant := 67;
   F_Warp_T       : constant := 68;
   F_Reactor      : constant := 69;
   F_Hardening    : constant := 70;
   F_Hull_Heat    : constant := 71;
   F_Heat_Dmg_Acc : constant := 72;
   F_Clock_Lag    : constant := 73;
   Value_Count   : constant := Header_Values + Max_Slots * Slot_Values;
   Encoded_Size  : constant := 8 * Value_Count;

   function Index (S : Slot_Index; F : Positive) return Positive is
     (Header_Values + (Natural (S) - 1) * Slot_Values + F)
     with Pre => F <= Slot_Values;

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
   --  (Ufo_Kern.Attitude.Is_Unit), a heading that is not of unit length
   --  (same tolerance), a flight test without a manoeuvre, a radius that does not belong to a fixed-size hull
   --  shape (Ufo_Kern.Shapes), a motion-law acceleration above Accel_Max of the
   --  craft's profile, a height outside -Sea_Bound .. Sector_Top, and a
   --  formation entry that names the own slot or mixes "no leader" with a
   --  corner or spacing (or a leader without a corner or with a spacing
   --  below 1 m). Step keeps every value inside the same ranges.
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
