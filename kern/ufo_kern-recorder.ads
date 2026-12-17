--  Flight-test telemetry, kept outside the World (a buffer of samples in
--  six slots would blow up every save and network snapshot). The host calls
--  Observe after every Step; because the samples follow from the seed and
--  the human commands, a replay recreates them exactly. A save may carry
--  the recorder as its own section (Encode, Decode, own magic and version).
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;
with Ufo_Kern.Worlds; use Ufo_Kern.Worlds;

package Ufo_Kern.Recorder with SPARK_Mode, Pure is

   Channel_Count : constant := 31;

   type Channel is
     (Ch_Tick, Ch_Pos_X, Ch_Pos_Y, Ch_Pos_Z, Ch_Vel_X, Ch_Vel_Y, Ch_Vel_Z,
      Ch_Hull_Acc_X, Ch_Hull_Acc_Y, Ch_Hull_Acc_Z,
      Ch_Felt_X, Ch_Felt_Y, Ch_Felt_Z, Ch_Felt_Peak, Ch_Felt_Edge, Ch_Head_Feet, Ch_Felt_Field,
      Ch_Att_W, Ch_Att_X, Ch_Att_Y, Ch_Att_Z, Ch_Rate_X, Ch_Rate_Y, Ch_Rate_Z,
      Ch_Ground_Speed, Ch_Airspeed, Ch_Altitude, Ch_Mode, Ch_Phase, Ch_Man_Kind, Ch_Man_Step);
   --  Units (docs/FORMAT-flight-record.md): tick; um; um per tick; velocity
   --  change per tick (um per tick**2); felt load in um per s**2 (Felt_Field
   --  stays 0 until M6); attitude Q30; rates Q30 rad per tick; ground speed
   --  and apparent airspeed (velocity minus wind) in um per tick; altitude
   --  of the enclosing sphere's lowest point above the sea in um; mode,
   --  phase and manoeuvre as enumeration positions; manoeuvre step in ticks.

   type Sample is array (Channel) of I64;
   type Sample_Array is array (1 .. Record_Capacity) of Sample;

   type Track is record
      Active     : Boolean;      --  the flight test is running
      Test_Seed  : U64;
      First_Tick : Tick_Count;   --  world tick at which the test started
      Last_Tick  : Tick_Count;   --  last world tick observed while running
      Count      : Test_Count;   --  samples stored (at most Record_Capacity)
      Peak       : I64;          --  largest felt load since the last sample
      Over_Low   : Test_Count;   --  ticks with felt load above Mark_Low (3 g)
      Over_High  : Test_Count;   --  ticks above Mark_High (9 g)
      Samples    : Sample_Array; --  unused entries are 0
   end record;

   type Recorder_Set is array (Slot_Index) of Track;

   Empty_Track : constant Track :=
     (Active => False, Test_Seed => 0, First_Tick => 0, Last_Tick => 0, Count => 0, Peak => 0,
      Over_Low => 0, Over_High => 0, Samples => [others => [others => 0]]);

   procedure Clear (R : out Recorder_Set);

   function Sample_Of (W : World; S : Slot_Index; Peak : I64) return Sample;

   procedure Observe (R : in out Recorder_Set; W : World);
   --  After each Step: a test that started in this step (Test_Ticks = 1)
   --  gets a fresh track; a running track counts the load markers, keeps
   --  the peak and appends a sample whenever the craft's sample counter
   --  passed the track's count; a stopped test makes its track inactive and
   --  keeps the data for the export.

   -- INV: Sample_Rate_Exact
   --  A track holds exactly one sample per Sample_Interval ticks of test:
   --  after N test ticks it has N / 16 samples, and their tick channels are
   --  First_Tick + 16, + 32, ...

   -- INV: Recorder_Bounded_Visible
   --  A track never holds more than Record_Capacity samples and never
   --  overwrites one: when the craft's sample counter reaches the capacity
   --  the World stops the test (event Recorder_Full, Manual, export ready).

   -- INV: Recorder_Matches_Replay
   --  Running straight through, or saving world and recorder in the middle
   --  of a flight test and loading both, gives the same recorder and hash.

   Magic          : constant := 16#5546_5245_434F_5244#;   --  "UFRECORD"
   Format_Version : constant := 1;
   Track_Header   : constant := 8;   --  values before the samples of a track

   function Encoded_Size (R : Recorder_Set) return Positive;
   --  8 * (2 + per slot Track_Header + Count * Channel_Count).

   procedure Encode (R : Recorder_Set; Data : out Byte_Array)
     with Pre => Data'First = 1 and then Data'Length = Encoded_Size (R);

   type Decode_Status is (Ok, Bad_Magic, Bad_Version, Bad_Size, Bad_Value);

   procedure Decode (Data : Byte_Array; R : out Recorder_Set; Status : out Decode_Status)
     with Pre => Data'First = 1 and then Data'Length < 2**30;
   --  On a refusal R is cleared.

   function Recorder_Hash (R : Recorder_Set) return U64;
   --  FNV-1a over the bytes of Encode (R).

end Ufo_Kern.Recorder;
