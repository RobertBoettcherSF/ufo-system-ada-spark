--  Kernel and base tests. Tests named Test_Inv_<Name> belong to the contract
--  "-- INV: <Name>" in a kern specification (see docs/kern-vertraege.md).
with Kern_Check; use Kern_Check;
with Ufo_Base; use Ufo_Base;
with Ufo_Base.Ints;
with Ufo_Base.Hash;
with Ufo_Base.Rng;
with Ufo_Base.Codec;
with Ufo_Base.Trig;
with Ufo_Kern.Sea;
with Ufo_Kern.Motion;
with Ufo_Kern.Crew;
with Ufo_Kern.Shapes;
with Ufo_Kern.Guidance;
with Ufo_Kern.Manoeuvres;
with Ufo_Kern.Formation;
with Ufo_Kern.Recorder;
with Ufo_Kern.Flight_Record;
with Ufo_Base.Crc32;
with Ufo_Kern; use Ufo_Kern;
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;
with Ufo_Kern.Worlds; use Ufo_Kern.Worlds;
with Ufo_Kern.Save; use Ufo_Kern.Save;
with Ufo_Kern.Attitude;
with Ufo_Kern.Commands; use Ufo_Kern.Commands;
with Ufo_Kern.Sim; use Ufo_Kern.Sim;
with Ufo_Kern.Music;
with Ufo_Kern.Stroke_Font;
with Ufo_Kern.Cockpit;
with Ufo_Kern.Metric;

procedure Kern_Tests is

   procedure Test_Base_Ints is
      use Ufo_Base.Ints;
   begin
      Start ("Base_Ints");
      Check (Floor_Div (7, 2) = 3, "7 / 2 rounds down to 3");
      Check (Floor_Div (-7, 2) = -4, "-7 / 2 rounds down to -4");
      Check (Floor_Div (-8, 2) = -4, "-8 / 2 is -4");
      Check (Floor_Div (-1, 64) = -1, "-1 / 64 rounds down to -1");
      Check (Isqrt (0) = 0, "isqrt 0");
      Check (Isqrt (15) = 3, "isqrt 15");
      Check (Isqrt (16) = 4, "isqrt 16");
      Check (Isqrt (2**62 - 1) = 2**31 - 1, "isqrt of the largest allowed input");
      Check (To_U64 (-1) = U64'Last, "-1 is all ones");
      Check (To_I64 (To_U64 (I64'First)) = I64'First, "round trip of the smallest value");
      Check (To_I64 (To_U64 (I64'Last)) = I64'Last, "round trip of the largest value");
   end Test_Base_Ints;

   procedure Test_Base_Hash is
      use Ufo_Base.Hash;
      Empty : constant Byte_Array (1 .. 0) := [others => 0];
      A     : constant Byte_Array := [1 => Character'Pos ('a')];
      U     : constant Byte_Array := [Character'Pos ('U'), Character'Pos ('F'), Character'Pos ('O')];
   begin
      Start ("Base_Hash");
      --  Values computed independently with the published FNV-1a 64 constants.
      Check (Of_Bytes (Empty) = 16#CBF2_9CE4_8422_2325#, "hash of no bytes");
      Check (Of_Bytes (A) = 16#AF63_DC4C_8601_EC8C#, "hash of 'a'");
      Check (Of_Bytes (U) = 16#622E_CA19_DB5E_FA77#, "hash of 'UFO'");
      Check (Hex (16#00AF_63DC_4C86_01EC#) = "00af63dc4c8601ec", "hex keeps leading zeros");
   end Test_Base_Hash;

   procedure Test_Base_Rng is
      S : U64 := 0;
      V : U64;
   begin
      Start ("Base_Rng");
      --  Values computed independently from the same algorithm description.
      Ufo_Base.Rng.Next (S, V);
      Check (V = 16#E220_A839_7B1D_CDAF#, "first value for state 0");
      Ufo_Base.Rng.Next (S, V);
      Check (V = 16#6E78_9E6A_A1B9_65F4#, "second value for state 0");
      Ufo_Base.Rng.Next (S, V);
      Check (V = 16#06C4_5D18_8009_454F#, "third value for state 0");
   end Test_Base_Rng;

   procedure Test_Base_Trig is
      use Ufo_Base.Trig;
      type Pair is record
         A, S : I64;
      end record;
      --  Reference values computed independently (double precision sine,
      --  rounded to Q30).
      Table : constant array (1 .. 13) of Pair :=
        [(0, 0), (1, 102_944), (4_096, 410_903_207), (8_192, 759_250_125),
         (12_345, 994_238_777), (16_384, 1_073_741_824), (20_000, 1_009_860_704),
         (32_768, 0), (40_000, -686_254_647), (49_152, -1_073_741_824),
         (65_535, -102_944), (-1, -102_944), (73_728, 759_250_125)];
      Ok : Boolean := True;
   begin
      Start ("Base_Trig");
      for P of Table loop
         Ok := Ok and then abs (Sin (P.A) - P.S) <= 16;
      end loop;
      Check (Ok, "sine within 16 Q30 units of the reference values");
      Check (abs (Cos (0) - Q30) <= 16 and then abs Cos (16_384) <= 16, "cosine is the shifted sine");
      Ok := True;
      for A in I64 range 0 .. 4_095 loop
         Ok := Ok and then Sin (A * 16) = -Sin ((-A) * 16) and then Sin (A * 16) = Sin (A * 16 + Turn);
      end loop;
      Check (Ok, "sine is odd and repeats every turn");
   end Test_Base_Trig;

   procedure Test_Base_Crc32 is
      use Ufo_Base.Crc32;
      Check_Text : constant String := "123456789";
      Data       : Byte_Array (1 .. Check_Text'Length);
      Empty      : constant Byte_Array (1 .. 0) := [others => 0];
   begin
      Start ("Base_Crc32");
      for I in Check_Text'Range loop
         Data (I) := Character'Pos (Check_Text (I));
      end loop;
      --  The standard check value of this CRC for the text 123456789.
      Check (Of_Bytes (Data) = 16#CBF4_3926#, "check value of 123456789");
      Check (Of_Bytes (Empty) = 0, "no bytes give 0");
   end Test_Base_Crc32;

   procedure Test_Base_Hypot is
      use Ufo_Base.Ints;
   begin
      Start ("Base_Hypot");
      Check (Hypot3 (3, 4, 0) = 5 and then Hypot3 (-2, 3, -6) = 7, "small exact cases");
      Check (Hypot3 (0, 0, 0) = 0, "zero vector");
      Check (abs (Hypot3 (2**52, 0, 0) - 2**52) <= 2**23, "large vector within the scaling error");
      Check (abs (Hypot3 (3 * 2**40, 4 * 2**40, 0) - 5 * 2**40) <= 2**12, "large 3-4-5 vector");
   end Test_Base_Hypot;

   procedure Test_Inv_Sea_Height_Pure is
      use Ufo_Kern.Sea;
      Same, Moves, Seeds : Boolean := True;
      Differs_In_Time, Differs_By_Seed : Boolean := False;
   begin
      Start ("Inv_Sea_Height_Pure");
      for I in I64 range 0 .. 199 loop
         declare
            X : constant Coord := I * 7_919_000 - 800_000_000;
            Y : constant Coord := 3_000_000 - I * 1_234_567;
            T : constant Tick_Count := I * 97;
            H : constant I64 := Height (42, X, Y, T);
         begin
            Same := Same and then Height (42, X, Y, T) = H;
            Differs_In_Time := Differs_In_Time or else Height (42, X, Y, T + 32) /= H;
            Differs_By_Seed := Differs_By_Seed or else Height (43 * 2**48 + 17, X, Y, T) /= H;
         end;
      end loop;
      Moves := Differs_In_Time;
      Seeds := Differs_By_Seed;
      Check (Same, "the same seed, place and tick give the same height");
      Check (Moves, "the sea moves with the ticks");
      Check (Seeds, "another seed gives another sea");
   end Test_Inv_Sea_Height_Pure;

   procedure Test_Inv_Sea_Height_Bounded is
      use Ufo_Kern.Sea;
      Inside : Boolean := True;
      Top    : I64 := 0;
      Seeds  : constant array (1 .. 3) of U64 := [0, 16#DEAD_BEEF_0042#, U64'Last];
   begin
      Start ("Inv_Sea_Height_Bounded");
      for S of Seeds loop
         for I in I64 range 0 .. 2_999 loop
            declare
               X : constant Coord := (if I mod 3 = 0 then Coord'First + I else I * 1_000_003);
               Y : constant Coord := (if I mod 5 = 0 then Coord'Last - I else (-I) * 777_001);
               T : constant Tick_Count := (if I mod 7 = 0 then Tick_Count'Last - I else I * 13);
               H : constant I64 := Height (S, X, Y, T);
            begin
               Inside := Inside and then abs H <= Sea_Bound;
               Top := I64'Max (Top, abs H);
            end;
         end loop;
      end loop;
      Check (Inside, "the sea height stays inside -Sea_Bound .. Sea_Bound, also at the sector edge and late ticks");
      Check (Top > 500_000, "the waves are really there (more than 0.5 m somewhere)");
   end Test_Inv_Sea_Height_Bounded;

   procedure Test_Base_Codec is
      use Ufo_Base.Codec;
      Buf : Byte_Array (1 .. 16) := [others => 0];
      P   : Positive := 1;
      X   : I64;
      Y   : U64;
   begin
      Start ("Base_Codec");
      Put_I64 (Buf, P, -2);
      Put_U64 (Buf, P, 16#0102_0304_0506_0708#);
      Check (P = 17, "two values take 16 bytes");
      Check (Buf (1) = 16#FE# and then Buf (8) = 16#FF#, "-2 is little-endian two's complement");
      Check (Buf (9) = 16#08# and then Buf (16) = 16#01#, "little-endian byte order");
      P := 1;
      Get_I64 (Buf, P, X);
      Get_U64 (Buf, P, Y);
      Check (X = -2 and then Y = 16#0102_0304_0506_0708#, "values read back");
   end Test_Base_Codec;

   --  A world with every field away from its start value.
   function Busy_World return World is
      W : World := New_World (16#DEAD_BEEF_0042#, [Human, AI, Empty, Human, Empty, AI]);
   begin
      W.Tick := 12_345;
      W.Rng_State := 16#FFFF_0000_1234_5678#;
      W.Slots (2).Ship.Position := (Coord'First, Coord'Last, -7);
      W.Slots (2).Ship.Velocity := (Speed'First, Speed'Last, 3);
      W.Slots (2).Ship.Demand := (1, -2, 3);
      W.Slots (2).Ship.Attitude := (0, Q_One, 0, 0);
      W.Slots (2).Ship.Rates := (Rate'First, 0, Rate'Last);
      W.Slots (4).Ship.Hull := 0;
      W.Slots (4).Ship.Mode := Auto;
      W.Slots (4).Ship.Has_Destination := True;
      W.Slots (4).Ship.Destination := (5, 6, 8);
      W.Slots (4).Ship.Dest_Kind := On_Surface;
      W.Slots (4).Ship.Phase := Landed;
      W.Slots (6).Ship.Mode := Flight_Test;
      W.Slots (6).Ship.Test_Seed := U64'Last;
      W.Slots (6).Ship.Test_Ticks := Test_Count'Last;
      W.Slots (6).Ship.Test_Samples := 3;
      W.Slots (6).Ship.Export_Ready := True;
      W.Slots (6).Ship.Prog_Rng := 16#0123_4567_89AB_CDEF#;
      W.Slots (6).Ship.Man_Kind := Manoeuvre_Kind'Last;
      W.Slots (6).Ship.Man_Step := 77;
      W.Slots (6).Ship.Man_Par := [0, 1, 65_534, 65_535];
      W.Slots (6).Ship.Profile := Test_Profile;
      W.Slots (2).Ship.Profile := Test_Profile;
      W.Slots (2).Ship.Accel_State := (-28_800, 0, 28_800);
      W.Slots (2).Ship.Hull_Accel := (Delta_V'Last, Delta_V'First, 9);
      W.Slots (2).Ship.Rate_Target := (Rate'Last, -5, 0);
      W.Slots (2).Ship.Rate_Accel := (Rate_Delta'First, 1, Rate_Delta'Last);
      W.Slots (2).Ship.Shape := Hull_Shape'Last;
      W.Slots (2).Ship.Radius := 4_000_000;
      W.Slots (1).Ship.Shape := Sphere;
      W.Slots (1).Ship.Radius := 30_000_000;
      W.Slots (2).Ship.Heading_X := 0;
      W.Slots (2).Ship.Heading_Y := -Q_One;
      W.Slots (2).Ship.Low_Observability := True;
      W.Slots (2).Ship.Detection_Range := Detection_Distance'Last;
      W.Slots (2).Ship.Sensors := [Radar => Normal, Infrared => Invisible, Optical => Glitch];
      W.Slots (4).Ship.Leader := 1;
      W.Slots (4).Ship.Place := Rear;
      W.Slots (4).Ship.Leader_At := At_Front;
      W.Slots (4).Ship.Spacing := Spacing_Range'Last;
      W.Slots (6).Profile := Follow;
      return W;
   end Busy_World;

   procedure Put_Value (Data : in out Encoded_World; Index : Positive; V : I64) is
      P : Positive := (Index - 1) * 8 + 1;
   begin
      Ufo_Base.Codec.Put_I64 (Data, P, V);
   end Put_Value;

   procedure Test_Inv_Roundtrip_Identity is
      W, Back : World;
      Data    : Encoded_World;
      St      : Decode_Status;
      Bad     : Natural;
   begin
      Start ("Inv_Roundtrip_Identity");
      for Variant in 1 .. 2 loop
         W := (if Variant = 1 then New_World (1, [others => Human]) else Busy_World);
         Encode (W, Data);
         Decode (Data, Back, St, Bad);
         Check (St = Ok and then Bad = 0, "decode accepts encoded bytes");
         Check (Back = W, "decoded world equals the original");
         Check (World_Hash (Back) = World_Hash (W), "hash survives the round trip");
      end loop;
      Check (World_Hash (Busy_World) /= World_Hash (New_World (16#DEAD_BEEF_0042#, [Human, AI, Empty, Human, Empty, AI])),
             "the hash sees state changes");
      Check (World_Hash (New_World (1, [others => Human])) /= World_Hash (New_World (2, [others => Human])),
             "the hash sees the seed");
   end Test_Inv_Roundtrip_Identity;

   procedure Test_Inv_Format_Version_Checked is
      W    : World;
      Data : Encoded_World;
      St   : Decode_Status;
      Bad  : Natural;
   begin
      Start ("Inv_Format_Version_Checked");
      Encode (Busy_World, Data);
      Put_Value (Data, 2, Format_Version + 1);
      Decode (Data, W, St, Bad);
      Check (St = Bad_Version and then Bad = 2, "a newer version is refused");
      Check (W = New_World (0, [1 => Human, others => Empty]), "refusal gives the documented empty world");
      Put_Value (Data, 2, Format_Version - 1);
      Decode (Data, W, St, Bad);
      Check (St = Bad_Version, "an older version is refused");
      Put_Value (Data, 2, 1);
      Decode (Data, W, St, Bad);
      Check (St = Bad_Version and then Bad = 2, "version 1 saves (before M3) are refused, not converted");
      Encode (Busy_World, Data);
      Data (1) := Data (1) xor 1;
      Decode (Data, W, St, Bad);
      Check (St = Bad_Magic and then Bad = 1, "a wrong magic is refused");
   end Test_Inv_Format_Version_Checked;

   procedure Test_Inv_Bounds_Hold is
      W    : World;
      Data : Encoded_World;
      St   : Decode_Status;
      Bad  : Natural;
      Hull_1  : constant Positive := Index (1, F_Hull);
      Pos_X_2 : constant Positive := Index (2, F_Position);

      --  Encodes Busy_World, writes V at index I and expects the refusal
      --  of that value at I.
      procedure Refused_At (I : Positive; V : I64; What : String) is
      begin
         Encode (Busy_World, Data);
         Put_Value (Data, I, V);
         Decode (Data, W, St, Bad);
         Check (St = Bad_Value and then Bad = I, What);
      end Refused_At;
   begin
      Start ("Inv_Bounds_Hold");
      Encode (Busy_World, Data);
      Put_Value (Data, Hull_1, 101);
      Decode (Data, W, St, Bad);
      Check (St = Bad_Value and then Bad = Hull_1, "hull above 100 is refused at its index");
      Encode (Busy_World, Data);
      Put_Value (Data, Pos_X_2, Position_Limit);
      Put_Value (Data, Hull_1, -1);
      Decode (Data, W, St, Bad);
      Check (St = Bad_Value and then Bad = Hull_1, "the first bad value is reported");
      Encode (Busy_World, Data);
      Put_Value (Data, Pos_X_2, Position_Limit);
      Decode (Data, W, St, Bad);
      Check (St = Bad_Value and then Bad = Pos_X_2, "position outside the sector is refused");
      Encode (Busy_World, Data);
      for S in 0 .. Max_Slots - 1 loop
         Put_Value (Data, Header_Values + S * Slot_Values + 1, 0);
      end loop;
      Decode (Data, W, St, Bad);
      Check (St = Bad_Value and then Bad = Header_Values + 1, "a world without any occupied slot is refused");
      Encode (Busy_World, Data);
      Put_Value (Data, Header_Values + 1, 3);
      Decode (Data, W, St, Bad);
      Check (St = Bad_Value and then Bad = Header_Values + 1, "an unknown controller kind is refused");
      Encode (Busy_World, Data);
      Put_Value (Data, Index (1, F_Attitude), Q_One / 2);
      Decode (Data, W, St, Bad);
      Check (St = Bad_Value and then Bad = Index (1, F_Attitude), "an attitude that is not of unit length is refused");
      Refused_At (Index (1, F_Accel), 4_801, "an acceleration above Accel_Max of the Standard profile is refused");
      Refused_At (Index (2, F_Radius), 4_000_001, "a radius that does not belong to a fixed-size shape is refused");
      Refused_At (Index (6, F_Man_Kind), 0, "a flight test without a manoeuvre is refused");
      Refused_At (Index (3, F_Shape), Hull_Shape'Pos (Hull_Shape'Last) + 1, "an unknown hull shape is refused");
      Refused_At (Index (1, F_Position) + 2, Sector_Top + 1, "a height above the sector top is refused");
      Refused_At (Index (1, F_Position) + 2, -Sea_Bound - 1, "a height below any sea is refused");
      Refused_At (Index (2, F_Accel) + 1, Accel'Last + 1, "a motion-law acceleration out of range is refused");
      Refused_At (Index (6, F_Man_Par) + 3, 65_536, "a manoeuvre parameter above 65535 is refused");
      Refused_At (Index (1, F_Sensors) + 1, 4, "an unknown sensor response is refused");
      Refused_At (Index (2, F_Heading), Q_One / 2, "a heading that is not of unit length is refused");
      Refused_At (Index (4, F_Leader), 4, "a craft cannot lead its own formation");
      Encode (Busy_World, Data);
      Put_Value (Data, Index (1, F_Spacing), 5_000_000);
      Decode (Data, W, St, Bad);
      Check (St = Bad_Value and then Bad = Index (1, F_Leader), "a spacing without a leader is refused at the leader index");
      Encode (Busy_World, Data);
      Put_Value (Data, Index (4, F_Spacing), 999_999);
      Decode (Data, W, St, Bad);
      Check (St = Bad_Value and then Bad = Index (4, F_Leader), "a spacing below 1 m is refused");
      declare
         E : Event_List;
      begin
         W := New_World (3, [1 => Human, others => Empty]);
         W.Slots (1).Ship.Position := (Coord'Last - 10, Coord'First + 10, 500_000_000);
         W.Slots (1).Ship.Velocity := (1_000, -1_000, 0);
         W.Slots (1).Ship.Demand := (1_000, -1_000, 0);
         Step (W, [1 .. 0 => (1, Noop, 0, 0, 0, 0)], E);
         Check (W.Slots (1).Ship.Position = (Coord'First + 989, Coord'Last - 989, 500_000_000),
                "leaving the sector on one side enters it on the other");
      end;
   end Test_Inv_Bounds_Hold;

   procedure Test_Inv_Attitude_Unit_Length is
      use Ufo_Kern.Attitude;
      Q  : Quat := Identity;
      Ok : Boolean := True;
   begin
      Start ("Inv_Attitude_Unit_Length");
      for I in 1 .. 1_000_000 loop
         Integrate (Q, (Rate_Limit, -(Rate_Limit / 3), 12_345));
         Ok := Ok and then Is_Unit (Q);
      end loop;
      Check (Ok, "unit length held for one million ticks at the rate limit");
      Check (abs (Norm_Squared (Q) - Unit_Squared) <= 2**33, "final error is well inside the tolerance");
      Q := Identity;
      for I in 1 .. 1_000 loop
         Integrate (Q, (0, 0, 0));
      end loop;
      Check (Q = Identity, "zero rates leave the attitude unchanged");
   end Test_Inv_Attitude_Unit_Length;

   procedure Test_Attitude_Quarter_Turn is
      use Ufo_Kern.Attitude;
      Q : Quat := Identity;
      V : Speed_Vec;
      --  pi/2 spread over 64 ticks, in Q30 radians per tick.
      Yaw : constant Rate := 26_353_589;
   begin
      Start ("Attitude_Quarter_Turn");
      V := To_World (Identity, (1_000_000, -2, 3));
      Check (V = (1_000_000, -2, 3), "identity leaves vectors unchanged");
      for I in 1 .. 64 loop
         Integrate (Q, (0, 0, Yaw));
      end loop;
      V := To_World (Q, (1_000_000, 0, 0));
      Check (abs V.X <= 200 and then abs (V.Y - 1_000_000) <= 200 and then abs V.Z <= 2,
             "a quarter yaw turns craft +X into world +Y");
      V := To_World (Q, (0, 0, 1_000_000));
      Check (abs V.X <= 2 and then abs V.Y <= 2 and then abs (V.Z - 1_000_000) <= 2,
             "yaw leaves the vertical axis alone");
      V := To_World (Q, (Demand_Limit, Demand_Limit, Demand_Limit));
      Check (abs (V.X * V.X + V.Y * V.Y + V.Z * V.Z - 3 * Demand_Limit**2) <= 2**34,
             "rotation keeps the length of the largest demand");
   end Test_Attitude_Quarter_Turn;

   function Cmd (Slot : I64; Kind : Command_Kind; P1, P2, P3, P4 : I64 := 0) return Command is
     (Slot => Slot, Kind => Kind, P1 => P1, P2 => P2, P3 => P3, P4 => P4);

   No_Commands : constant Command_List (1 .. 0) := [others => Cmd (1, Noop)];

   procedure Steps (W : in out World; N : Natural) is
      E : Event_List;
   begin
      for I in 1 .. N loop
         Step (W, No_Commands, E);
      end loop;
   end Steps;

   type Timed is record
      Tick : Tick_Count;
      C    : Command;
   end record;
   type Script is array (Positive range <>) of Timed;

   --  Runs W up to tick Last_Tick, giving each scripted command at its tick.
   procedure Run (W : in out World; S : Script; Last_Tick : Tick_Count) is
      E : Event_List;
   begin
      while W.Tick < Last_Tick loop
         declare
            N    : Natural := 0;
            List : Command_List (1 .. Max_Commands);
         begin
            for T of S loop
               if T.Tick = W.Tick then
                  N := N + 1;
                  List (N) := T.C;
               end if;
            end loop;
            Step (W, List (1 .. N), E);
         end;
      end loop;
   end Run;

   --  A busy run: flying, turning, a refused command, an AI slot, a flight
   --  test, a destination and Auto there and back.
   Flight : constant Script :=
     [(0, Cmd (1, Set_Translation, 50_000, 0, 1_000)),
      (0, Cmd (2, Set_Rotation, 0, 0, 30_000)),
      (5, Cmd (1, Set_Rotation, 1_000, 2_000, 3_000)),
      (9, Cmd (3, Set_Translation, 5, 5, 5)),
      (20, Cmd (1, Toggle_Flight_Test)),
      (40, Cmd (2, Set_Slot_Controller, 2)),
      (60, Cmd (1, Toggle_Flight_Test)),
      (61, Cmd (1, Set_Destination, 1_000_000, 2_000_000, 0, 1)),
      (62, Cmd (1, Toggle_Auto)),
      (63, Cmd (1, Set_Translation, 1, 1, 1)),
      (100, Cmd (1, Toggle_Auto)),
      (101, Cmd (1, Set_Translation, -70_000, 20_000, 0)),
      (150, Cmd (4, Toggle_Flight_Test)),
      (151, Cmd (2, Set_Slot_Controller, 1)),
      (152, Cmd (2, Set_Translation, 0, 9_000, 0)),
      (200, Cmd (4, Toggle_Flight_Test)),
      (250, Cmd (1, Hold_Station))];

   Flight_Kinds : constant Kind_Array := [Human, Human, Empty, Human, Empty, AI];

   procedure Test_Inv_Tick_Is_Exact is
      W  : World := New_World (9, [1 => Human, others => Empty]);
      X0 : constant Coord := W.Slots (1).Ship.Position.X;
      E  : Event_List;
      Exact : Boolean := True;
      Sum   : I64 := 0;
   begin
      Start ("Inv_Tick_Is_Exact");
      Step (W, [Cmd (1, Set_Translation, 1_000, 0, -7)], E);
      Check (W.Tick = 1, "one step is one tick");
      Sum := W.Slots (1).Ship.Velocity.X;
      for I in 2 .. Ticks_Per_Second loop
         declare
            P : constant Position_Vec := W.Slots (1).Ship.Position;
         begin
            Step (W, No_Commands, E);
            Sum := Sum + W.Slots (1).Ship.Velocity.X;
            Exact := Exact and then W.Slots (1).Ship.Position.X = P.X + W.Slots (1).Ship.Velocity.X
              and then W.Slots (1).Ship.Position.Y = P.Y + W.Slots (1).Ship.Velocity.Y
              and then W.Slots (1).Ship.Position.Z = P.Z + W.Slots (1).Ship.Velocity.Z;
         end;
      end loop;
      Check (W.Tick = Ticks_Per_Second, "64 steps are one second");
      Check (Exact, "every tick moves every axis by exactly the velocity of that tick");
      Check (W.Slots (1).Ship.Position.X = X0 + Sum, "the way is the sum of the velocities");
      Check (W.Slots (1).Ship.Velocity = (1_000, 0, -7), "the velocity has reached the wanted one");
      Check (W.Seed = 9, "the seed never changes");
   end Test_Inv_Tick_Is_Exact;

   procedure Test_Inv_Command_Order is
      A, B   : World := New_World (5, [Human, Human, Empty, Empty, Empty, Empty]);
      EA, EB : Event_List;
   begin
      Start ("Inv_Command_Order");
      Step (A, [Cmd (2, Set_Translation, 9, 0, 0), Cmd (1, Set_Translation, 1, 0, 0),
                Cmd (7, Noop), Cmd (1, Set_Rotation, 0, 0, 5)], EA);
      Step (B, [Cmd (1, Set_Translation, 1, 0, 0), Cmd (7, Noop), Cmd (1, Set_Rotation, 0, 0, 5),
                Cmd (2, Set_Translation, 9, 0, 0)], EB);
      Check (A = B and then World_Hash (A) = World_Hash (B), "interleaving of slots does not matter");
      Check (EA = EB, "events come out in the same order");
      Check (EA.Count = 4 and then EA.Items (1).Reason = Bad_Slot and then EA.Items (2).Slot = 1
             and then EA.Items (4).Slot = 2, "bad slot first, then slot 1, then slot 2");
      Step (A, [Cmd (1, Set_Translation, 3, 0, 0), Cmd (1, Set_Translation, 4, 0, 0)], EA);
      Check (A.Slots (1).Ship.Demand.X = 4, "inside a slot the later command wins");
   end Test_Inv_Command_Order;

   --  True when stepping W with C gives the same world as an empty step and
   --  one event with the expected reason.
   function Refuses (W : World; C : Command; Why : Refusal) return Boolean is
      A  : World := W;
      B  : World := W;
      E  : Event_List;
      E0 : Event_List;
   begin
      Step (A, [C], E);
      Step (B, No_Commands, E0);
      return A = B and then E.Count = E0.Count + 1
        and then (for some I in 1 .. E.Count => E.Items (I).Reason = Why
                    and then E.Items (I).Kind = C.Kind and then E.Items (I).Source = From_Human);
   end Refuses;

   procedure Test_Inv_Interlock_Refuses_Cleanly is
      W : World := New_World (11, [Human, AI, Empty, Empty, Empty, Empty]);
      E : Event_List;
   begin
      Start ("Inv_Interlock_Refuses_Cleanly");
      Check (Refuses (W, Cmd (0, Noop), Bad_Slot), "slot 0");
      Check (Refuses (W, Cmd (7, Noop), Bad_Slot), "slot 7");
      Check (Refuses (W, Cmd (3, Set_Translation, 1, 1, 1), Empty_Slot), "empty slot");
      Check (Refuses (W, Cmd (2, Set_Translation, 1, 1, 1), Wrong_Controller), "a human cannot steer an AI slot");
      Check (Refuses (W, Cmd (1, Set_Translation, Demand_Limit + 1, 0, 0), Out_Of_Range), "translation too fast");
      Check (Refuses (W, Cmd (1, Set_Translation, 3_000_000, 3_000_000, 3_000_000), Out_Of_Range),
             "translation above the speed limit of the profile");
      Check (Refuses (W, Cmd (1, Set_Rotation, 0, -2**25 - 1, 0), Out_Of_Range), "rotation too fast");
      Check (Refuses (W, Cmd (1, Set_Performance, 3), Out_Of_Range), "unknown profile");
      Check (Refuses (W, Cmd (1, Set_Destination, Position_Limit, 0, 0, 0), Out_Of_Range), "destination outside");
      Check (Refuses (W, Cmd (1, Set_Destination, 0, 0, 0, 2), Out_Of_Range), "unknown destination kind");
      Check (Refuses (W, Cmd (1, Set_Slot_Controller, 3), Out_Of_Range), "unknown controller kind");
      Check (Refuses (W, Cmd (1, Toggle_Auto), No_Destination), "Auto without destination");
      Step (W, [Cmd (2, Set_Slot_Controller, 0)], E);
      Check (Refuses (W, Cmd (1, Set_Slot_Controller, 0), Last_Occupied_Slot), "the last pilot cannot leave");
      Check (Refuses (W, Cmd (1, Set_Destination, 0, 0, 5, 1), Out_Of_Range), "a sea destination lies at height 0");
      Check (Refuses (W, Cmd (1, Set_Destination, 0, 0, 9_999_999, 0), Out_Of_Range), "an air destination is at least 10 m up");
      Step (W, [Cmd (1, Set_Destination, 0, 0, 500_000_000, 0), Cmd (1, Toggle_Auto)], E);
      Check (Refuses (W, Cmd (1, Set_Translation, 1, 0, 0), Computer_Has_Control), "no stick input in Auto");
      Check (Refuses (W, Cmd (1, Set_Rotation, 1, 0, 0), Computer_Has_Control), "no turning in Auto");
      Check (Refuses (W, Cmd (1, Hold_Station), Computer_Has_Control), "no hold in Auto");
      Check (Refuses (W, Cmd (1, Set_Performance, 1), Computer_Has_Control), "no profile change in Auto");
      Check (Refuses (W, Cmd (1, Toggle_Flight_Test), Mode_Busy), "no flight test during Auto");
      Step (W, [Cmd (1, Toggle_Auto), Cmd (1, Toggle_Flight_Test)], E);
      Check (Refuses (W, Cmd (1, Toggle_Auto), Mode_Busy), "no Auto during a flight test");
      Check (Refuses (W, Cmd (1, Set_Destination, 0, 0, 0, 0), Mode_Busy), "no destination during a flight test");
      Check (Validate (W, Cmd (1, Set_Slot_Controller, 2), From_AI) = Wrong_Controller,
             "computer pilots cannot change controllers");
   end Test_Inv_Interlock_Refuses_Cleanly;

   procedure Test_Inv_No_Aero_Force is
      Calm  : World := New_World (21, [Human, AI, Empty, Empty, Empty, Empty]);
      Windy : World := Calm;
      Storm : World := Calm;
      Same  : Boolean := True;
      E     : Event_List;
      S     : constant Script :=
        [(0, Cmd (1, Set_Translation, 2_000_000, -500_000, 30_000)),
         (0, Cmd (1, Set_Rotation, 1_000_000, 0, -3_000_000)),
         (200, Cmd (1, Hold_Station)),
         (400, Cmd (1, Set_Translation, 0, 0, -1_000_000))];
   begin
      Start ("Inv_No_Aero_Force");
      Calm.Wind := (0, 0, 0);
      Windy.Wind := (Default_Wind_X, 0, 0);
      Storm.Wind := (Speed'Last, Speed'First, 77);
      for T in Tick_Count range 1 .. 600 loop
         Run (Calm, S, T);
         Run (Windy, S, T);
         Run (Storm, S, T);
         Same := Same and then Calm.Slots = Windy.Slots and then Calm.Slots = Storm.Slots;
      end loop;
      Check (Same, "calm, 120-knot headwind and storm give the same craft states at every tick");
      Step (Windy, No_Commands, E);
      Check (Windy.Wind = (Default_Wind_X, 0, 0), "the wind itself stays as set");
   end Test_Inv_No_Aero_Force;

   procedure Test_Inv_Hold_Against_Wind is
      W    : World := New_World (23, [1 => Human, others => Empty]);
      Rest : Boolean := False;
      Kept : Boolean := True;
      P    : Position_Vec;
   begin
      Start ("Inv_Hold_Against_Wind");
      Check (W.Wind.X = Default_Wind_X, "a new world has the 120-knot headwind along -X");
      Run (W, [(0, Cmd (1, Set_Translation, 4_000_000, 0, 0)),
               (1_200, Cmd (1, Hold_Station))], 1_200);
      Check (W.Slots (1).Ship.Velocity.X = 4_000_000, "the craft flies steadily into the wind");
      for T in Tick_Count range 1_201 .. 2_600 loop
         Run (W, [(1_200, Cmd (1, Hold_Station))], T);
         if not Rest and then W.Slots (1).Ship.Velocity = Zero_Speed
           and then W.Slots (1).Ship.Accel_State = (0, 0, 0)
         then
            Rest := True;
            P := W.Slots (1).Ship.Position;
         elsif Rest then
            Kept := Kept and then W.Slots (1).Ship.Position = P;
         end if;
      end loop;
      Check (Rest, "Hold_Station brings the craft to rest");
      Check (Kept, "after that the position stays exactly the same against the wind");
   end Test_Inv_Hold_Against_Wind;

   procedure Test_Inv_Velocity_Continuity is
      use Ufo_Kern.Motion;
      Ok  : Boolean := True;
      Rng : U64 := 99;
      R   : U64;
      E   : Event_List;
   begin
      Start ("Inv_Velocity_Continuity");
      for P in Performance loop
         declare
            W : World := New_World (31, [1 => Human, others => Empty]);
            L : constant Limits := Limits_Of (P);
         begin
            W.Slots (1).Ship.Profile := P;
            W.Slots (1).Ship.Position.Z := 60_000_000_000;
            for T in 1 .. 4_000 loop
               declare
                  Old : constant Craft := W.Slots (1).Ship;
                  N   : I64;
                  Cs  : Command_List (1 .. 1);
                  Has : Boolean := False;
               begin
                  if T mod 97 = 1 then
                     Ufo_Base.Rng.Next (Rng, R);
                     N := Ufo_Base.Ints.To_I64 (R mod 2**20) * (L.Max_Speed / 2**20) / 2;
                     Cs (1) := Cmd (1, Set_Translation, N, -N / 3, (if T mod 194 = 1 then N else -N));
                     Has := True;
                  end if;
                  if Has then
                     Step (W, Cs, E);
                  else
                     Step (W, No_Commands, E);
                  end if;
                  declare
                     C : Craft renames W.Slots (1).Ship;
                  begin
                     Ok := Ok
                       and then abs (C.Velocity.X - Old.Velocity.X) <= L.Accel_Max
                       and then abs (C.Velocity.Y - Old.Velocity.Y) <= L.Accel_Max
                       and then abs (C.Velocity.Z - Old.Velocity.Z) <= L.Accel_Max
                       and then abs (C.Accel_State.X - Old.Accel_State.X) <= L.Jerk
                       and then abs (C.Accel_State.Y - Old.Accel_State.Y) <= L.Jerk
                       and then abs (C.Accel_State.Z - Old.Accel_State.Z) <= L.Jerk
                       and then C.Hull_Accel = (C.Velocity.X - Old.Velocity.X, C.Velocity.Y - Old.Velocity.Y,
                                                C.Velocity.Z - Old.Velocity.Z);
                  end;
               end;
            end loop;
         end;
      end loop;
      Check (Ok, "4000 ticks of random wanted velocities in both profiles: limits of acceleration and jerk hold");
   end Test_Inv_Velocity_Continuity;

   procedure Test_Inv_Arrives_Exactly is
      use Ufo_Kern.Motion;
      Ok   : Boolean := True;
      Late : Boolean := False;
      Rng  : U64 := 7;
      R    : U64;
   begin
      Start ("Inv_Arrives_Exactly");
      for P in Performance loop
         declare
            L : constant Limits := Limits_Of (P);
         begin
            for I in 1 .. 300 loop
               Ufo_Base.Rng.Next (Rng, R);
               declare
                  V0     : constant I64 := Ufo_Base.Ints.To_I64 (R mod 2**27) - 2**26;
                  Wanted : constant I64 :=
                    (if I mod 3 = 0 then V0 + I64 (I) else Ufo_Base.Ints.To_I64 ((R / 2**32) mod 2**27) - 2**26);
                  Bound  : constant I64 := abs (Wanted - V0) / L.Accel_Max + 2 * L.Accel_Max / L.Jerk + 3;
                  V      : I64 := V0;
                  A      : I64 := 0;
                  Ticks  : I64 := 0;
               begin
                  while not (V = Wanted and then A = 0) and then Ticks <= Bound loop
                     A := Next_Accel (V, A, Wanted, L);
                     V := V + A;
                     Ticks := Ticks + 1;
                     Ok := Ok and then (if Wanted >= V0 then V in V0 .. Wanted else V in Wanted .. V0);
                  end loop;
                  Late := Late or else Ticks > Bound;
               end;
            end loop;
         end;
      end loop;
      Check (Ok, "the velocity never passes the wanted one");
      Check (not Late, "it arrives exactly, with acceleration 0, within the tick bound");
   end Test_Inv_Arrives_Exactly;

   procedure Test_Inv_Rate_Continuity is
      use Ufo_Kern.Motion;
      W    : World := New_World (37, [1 => Human, others => Empty]);
      Ok   : Boolean := True;
      Turn : constant I64 := Limits_Of (Standard_Profile).Turn_Accel;
      E    : Event_List;
      Cs   : constant Command_List := [Cmd (1, Set_Rotation, 2**25, -2**24, 12_345)];
   begin
      Start ("Inv_Rate_Continuity");
      Step (W, Cs, E);
      for T in 1 .. 200 loop
         declare
            Old : constant Craft := W.Slots (1).Ship;
         begin
            Step (W, No_Commands, E);
            declare
               C : Craft renames W.Slots (1).Ship;
            begin
               Ok := Ok and then abs (C.Rates.X - Old.Rates.X) <= Turn
                 and then abs (C.Rates.Y - Old.Rates.Y) <= Turn
                 and then abs (C.Rates.Z - Old.Rates.Z) <= Turn
                 and then C.Rate_Accel = (C.Rates.X - Old.Rates.X, C.Rates.Y - Old.Rates.Y, C.Rates.Z - Old.Rates.Z);
            end;
         end;
      end loop;
      Check (Ok, "each turn rate changes by at most Turn_Accel per tick");
      Check (W.Slots (1).Ship.Rates = (2**25, -2**24, 12_345), "the rates reach their targets exactly");
      Check (W.Slots (1).Ship.Velocity = Zero_Speed, "turning does not move the craft");
   end Test_Inv_Rate_Continuity;

   function Count_Events (E : Event_List; What : Event_Kind) return Natural is
      N : Natural := 0;
   begin
      for I in 1 .. E.Count loop
         if E.Items (I).What = What then
            N := N + 1;
         end if;
      end loop;
      return N;
   end Count_Events;

   procedure Test_Inv_Contact_Is_An_Event is
      W        : World := New_World (51, [1 => Human, others => Empty]);
      E        : Event_List;
      Quiet    : Boolean := True;
      Touched  : Boolean := False;
      Sea_Ok   : Boolean := False;
   begin
      Start ("Inv_Contact_Is_An_Event");
      W.Slots (1).Ship.Position.Z := 20_000_000;
      W.Slots (1).Ship.Velocity := (0, 0, -156_250);   --  10 m/s down
      W.Slots (1).Ship.Demand := (0, 0, -156_250);
      for T in 1 .. 400 loop
         declare
            Before : constant Craft := W.Slots (1).Ship;
         begin
            Step (W, No_Commands, E);
            if Count_Events (E, Surface_Contact) = 0 then
               Quiet := Quiet and then E.Count = 0;
            elsif not Touched then
               Touched := True;
               declare
                  C   : Craft renames W.Slots (1).Ship;
                  Sea : constant I64 :=
                    Ufo_Kern.Sea.Height (W.Seed, C.Position.X, C.Position.Y, W.Tick);
               begin
                  Sea_Ok := Count_Events (E, Surface_Contact) = 1 and then E.Count = 1
                    and then E.Items (1).Value = 10 and then E.Items (1).Slot = 1
                    and then C.Position.Z = Sea + C.Radius
                    and then C.Velocity.Z = 78_125 and then C.Accel_State.Z = 0
                    and then C.Hull = Before.Hull - 10
                    and then C.Hull_Accel.Z = 78_125 - Before.Velocity.Z;
               end;
            end if;
         end;
      end loop;
      Check (Touched, "a craft falling at 10 m/s reaches the sea");
      Check (Sea_Ok, "it sits on the sea, bounces up at 5 m/s, loses 10 hull points, one event with the damage");
      Check (Quiet, "ticks without contact give no events");
      W := New_World (52, [1 => Human, others => Empty]);
      W.Slots (1).Ship.Position.Z := Sector_Top - Ufo_Kern.Shapes.Default_Radius - 100;
      W.Slots (1).Ship.Velocity := (0, 0, 60);
      W.Slots (1).Ship.Demand := (0, 0, 60);
      Step (W, No_Commands, E);
      Check (Count_Events (E, Top_Contact) = 0, "no contact while the way fits");
      Step (W, No_Commands, E);
      Check (Count_Events (E, Top_Contact) = 1 and then E.Count = 1 and then E.Items (1).Value = 0,
             "touching the top gives one event without damage");
      Check (W.Slots (1).Ship.Position.Z = Sector_Top - Ufo_Kern.Shapes.Default_Radius and then W.Slots (1).Ship.Velocity.Z = 0
             and then W.Slots (1).Ship.Hull = 100, "the craft stays below the top, stops rising, no damage");
   end Test_Inv_Contact_Is_An_Event;

   procedure Test_Inv_Destroyed_Is_Final is
      W      : World := New_World (53, [Human, AI, Empty, Empty, Empty, Empty]);
      E      : Event_List;
      Crash  : Craft;
      Same   : Boolean := True;
      Refuse : Boolean := True;
      Cs     : constant Command_List :=
        [Cmd (1, Set_Translation, 1_000, 0, 0), Cmd (1, Set_Rotation, 5, 0, 0), Cmd (1, Hold_Station),
         Cmd (1, Toggle_Flight_Test), Cmd (1, Set_Destination, 0, 0, 0, 1), Cmd (1, Toggle_Auto),
         Cmd (1, Set_Performance, 1)];
   begin
      Start ("Inv_Destroyed_Is_Final");
      W.Slots (1).Ship.Position.Z := 5_000_000;
      W.Slots (1).Ship.Velocity := (100, 0, -3_125_000);   --  200 m/s down
      W.Slots (1).Ship.Demand := (100, 0, -3_125_000);
      W.Slots (1).Ship.Rates := (1_000, 0, 0);
      W.Slots (1).Ship.Rate_Target := (1_000, 0, 0);
      Step (W, [Cmd (1, Toggle_Flight_Test)], E);
      Crash := W.Slots (1).Ship;
      Check (Is_Destroyed (Crash) and then Count_Events (E, Craft_Destroyed) = 1
             and then Count_Events (E, Surface_Contact) = 1, "a crash at 200 m/s destroys the craft, with two events");
      Check (Crash.Velocity = Zero_Speed and then Crash.Rates = Zero_Rate and then Crash.Demand = Zero_Speed,
             "the destroyed craft stops");
      Check (Crash.Mode = Manual and then Crash.Export_Ready, "the running flight test ends with its export ready");
      for T in 1 .. 300 loop
         Step (W, (if T mod 2 = 0 then Cs else No_Commands), E);
         Same := Same and then W.Slots (1).Ship = Crash;
         if T mod 2 = 0 then
            for I in 1 .. E.Count loop
               if E.Items (I).Slot = 1 then
                  Refuse := Refuse and then E.Items (I).Reason = Craft_Destroyed
                    and then E.Items (I).What = Command_Result;
               end if;
            end loop;
         end if;
      end loop;
      Check (Same, "nothing about the destroyed craft changes any more");
      Check (Refuse, "every command for it is refused with Craft_Destroyed and no new event comes");
      Step (W, [Cmd (1, Set_Slot_Controller, 2)], E);
      Check (W.Slots (1).Kind = AI and then W.Slots (1).Ship = Crash, "the slot can still change hands");
   end Test_Inv_Destroyed_Is_Final;

   procedure Test_Inv_Felt_Is_Proper_Acceleration is
      use Ufo_Kern.Crew;
      W  : World := New_World (61, [1 => Human, others => Empty]);
      C  : Craft;
      F  : Felt_Vec;
      Ok : Boolean := True;
      E  : Event_List;
   begin
      Start ("Inv_Felt_Is_Proper_Acceleration");
      Steps (W, 1);
      C := W.Slots (1).Ship;
      Check (Felt (C, Person_Middle (C)) = (0, 0, G), "level and at rest the crew feels exactly g along the up axis");
      C.Hull_Accel := (4_800, 0, -1_000);
      Check (Felt (C, Person_Middle (C)) = (4_800 * 4_096, 0, G - 4_096_000),
             "a hull acceleration adds exactly, scaled to um/s**2");
      Step (W, [Cmd (1, Set_Rotation, 3_000_000, -1_700_000, 900_000)], E);
      for T in 1 .. 600 loop
         Steps (W, 1);
         if T mod 40 = 0 then
            C := W.Slots (1).Ship;
            C.Rates := Zero_Rate;
            C.Rate_Accel := (0, 0, 0);
            F := Felt (C, Person_Middle (C));
            declare
               Back : constant Speed_Vec := Ufo_Kern.Attitude.To_World (C.Attitude, (F.X, F.Y, F.Z));
            begin
               Ok := Ok and then abs (Ufo_Base.Ints.Hypot3 (F.X, F.Y, F.Z) - G) <= 64
                 and then abs Back.X <= 64 and then abs Back.Y <= 64 and then abs (Back.Z - G) <= 64;
            end;
         end if;
      end loop;
      Check (Ok, "in any attitude the resting load has length g and points along world up");
   end Test_Inv_Felt_Is_Proper_Acceleration;

   procedure Test_Inv_Felt_Rotation_Terms is
      use Ufo_Kern.Crew;
      C     : Craft := New_Craft (1);
      Hull  : constant Ufo_Kern.Shapes.Geometry := Ufo_Kern.Shapes.Geometry_Of (C.Shape, C.Radius);
      Edge  : constant I64 := Hull.Deck_Half;
      Deck_Drop : constant I64 := Hull.Deck_Drop;
      F, F2 : Felt_Vec;
   begin
      Start ("Inv_Felt_Rotation_Terms");
      C.Rates := (0, 0, 2**25);   --  2 rad/s about the up axis
      Check (Felt (C, Person_Middle (C)) = (0, 0, G), "no rotation term on the turn axis");
      F := Felt (C, (Edge, 0, -Deck_Drop));
      Check (abs (F.X + 4 * Edge) <= 4 and then F.Y = 0 and then F.Z = G,
             "at the deck edge the centripetal term is w**2 r towards the axis (4 * 1.15 m/s**2)");
      C.Rates := (0, 0, 2**26);
      F2 := Felt (C, (Edge, 0, -Deck_Drop));
      Check (abs (F2.X - 4 * F.X) <= 16, "twice the rate gives four times the term");
      C.Rates := Zero_Rate;
      C.Rate_Accel := (0, 0, 2**20);   --  4 rad/s**2
      F := Felt (C, (Edge, 0, -Deck_Drop));
      Check (F.X = 0 and then abs (F.Y - 4 * Edge) <= 4, "a turn acceleration adds a x r");
      Check (Load (C).Edge_Max > Load (C).Magnitude, "the deck edge feels more than the middle");
   end Test_Inv_Felt_Rotation_Terms;

   procedure Test_Inv_Crew_Load_Never_Steers is
      use Ufo_Kern.Crew;
      A, B  : World := New_World (63, Flight_Kinds);
      Most  : I64 := 0;
      W     : World := New_World (64, [1 => Human, others => Empty]);
      E     : Event_List;
   begin
      Start ("Inv_Crew_Load_Never_Steers");
      for T in Tick_Count range 1 .. 300 loop
         Run (A, Flight, T);
         for S in Slot_Index loop
            if A.Slots (S).Kind /= Empty then
               Most := I64'Max (Most, Load (A.Slots (S).Ship).Edge_Max);
            end if;
         end loop;
      end loop;
      Run (B, Flight, 300);
      Check (Most > 0 and then A = B, "computing the load every tick changes nothing");
      Step (W, [Cmd (1, Set_Performance, 1)], E);
      Step (W, [Cmd (1, Set_Translation, 60_000_000, 0, 0)], E);
      Steps (W, 20);
      Check (Load (W.Slots (1).Ship).Magnitude > Mark_High, "the Test profile reaches more than 9 g");
      Step (W, [Cmd (1, Set_Translation, 0, 60_000_000, 0)], E);
      Check (E.Items (1).Reason = None, "commands are still accepted above 9 g");
   end Test_Inv_Crew_Load_Never_Steers;

   procedure Test_Inv_Shape_Data_Consistent is
      use Ufo_Kern.Shapes;
      Ok   : Boolean := True;
      G    : Geometry;
      D    : constant Geometry := Geometry_Of (Default_Shape, 1);
      Radii : constant array (1 .. 3) of Radius_Range := [1_000_000, 4_000_000, 50_000_000];
      W    : World := New_World (71, [Human, Human, Empty, Empty, Empty, Empty]);
      E    : Event_List;
   begin
      Start ("Inv_Shape_Data_Consistent");
      for K in Hull_Shape loop
         for Radius of Radii loop
            G := Geometry_Of (K, Radius);
            Ok := Ok and then G.Kind = K
              and then G.Half_X <= G.Enclosing and then G.Half_Y <= G.Enclosing and then G.Half_Z <= G.Enclosing
              and then (if G.Deck = Square
                        then Ufo_Base.Ints.Hypot3 (G.Half_X, G.Half_Y, G.Half_Z) <= G.Enclosing
                             and then G.Deck_Half < G.Half_X and then G.Deck_Half < G.Half_Y
                        else Ufo_Base.Ints.Hypot3 (G.Deck_Half, 0, G.Deck_Drop) < G.Enclosing)
              and then G.Deck_Drop < G.Half_Z
              and then (if G.Deck_Half > 0 then G.Head_Room >= Stand_Height)
              and then G = Geometry_Of (K, Radius)
              and then G.Damage_Zones >= 1;
         end loop;
      end loop;
      Check (Ok, "every shape: enclosing radius covers the hull, deck inside, standing room needs 2.0 m");
      Check (D.Kind = Cube_In_Sphere and then D.Enclosing = 2_165_064
             and then (D.Enclosing - 1)**2 < 3 * 1_250_000**2 and then 3 * 1_250_000**2 <= D.Enclosing**2,
             "the default cube of 2.5 m touches its sphere: radius 1.25 m * sqrt (3), rounded up");
      Check (D.Head_Room = 2_300_000 and then D.Deck_Drop = 1_150_000 and then D.Deck_Half = 1_150_000
             and then D.Head_Room - Person_Height = 430_000 and then Has_Standing_Room (D),
             "inside 2.3 m: a 1.87 m crew member has 0.43 m above the head");
      Check (not Has_Standing_Room (Geometry_Of (Sphere, 1_000_000)), "a 1 m sphere has no standing room");
      Check (W.Slots (1).Ship.Shape = Cube_In_Sphere and then W.Slots (1).Ship.Radius = Default_Radius,
             "new craft get the default hull");
      Step (W, [Cmd (1, Set_Hull_Shape, Hull_Shape'Pos (Sphere), 30_000_000),
                Cmd (2, Set_Hull_Shape, Hull_Shape'Pos (Flat_Square))], E);
      Check (W.Slots (1).Ship.Radius = 30_000_000 and then W.Slots (2).Ship.Shape = Flat_Square
             and then W.Slots (2).Ship.Radius = 63_710_282, "the shape is chosen before the first tick");
      Check (Refuses (W, Cmd (1, Set_Hull_Shape, Hull_Shape'Pos (Cube)), Not_New_Game), "not after the first tick");
      W := New_World (72, [1 => Human, others => Empty]);
      Check (Refuses (W, Cmd (1, Set_Hull_Shape, Hull_Shape'Pos (Cube), 5), Out_Of_Range), "fixed shapes take no radius");
      Check (Refuses (W, Cmd (1, Set_Hull_Shape, Hull_Shape'Pos (Sphere), 999_999), Out_Of_Range), "a sphere needs 1 m");
      Check (Refuses (W, Cmd (1, Set_Hull_Shape, 9), Out_Of_Range), "unknown shape");
   end Test_Inv_Shape_Data_Consistent;

   function Distance (C : Craft) return I64 is
     (Ufo_Base.Ints.Hypot3 (C.Destination.X - C.Position.X, C.Destination.Y - C.Position.Y,
                            C.Destination.Z - C.Position.Z));

   procedure Test_Inv_Auto_Arrives is
      use Ufo_Kern.Guidance;
      Winds  : constant array (1 .. 3) of Speed_Vec := [(0, 0, 0), (Default_Wind_X, 0, 0), (Speed'Last, -9, 77)];
      type Goal is record
         X, Y, Z : I64;
      end record;
      Goals  : constant array (1 .. 3) of Goal :=
        [(2_000_000_000, -700_000_000, 800_000_000), (5_000_000, 0, 500_000_000), (-30_000_000, 1, 60_000_000)];
      Ok, Kept, Same : Boolean := True;
      E      : Event_List;
   begin
      Start ("Inv_Auto_Arrives");
      for P in Performance loop
         for Gl of Goals loop
            declare
               First : Craft;
            begin
               for Wi in Winds'Range loop
                  declare
                     W        : World := New_World (81, [1 => Human, others => Empty]);
                     Captured : Boolean := False;
                     Ticks    : Natural := 0;
                  begin
                     W.Wind := Winds (Wi);
                     W.Slots (1).Ship.Profile := P;
                     Step (W, [Cmd (1, Set_Destination, Gl.X, Gl.Y, Gl.Z, 0), Cmd (1, Toggle_Auto)], E);
                     while Ticks < 20_000
                       and then not (W.Slots (1).Ship.Phase = Arrived and then W.Slots (1).Ship.Velocity = Zero_Speed
                                     and then W.Slots (1).Ship.Accel_State = (0, 0, 0))
                     loop
                        Steps (W, 1);
                        Ticks := Ticks + 1;
                        Captured := Captured or else W.Slots (1).Ship.Phase = Arrived;
                        if Captured then
                           Kept := Kept and then Distance (W.Slots (1).Ship) <= Arrive_Tol;
                        end if;
                     end loop;
                     Ok := Ok and then W.Slots (1).Ship.Phase = Arrived and then W.Slots (1).Ship.Velocity = Zero_Speed
                       and then Distance (W.Slots (1).Ship) <= Arrive_Tol;
                     if Wi = 1 then
                        First := W.Slots (1).Ship;
                     else
                        Same := Same and then W.Slots (1).Ship = First;
                     end if;
                  end;
               end loop;
            end;
         end loop;
      end loop;
      Check (Ok, "both profiles, far and near goals: the craft rests within 1 m of the goal, phase Arrived");
      Check (Kept, "after capture the distance never grows past 1 m");
      Check (Same, "calm, headwind and storm give the same arrival");
   end Test_Inv_Auto_Arrives;

   --  Flies W (slot 1 in Auto towards a sea destination) until Landed or
   --  the tick limit; Order tells whether the phases came in order.
   procedure Land (W : in out World; Order, Soft, Dry : out Boolean) is
      use Ufo_Kern.Guidance;
      E     : Event_List;
      Stage : Integer := 0;   --  0 air, 1 Landing, 2 Landed
      Ticks : Natural := 0;
   begin
      Order := True;
      Soft := False;
      Dry := True;
      while Stage < 2 and then Ticks < 30_000 loop
         declare
            Before : constant Craft := W.Slots (1).Ship;
            Sea_V  : constant I64 :=
              Hover_Height (W.Seed, Before, W.Tick + 1) - Hover_Height (W.Seed, Before, W.Tick);
         begin
            Step (W, No_Commands, E);
            Ticks := Ticks + 1;
            Dry := Dry and then E.Count = 0;
            case W.Slots (1).Ship.Phase is
               when Cruise | Approach =>
                  Order := Order and then Stage = 0;
               when Landing =>
                  --  Stage is 0 or 1 here (loop condition): Landing never follows Landed.
                  Stage := 1;
               when Landed =>
                  Order := Order and then Stage = 1;
                  Soft := abs (Before.Velocity.Z - Sea_V) <= Touch_Speed;
                  Stage := 2;
               when Idle | Arrived =>
                  Order := False;
            end case;
         end;
      end loop;
      Order := Order and then Stage = 2;
   end Land;

   procedure Test_Inv_Auto_Landing_Soft is
      Order, Soft, Dry : Boolean;
      E : Event_List;
   begin
      Start ("Inv_Auto_Landing_Soft");
      for P in Performance loop
         declare
            W : World := New_World (83, [1 => Human, others => Empty]);
         begin
            W.Slots (1).Ship.Profile := P;
            Step (W, [Cmd (1, Set_Destination, 300_000_000, 200_000_000, 0, 1), Cmd (1, Toggle_Auto)], E);
            Land (W, Order, Soft, Dry);
            Check (Order, "phases Cruise or Approach, then Landing, then Landed, none skipped or repeated");
            Check (Soft, "at the switch to Landed the vertical speed relative to the sea is at most 0.5 m/s");
            Check (Dry, "no contact on the way down");
         end;
      end loop;
   end Test_Inv_Auto_Landing_Soft;

   procedure Test_Inv_Landed_Hovers is
      use Ufo_Kern.Guidance;
      W  : World := New_World (85, [1 => Human, others => Empty]);
      Order, Soft, Dry : Boolean;
      Ok : Boolean := True;
      Moves : Boolean := False;
      Z0 : I64;
      E  : Event_List;
   begin
      Start ("Inv_Landed_Hovers");
      Step (W, [Cmd (1, Set_Destination, -50_000_000, 0, 0, 1), Cmd (1, Toggle_Auto)], E);
      Land (W, Order, Soft, Dry);
      Z0 := W.Slots (1).Ship.Position.Z;
      for T in 1 .. 600 loop
         Step (W, No_Commands, E);
         declare
            C : Craft renames W.Slots (1).Ship;
         begin
            Ok := Ok and then C.Phase = Landed and then E.Count = 0
              and then C.Position.Z = Hover_Height (W.Seed, C, W.Tick)
              and then C.Velocity.X = 0 and then C.Velocity.Y = 0;
            Moves := Moves or else C.Position.Z /= Z0;
         end;
      end loop;
      Check (Order and then Ok, "Landed keeps exactly the hover height over the local sea, no horizontal speed");
      Check (Moves, "it rides the waves");
      Step (W, [Cmd (1, Toggle_Auto)], E);
      Check (W.Slots (1).Ship.Mode = Manual and then W.Slots (1).Ship.Phase = Idle, "Toggle_Auto leaves Landed");
   end Test_Inv_Landed_Hovers;

   procedure Test_Inv_Disturbance_Is_Pure is
      use Ufo_Kern.Guidance;
      Ok    : Boolean := True;
      Grows : Boolean := True;
   begin
      Start ("Inv_Disturbance_Is_Pure");
      for H in I64 range -2 .. 25 loop
         for T in Tick_Count range 0 .. 50 loop
            declare
               D : constant Disturbance := Disturbance_Of (7, H * 1_000_000, T * 13);
            begin
               Ok := Ok and then D = Disturbance_Of (7, H * 1_000_000, T * 13)
                 and then (if H >= 20 then D = (0, 0) else D.Radius > 0 and then D.Intensity > 0);
               if H in 1 .. 19 then
                  Grows := Grows and then Disturbance_Of (7, (H - 1) * 1_000_000, T * 13).Radius > D.Radius;
               end if;
            end;
         end loop;
      end loop;
      Check (Ok, "same seed, height and tick give the same patch; none from 20 m up, some below");
      Check (Grows, "the patch grows as the craft comes lower");
      Check (Disturbance_Of (7, 0, 5) /= Disturbance_Of (7, 0, 400), "the patch flickers with the ticks");
   end Test_Inv_Disturbance_Is_Pure;

   --  One tick of a lone craft outside a world (no sea, no wrap): programme,
   --  rotation, translation, way.
   procedure Fly_Alone (C : in out Craft) is
   begin
      Ufo_Kern.Manoeuvres.Fly (C);
      Ufo_Kern.Motion.Rotate (C);
      Ufo_Kern.Motion.Translate (C);
      C.Position := (C.Position.X + C.Velocity.X, C.Position.Y + C.Velocity.Y, C.Position.Z + C.Velocity.Z);
   end Fly_Alone;

   type Kind_Log is array (1 .. 24) of Manoeuvre_Kind;
   type Par_Log is array (1 .. 24) of Param_Array;

   --  Flies a lone craft through 24 manoeuvres and logs them; Ends tells
   --  whether every change came at rest, after the full main part, with step 0.
   procedure Programme (C : in out Craft; Kinds : out Kind_Log; Pars : out Par_Log; Ends : out Boolean) is
      N     : Positive := 1;
      Ticks : Natural := 0;
      Since : I64 := 0;
   begin
      Ends := True;
      Kinds := [others => None];
      Pars := [others => [others => 0]];
      Kinds (1) := C.Man_Kind;
      Pars (1) := C.Man_Par;
      while N < Kinds'Last and then Ticks < 400_000 loop
         declare
            Old : constant Craft := C;
         begin
            Fly_Alone (C);
            Ticks := Ticks + 1;
            Since := Since + 1;
            if C.Man_Kind /= Old.Man_Kind or else C.Man_Par /= Old.Man_Par then
               Ends := Ends and then Old.Velocity = Zero_Speed and then Old.Accel_State = (0, 0, 0)
                 and then Old.Rates = Zero_Rate and then C.Man_Step = 0
                 and then Since > Ufo_Kern.Manoeuvres.Main_Length (Old.Man_Par)
                 and then Old.Man_Step >= Ufo_Kern.Manoeuvres.Main_Length (Old.Man_Par);
               Since := 0;
               N := N + 1;
               Kinds (N) := C.Man_Kind;
               Pars (N) := C.Man_Par;
            end if;
         end;
      end loop;
      Ends := Ends and then N = Kinds'Last;
   end Programme;

   procedure Test_Inv_Programme_From_Seed is
      A      : Craft := New_Craft (1);
      B      : Craft := New_Craft (5);
      KA, KB : Kind_Log;
      PA, PB : Par_Log;
      EA, EB : Boolean;
      Seen   : array (Manoeuvre_Kind) of Boolean := [others => False];
      Fresh  : Boolean := True;
   begin
      Start ("Inv_Programme_From_Seed");
      A.Prog_Rng := 16#0BAD_CAFE_1234#;
      B.Prog_Rng := 16#0BAD_CAFE_1234#;
      B.Profile := Test_Profile;
      B.Position := (-77_000_000, 5, 900_000_000);
      Ufo_Kern.Manoeuvres.Start (A);
      Ufo_Kern.Manoeuvres.Start (B);
      Programme (A, KA, PA, EA);
      Programme (B, KB, PB, EB);
      Check (KA = KB and then PA = PB, "same test seed: same manoeuvres and parameters, in another slot, place and profile");
      for I in KA'Range loop
         Seen (KA (I)) := True;
         if I > 1 then
            Fresh := Fresh and then KA (I) /= KA (I - 1);
         end if;
      end loop;
      Check (Fresh, "the same kind never comes twice in a row");
      Check ((for all K in Manoeuvre_Kind => (if Seen (K) then K /= None))
             and then (for some K in Hover_Dart .. Speed_Match => Seen (K) and then K /= KA (1)),
             "the programme mixes the kinds and never shows None");
      B := New_Craft (1);
      B.Prog_Rng := 16#0BAD_CAFE_1235#;
      Ufo_Kern.Manoeuvres.Start (B);
      Programme (B, KB, PB, EB);
      Check (PA /= PB, "another seed gives another programme");
   end Test_Inv_Programme_From_Seed;

   procedure Test_Inv_Manoeuvre_Ends_Defined is
      K    : Kind_Log;
      P    : Par_Log;
      Ends : Boolean;
      Ok   : Boolean := True;
   begin
      Start ("Inv_Manoeuvre_Ends_Defined");
      for Prof in Performance loop
         for Seed in U64 range 1 .. 3 loop
            declare
               C : Craft := New_Craft (1);
            begin
               C.Profile := Prof;
               C.Prog_Rng := Seed * 7_919;
               Ufo_Kern.Manoeuvres.Start (C);
               Programme (C, K, P, Ends);
               Ok := Ok and then Ends;
            end;
         end loop;
      end loop;
      Check (Ok, "every manoeuvre runs its full main part, then the next starts at rest with step 0");
   end Test_Inv_Manoeuvre_Ends_Defined;

   procedure Test_Inv_Spin_And_Rocking_Leave_Trajectory is
      use Ufo_Kern.Manoeuvres;
      Par  : constant Param_Array := [40_000, 3, 12_345, 60_000];
      Same : Boolean := True;
      Turn : Boolean := True;
   begin
      Start ("Inv_Spin_And_Rocking_Leave_Trajectory");
      for K in Manoeuvre_Kind range Rocking .. Axial_Spin loop
         for Prof in Performance loop
            declare
               A : Craft := New_Craft (1);
               B : Craft := New_Craft (1);
               P : Plan;
            begin
               A.Profile := Prof;
               B.Profile := Prof;
               for S in 0 .. Main_Length (Par) - 1 loop
                  P := Plan_Of (K, Par, S, Prof);
                  A.Demand := P.Demand;
                  A.Rate_Target := P.Rate_Target;
                  B.Demand := P.Demand;
                  Ufo_Kern.Motion.Rotate (A);
                  Ufo_Kern.Motion.Translate (A);
                  A.Position := (A.Position.X + A.Velocity.X, A.Position.Y + A.Velocity.Y, A.Position.Z + A.Velocity.Z);
                  Ufo_Kern.Motion.Rotate (B);
                  Ufo_Kern.Motion.Translate (B);
                  B.Position := (B.Position.X + B.Velocity.X, B.Position.Y + B.Velocity.Y, B.Position.Z + B.Velocity.Z);
                  Same := Same and then A.Position = B.Position and then A.Velocity = B.Velocity;
               end loop;
               Turn := Turn and then A.Attitude /= B.Attitude and then A.Velocity /= Zero_Speed;
            end;
         end loop;
      end loop;
      Check (Same, "with or without the turn rates: the same positions and velocities at every tick");
      Check (Turn, "but the attitude differs, while the craft travels");
   end Test_Inv_Spin_And_Rocking_Leave_Trajectory;

   procedure Test_Inv_Formation_Holds is
      W     : World := New_World (95, [Human, Human, Human, Human, Empty, Empty]);
      E     : Event_List;
      Space : constant I64 := 50_000_000;
      Near  : Boolean := True;
      Even  : Boolean := True;
      Steady : Natural := 0;
      function Gap (A, B : Slot_Index) return I64 is
        (Ufo_Base.Ints.Hypot3 (W.Slots (A).Ship.Position.X - W.Slots (B).Ship.Position.X,
                               W.Slots (A).Ship.Position.Y - W.Slots (B).Ship.Position.Y,
                               W.Slots (A).Ship.Position.Z - W.Slots (B).Ship.Position.Z));
   begin
      Start ("Inv_Formation_Holds");
      Check (Refuses (W, Cmd (2, Set_Formation, 2, 2, 0, Space), Bad_Formation), "a craft cannot follow itself");
      Check (Refuses (W, Cmd (2, Set_Formation, 5, 2, 0, Space), Bad_Formation), "the leader slot must be occupied");
      Check (Refuses (W, Cmd (2, Set_Formation, 1, 1, 1, Space), Bad_Formation), "the front corner is the leader's");
      Check (Refuses (W, Cmd (2, Set_Formation, 1, 5, 0, Space), Out_Of_Range), "unknown corner");
      Check (Refuses (W, Cmd (2, Set_Formation, 1, 2, 0, 999_999), Out_Of_Range), "spacing below 1 m");
      Step (W, [Cmd (2, Set_Formation, 1, 2, 0, Space), Cmd (3, Set_Formation, 1, 3, 0, Space),
                Cmd (4, Set_Formation, 1, 4, 0, Space)], E);
      Check (W.Slots (4).Ship.Leader = 1 and then W.Slots (4).Ship.Place = Rear, "three followers join");
      Check (Refuses (W, Cmd (1, Set_Formation, 2, 1, 0, Space), Bad_Formation), "a leader with followers cannot follow");
      Check (Refuses (W, Cmd (2, Set_Formation, 3, 1, 0, Space), Bad_Formation), "no chains: the leader follows someone");
      Check (Refuses (W, Cmd (2, Set_Formation, 1, 3, 0, Space), Bad_Formation), "a corner is taken");
      Check (Refuses (W, Cmd (2, Set_Formation, 1, 1, 0, Space + 1), Bad_Formation), "one spacing per formation");
      Check (Validate (W, Cmd (2, Set_Formation, 0), From_AI) = Wrong_Controller, "only the host sets formations");
      Step (W, [Cmd (1, Set_Destination, 40_000_000_000, 3_000_000_000, 600_000_000, 0), Cmd (1, Toggle_Auto),
                Cmd (2, Toggle_Auto), Cmd (3, Toggle_Auto), Cmd (4, Toggle_Auto)], E);
      for T in 1 .. 4_000 loop
         Steps (W, 1);
         if T > 2_500 and then W.Slots (1).Ship.Phase = Cruise then
            Steady := Steady + 1;
            for F in Slot_Index range 2 .. 4 loop
               declare
                  P : constant Position_Vec := Ufo_Kern.Formation.Place_Of (W.Slots (1).Ship, W.Slots (F).Ship);
               begin
                  Near := Near and then Ufo_Base.Ints.Hypot3 (P.X - W.Slots (F).Ship.Position.X,
                                                               P.Y - W.Slots (F).Ship.Position.Y,
                                                               P.Z - W.Slots (F).Ship.Position.Z) <= 1_000_000;
               end;
            end loop;
            Even := Even and then abs (Gap (2, 4) - Gap (3, 4)) <= 2_000_000
              and then abs (Gap (1, 2) - Gap (1, 4)) <= 2_000_000 and then abs (Gap (1, 3) - Space) <= 2_000_000;
         end if;
      end loop;
      Check (Steady > 1_000, "the leader cruises steadily");
      Check (Near, "in steady flight every follower sits on its corner within 1 m");
      Check (Even, "distances to the centre and between neighbours are equal within 2 m");
      Step (W, [Cmd (1, Set_Slot_Controller, 0)], E);
      Check (W.Slots (2).Ship.Leader = 0 and then W.Slots (4).Ship.Place = No_Corner,
             "when the leader leaves, the followers leave the formation");
   end Test_Inv_Formation_Holds;

   procedure Test_AI_Profiles is
      W : World := New_World (97, [Human, AI, AI, Empty, Empty, Empty]);
      E : Event_List;
   begin
      Start ("AI_Profiles");
      Check (Refuses (W, Cmd (2, Set_AI_Profile, 3), Out_Of_Range), "unknown profile");
      Check (Validate (W, Cmd (2, Set_AI_Profile, 1), From_AI) = Wrong_Controller, "only the host sets profiles");
      Step (W, [Cmd (2, Set_AI_Profile, 1), Cmd (3, Set_AI_Profile, 2), Cmd (3, Set_Formation, 1, 4, 0, 40_000_000)], E);
      Steps (W, 2);
      Check (W.Slots (2).Ship.Mode = Auto and then W.Slots (2).Ship.Has_Destination
             and then W.Slots (2).Ship.Destination.Z = 500_000_000, "Patrol sets a waypoint and flies there in Auto");
      Check (W.Slots (3).Ship.Mode = Auto, "Follow switches to Auto to keep the formation place");
      Steps (W, 3_840);
      Check (W.Slots (2).Ship.Destination /= New_World (97, [Human, AI, AI, Empty, Empty, Empty]).Slots (2).Ship.Destination
             and then W.Slots (2).Ship.Mode = Auto, "after 60 s Patrol takes the next waypoint");
   end Test_AI_Profiles;

   procedure Test_Inv_Sensor_Data_Never_Steers is
      A, B : World := New_World (99, Flight_Kinds);
      S    : constant Script :=
        [(0, Cmd (1, Set_Low_Observability, 1, 25_000_000_000)),
         (10, Cmd (2, Set_Sensor_Effect, 1, 1)),
         (30, Cmd (6, Set_Sensor_Effect, 0, 2)),
         (77, Cmd (4, Set_Sensor_Effect, 2, 3)),
         (120, Cmd (1, Set_Low_Observability, 0, 0))];
      Moves : Boolean := True;
   begin
      Start ("Inv_Sensor_Data_Never_Steers");
      for T in Tick_Count range 1 .. 300 loop
         Run (A, Flight, T);
         Run (B, Flight & S, T);
         for K in Slot_Index loop
            Moves := Moves and then A.Slots (K).Ship.Position = B.Slots (K).Ship.Position
              and then A.Slots (K).Ship.Velocity = B.Slots (K).Ship.Velocity
              and then A.Slots (K).Ship.Attitude = B.Slots (K).Ship.Attitude;
         end loop;
      end loop;
      Check (Moves, "with sensor data set or not: the same positions, velocities and attitudes at every tick");
      Check (B.Slots (2).Ship.Sensors (Infrared) = Invisible and then B.Slots (2).Ship.Sensors (Radar) = Normal,
             "a craft can be invisible to infrared and visible to radar");
      for K in Slot_Index loop
         B.Slots (K).Ship.Low_Observability := A.Slots (K).Ship.Low_Observability;
         B.Slots (K).Ship.Detection_Range := A.Slots (K).Ship.Detection_Range;
         B.Slots (K).Ship.Sensors := A.Slots (K).Ship.Sensors;
      end loop;
      Check (A = B, "apart from the sensor data the worlds are equal");
   end Test_Inv_Sensor_Data_Never_Steers;

   type Set_Access is access Ufo_Kern.Recorder.Recorder_Set;
   type Bytes_Access is access Byte_Array;

   --  Steps W with Observe, giving each scripted command at its tick, up to
   --  Last_Tick; counts Recorder_Full events.
   procedure Run_Observed (W : in out World; R : in out Ufo_Kern.Recorder.Recorder_Set; S : Script;
                           Last_Tick : Tick_Count; Full : in out Natural) is
      E : Event_List;
   begin
      while W.Tick < Last_Tick loop
         declare
            N    : Natural := 0;
            List : Command_List (1 .. Max_Commands);
         begin
            for T of S loop
               if T.Tick = W.Tick then
                  N := N + 1;
                  List (N) := T.C;
               end if;
            end loop;
            Step (W, List (1 .. N), E);
            Ufo_Kern.Recorder.Observe (R, W);
            Full := Full + Count_Events (E, Recorder_Full);
         end;
      end loop;
   end Run_Observed;

   procedure Test_Inv_Sample_Rate_Exact is
      use Ufo_Kern.Recorder;
      W    : World := New_World (101, [1 => Human, others => Empty]);
      R    : constant Set_Access := new Recorder_Set;
      Full : Natural := 0;
      Ok   : Boolean := True;
   begin
      Start ("Inv_Sample_Rate_Exact");
      Clear (R.all);
      Run_Observed (W, R.all, [(3, Cmd (1, Toggle_Flight_Test))], 3 + 16 * 40 + 7, Full);
      Check (R (1).Active and then R (1).First_Tick = 3 and then R (1).Count = 40
             and then W.Slots (1).Ship.Test_Ticks = 16 * 40 + 7, "647 test ticks give exactly 40 samples");
      for I in 1 .. 40 loop
         Ok := Ok and then R (1).Samples (I) (Ch_Tick) = 3 + 16 * I64 (I);
      end loop;
      Check (Ok, "sample k is taken at test tick 16 k");
      Check (R (1).Samples (40) (Ch_Felt_Field) = 0 and then R (1).Samples (41) = [Channel => 0],
             "the field channel stays 0 and unused samples are 0");
      Check (R (2).Count = 0 and then not R (2).Active, "slots without a test record nothing");
   end Test_Inv_Sample_Rate_Exact;

   procedure Test_Inv_Recorder_Bounded_Visible is
      use Ufo_Kern.Recorder;
      W     : World := New_World (103, [1 => Human, others => Empty]);
      R     : constant Set_Access := new Recorder_Set;
      Full  : Natural := 0;
      First : Sample;
   begin
      Start ("Inv_Recorder_Bounded_Visible");
      Clear (R.all);
      Run_Observed (W, R.all, [(0, Cmd (1, Toggle_Flight_Test))], 17, Full);
      First := R (1).Samples (1);
      Run_Observed (W, R.all, [], 16 * Record_Capacity + 200, Full);
      Check (Full = 1, "one Recorder_Full event");
      Check (W.Slots (1).Ship.Mode = Manual and then W.Slots (1).Ship.Export_Ready
             and then W.Slots (1).Ship.Test_Samples = Record_Capacity, "the full record stops the test, export ready");
      Check (R (1).Count = Record_Capacity and then not R (1).Active, "the track holds exactly the capacity");
      Check (R (1).Samples (1) = First and then R (1).Samples (Record_Capacity) (Ch_Tick) = 16 * Record_Capacity,
             "nothing is overwritten; the last sample is the one at the full tick");
   end Test_Inv_Recorder_Bounded_Visible;

   procedure Test_Inv_Recorder_Matches_Replay is
      use Ufo_Kern.Recorder;
      S        : constant Script :=
        [(5, Cmd (1, Toggle_Flight_Test)), (40, Cmd (4, Toggle_Flight_Test)), (500, Cmd (4, Toggle_Flight_Test))];
      Straight : World := New_World (105, Flight_Kinds);
      Split    : World := New_World (105, Flight_Kinds);
      RS, RP   : constant Set_Access := new Recorder_Set;
      Full     : Natural := 0;
      Data     : Encoded_World;
      St       : Ufo_Kern.Save.Decode_Status;
      RSt      : Ufo_Kern.Recorder.Decode_Status;
      Bad      : Natural;
   begin
      Start ("Inv_Recorder_Matches_Replay");
      Clear (RS.all);
      Clear (RP.all);
      Run_Observed (Straight, RS.all, S, 700, Full);
      Run_Observed (Split, RP.all, S, 300, Full);
      Encode (Split, Data);
      declare
         Bytes : constant Bytes_Access := new Byte_Array (1 .. Ufo_Kern.Recorder.Encoded_Size (RP.all));
      begin
         Ufo_Kern.Recorder.Encode (RP.all, Bytes.all);
         Clear (RP.all);
         Split := New_World (1, [others => AI]);
         Decode (Data, Split, St, Bad);
         Ufo_Kern.Recorder.Decode (Bytes.all, RP.all, RSt);
      end;
      Check (St = Ufo_Kern.Save.Ok and then RSt = Ufo_Kern.Recorder.Ok, "world and recorder load in the middle");
      Run_Observed (Split, RP.all, S, 700, Full);
      Check (RS.all = RP.all and then Recorder_Hash (RS.all) = Recorder_Hash (RP.all),
             "the recorder after save and load equals the straight run");
      Check (World_Hash (Split) = World_Hash (Straight) and then RS (1).Count > 20 and then RS (4).Count > 20
             and then not RS (4).Active, "and so does the world; both tests recorded, the stopped one kept");
   end Test_Inv_Recorder_Matches_Replay;

   --  A finished record of slot 1 (40 samples) for the format tests.
   procedure Make_Record (Data : out Bytes_Access; H : out Ufo_Kern.Flight_Record.Header) is
      use Ufo_Kern.Recorder;
      W    : World := New_World (107, [1 => Human, others => Empty]);
      R    : constant Set_Access := new Recorder_Set;
      Full : Natural := 0;
   begin
      Clear (R.all);
      Run_Observed (W, R.all, [(0, Cmd (1, Toggle_Flight_Test)), (16 * 40, Cmd (1, Toggle_Flight_Test))],
                    16 * 40 + 9, Full);
      H := (World_Seed => W.Seed, Test_Seed => R (1).Test_Seed, Slot => 1, First_Tick => R (1).First_Tick,
            Last_Tick => R (1).Last_Tick, Stop_Hash => World_Hash (W), Over_Low => R (1).Over_Low,
            Over_High => R (1).Over_High, Count => R (1).Count);
      Data := new Byte_Array (1 .. Ufo_Kern.Flight_Record.Size_Of (R (1).Count));
      Ufo_Kern.Flight_Record.Encode (H, R (1), Data.all);
   end Make_Record;

   procedure Test_Inv_Record_Roundtrip is
      use Ufo_Kern.Flight_Record;
      use type Ufo_Kern.Recorder.Sample_Array;
      Data : Bytes_Access;
      H, H2 : Header;
      T    : Ufo_Kern.Recorder.Track;
      St   : Ufo_Kern.Flight_Record.Decode_Status;
      W    : World := New_World (107, [1 => Human, others => Empty]);
      R    : constant Set_Access := new Ufo_Kern.Recorder.Recorder_Set;
      Full : Natural := 0;
   begin
      Start ("Inv_Record_Roundtrip");
      Make_Record (Data, H);
      Decode (Data.all, H2, T, St);
      Check (St = Ok and then H2 = H and then H.Count = 40, "the header comes back exactly");
      Ufo_Kern.Recorder.Clear (R.all);
      Run_Observed (W, R.all, [(0, Cmd (1, Toggle_Flight_Test)), (16 * 40, Cmd (1, Toggle_Flight_Test))],
                    16 * 40 + 9, Full);
      Check (T.Samples = R (1).Samples and then T.Count = R (1).Count, "and so do all samples");
      Check (Data'Length = Header_Size + Table_Size + 8 * 31 * 40 + 4
             and then Data (1 .. 4) = [Character'Pos ('U'), Character'Pos ('F'), Character'Pos ('T'), Character'Pos ('R')],
             "size and magic as documented");
   end Test_Inv_Record_Roundtrip;

   procedure Test_Inv_Record_Checked is
      use Ufo_Kern.Flight_Record;
      Data : Bytes_Access;
      H, H2 : Header;
      T    : Ufo_Kern.Recorder.Track;
      St   : Ufo_Kern.Flight_Record.Decode_Status;
      use type Ufo_Base.Crc32.U32;

      procedure Fix_Crc (D : in out Byte_Array) is
         C : constant Ufo_Base.Crc32.U32 := Ufo_Base.Crc32.Of_Bytes (D (1 .. D'Last - 4));
         X : Ufo_Base.Crc32.U32 := C;
      begin
         for I in D'Last - 3 .. D'Last loop
            D (I) := Byte (X mod 256);
            X := X / 256;
         end loop;
      end Fix_Crc;

      function Status_After (Index : Positive; Value : Byte; Fix : Boolean)
        return Ufo_Kern.Flight_Record.Decode_Status
      is
         D : constant Bytes_Access := new Byte_Array'(Data.all);
         S : Ufo_Kern.Flight_Record.Decode_Status;
      begin
         D (Index) := Value;
         if Fix then
            Fix_Crc (D.all);
         end if;
         Decode (D.all, H2, T, S);
         return S;
      end Status_After;
   begin
      Start ("Inv_Record_Checked");
      Make_Record (Data, H);
      Check (Status_After (Header_Size + Table_Size + 100, Data (Header_Size + Table_Size + 100) xor 1, False) = Bad_Crc,
             "a changed sample byte fails the CRC");
      Check (Status_After (1, Character'Pos ('X'), False) = Bad_Magic, "a wrong magic is refused");
      Check (Status_After (5, 2, True) = Bad_Version, "another version is refused, even with a fitting CRC");
      Check (Status_After (Header_Size + 3, Character'Pos ('?'), True) = Bad_Value, "a changed channel name is refused");
      Check (Status_After (27, 9, True) = Bad_Value, "a slot outside 1 .. 6 is refused");
      Decode (Data (1 .. Data'Last - 8), H2, T, St);
      Check (St = Bad_Size, "a cut record is refused");
      Decode (Data.all, H2, T, St);
      Check (St = Ok, "the untouched record is accepted");
   end Test_Inv_Record_Checked;

   procedure Test_Performance_Profiles is
      W : World := New_World (41, [1 => Human, others => Empty]);
      E : Event_List;
   begin
      Start ("Performance_Profiles");
      Check (W.Slots (1).Ship.Profile = Standard_Profile, "Standard is the default profile");
      Check (Refuses (W, Cmd (1, Set_Translation, 5_000_000, 0, 0), Out_Of_Range), "300 m/s is the Standard limit");
      Step (W, [Cmd (1, Set_Performance, 1)], E);
      Check (W.Slots (1).Ship.Profile = Test_Profile, "at rest the Test profile can be chosen");
      Step (W, [Cmd (1, Set_Translation, 50_000_000, 0, 0)], E);
      Check (E.Items (1).Reason = None, "the Test profile allows 3.2 km/s");
      Check (Refuses (W, Cmd (1, Set_Performance, 0), Not_At_Rest), "no profile change while moving");
      Step (W, [Cmd (1, Hold_Station)], E);
      Steps (W, 2_000);
      Check (W.Slots (1).Ship.Velocity = Zero_Speed, "holding brings it back to rest");
      Step (W, [Cmd (1, Set_Performance, 0)], E);
      Check (W.Slots (1).Ship.Profile = Standard_Profile and then E.Items (1).Reason = None, "and then back to Standard");
   end Test_Performance_Profiles;

   procedure Test_Inv_Slot_Switch_Keeps_Craft is
      W      : World := New_World (13, [Human, Human, Empty, Empty, Empty, Empty]);
      Before : Craft;
   begin
      Start ("Inv_Slot_Switch_Keeps_Craft");
      Run (W, [(0, Cmd (1, Set_Translation, 10, 20, 30)), (0, Cmd (1, Set_Rotation, 0, 100, 0))], 10);
      Before := W.Slots (1).Ship;
      Apply (W, Cmd (1, Set_Slot_Controller, 2));
      Check (W.Slots (1).Kind = AI and then W.Slots (1).Ship = Before, "human to AI keeps the craft");
      Apply (W, Cmd (1, Set_Slot_Controller, 1));
      Check (W.Slots (1).Kind = Human and then W.Slots (1).Ship = Before, "AI to human keeps the craft");
      Apply (W, Cmd (1, Set_Slot_Controller, 0));
      Check (W.Slots (1).Kind = Empty and then W.Slots (1).Ship = New_Craft (1), "leaving resets the craft");
      Apply (W, Cmd (3, Set_Slot_Controller, 2));
      Check (W.Slots (3).Kind = AI and then W.Slots (3).Ship = New_Craft (3), "joining gives a fresh craft");
   end Test_Inv_Slot_Switch_Keeps_Craft;

   procedure Test_Inv_Rotation_Leaves_Trajectory is
      A : World := New_World (17, [1 => Human, others => Empty]);
      B : World := A;
   begin
      Start ("Inv_Rotation_Leaves_Trajectory");
      Run (A, [(0, Cmd (1, Set_Translation, 5_000, -300, 70)),
               (0, Cmd (1, Set_Rotation, 2**25, 0, -2**25)),
               (90, Cmd (1, Set_Rotation, 0, 12_345, 0))], 200);
      Run (B, [(0, Cmd (1, Set_Translation, 5_000, -300, 70))], 200);
      Check (A.Slots (1).Ship.Attitude /= B.Slots (1).Ship.Attitude, "the turning craft has another attitude");
      Check (A.Slots (1).Ship.Position = B.Slots (1).Ship.Position, "but the same position");
      Check (A.Slots (1).Ship.Velocity = B.Slots (1).Ship.Velocity, "and the same velocity");
   end Test_Inv_Rotation_Leaves_Trajectory;

   procedure Test_Inv_Seed_Reproduces_Run is
      A : World := New_World (42, Flight_Kinds);
      B : World := New_World (42, Flight_Kinds);
      C : World := New_World (43, Flight_Kinds);
   begin
      Start ("Inv_Seed_Reproduces_Run");
      Run (A, Flight, 300);
      Run (B, Flight, 300);
      Run (C, Flight, 300);
      Check (A = B and then World_Hash (A) = World_Hash (B), "same seed and commands give the same world");
      Check (A.Slots (1).Ship.Test_Seed /= 0 and then A.Slots (1).Ship.Test_Seed = B.Slots (1).Ship.Test_Seed,
             "flight-test seeds repeat");
      Check (A.Slots (1).Ship.Test_Seed /= A.Slots (4).Ship.Test_Seed, "two flight tests get two seeds");
      Check (C.Slots (1).Ship.Test_Seed /= A.Slots (1).Ship.Test_Seed, "another seed gives other test seeds");
      Check (World_Hash (C) /= World_Hash (A), "another seed gives another hash");
   end Test_Inv_Seed_Reproduces_Run;

   procedure Test_Inv_Mode_Toggle_Returns_Manual is
      W : World := New_World (19, [1 => Human, others => Empty]);
   begin
      Start ("Inv_Mode_Toggle_Returns_Manual");
      Run (W, [(0, Cmd (1, Set_Translation, 100, 0, 0)),
               (1, Cmd (1, Set_Destination, 7, 8, 0, 1)),
               (2, Cmd (1, Toggle_Auto))], 3);
      Check (W.Slots (1).Ship.Mode = Auto and then W.Slots (1).Ship.Phase in Cruise | Approach, "Auto takes over");
      Check (W.Slots (1).Ship.Dest_Kind = On_Surface and then W.Slots (1).Ship.Destination = (7, 8, 0),
             "a surface destination is kept for the landing");
      Check (W.Slots (1).Ship.Demand /= Zero_Speed, "Auto steers towards the destination");
      Run (W, [(3, Cmd (1, Toggle_Auto))], 4);
      Check (W.Slots (1).Ship.Mode = Manual and then W.Slots (1).Ship.Phase = Idle, "Auto toggles back to Manual");
      Run (W, [(4, Cmd (1, Toggle_Flight_Test))], 5);
      Check (W.Slots (1).Ship.Mode = Flight_Test and then not W.Slots (1).Ship.Export_Ready, "flight test starts");
      Run (W, [], 4 + 1 + 64);
      Check (W.Slots (1).Ship.Test_Ticks = 65 and then W.Slots (1).Ship.Test_Samples = 4,
             "65 ticks of test give 4 samples at 4 Hz");
      Run (W, [(69, Cmd (1, Toggle_Flight_Test))], 70);
      Check (W.Slots (1).Ship.Mode = Manual and then W.Slots (1).Ship.Export_Ready,
             "stopping the test returns to Manual and marks the export");
      Check (W.Slots (1).Ship.Test_Ticks = 65, "the record stops with the test");
   end Test_Inv_Mode_Toggle_Returns_Manual;

   procedure Test_Inv_Replay_Same_Hash is
      Straight : World := New_World (77, Flight_Kinds);
      Split    : World := New_World (77, Flight_Kinds);
      Data     : Encoded_World;
      St       : Decode_Status;
      Bad      : Natural;
   begin
      Start ("Inv_Replay_Same_Hash");
      Run (Straight, Flight, 300);
      Run (Split, Flight, 150);
      Encode (Split, Data);
      Split := New_World (1, [others => AI]);
      Decode (Data, Split, St, Bad);
      Check (St = Ok, "the mid-run save loads");
      Run (Split, Flight, 300);
      Check (World_Hash (Split) = World_Hash (Straight), "save and load in the middle keeps the hash");
   end Test_Inv_Replay_Same_Hash;


   procedure Test_Inv_Music_Deterministic is
      use Ufo_Kern.Music;
      F0   : constant Natural := Beat_Freq_Hz (42, 0);
      Diff : Boolean := False;
   begin
      Start ("Inv_Music_Deterministic");
      for B in U64 range 0 .. 31 loop
         declare
            F1 : constant Natural := Beat_Freq_Hz (42, B);
            F2 : constant Natural := Beat_Freq_Hz (42, B);
            In_Scale : Boolean := False;
         begin
            Check (F1 = F2, "same seed and beat give the same pitch");
            for I in Scale'Range loop
               if F1 = Scale (I) then
                  In_Scale := True;
               end if;
            end loop;
            Check (In_Scale, "pitch belongs to the own scale");
            if F1 /= F0 then
               Diff := True;
            end if;
         end;
      end loop;
      Check (Diff, "sequence is not constant over 32 beats");
   end Test_Inv_Music_Deterministic;

   procedure Test_Inv_Cockpit_Draw_List_Valid is
      use Ufo_Kern.Cockpit;
      use Ufo_Kern.Stroke_Font;
      W    : World := New_World (2026, [1 => Human, others => Empty]);
      Ev   : Event_List;
      T    : Telemetry;
      DL1  : Draw_List;
      DL2  : Draw_List;
      G_A  : constant Glyph := Glyph_Of ('A');
      G_0  : constant Glyph := Glyph_Of ('0');
      Valid_Ops : Boolean := True;
   begin
      Start ("Inv_Cockpit_Draw_List_Valid");
      Check (G_A.Count > 0, "stroke glyph A has segments");
      Check (G_0.Count > 0, "stroke glyph 0 has segments");
      Check (Sound_Speed_M_S (0) = 340, "sea-level sound speed is 340 m/s");
      Check (Sound_Speed_M_S (11_000) = 295, "tropopause sound speed is 295 m/s");
      Check (Sound_Speed_M_S (5_500) in 316 .. 319, "mid-altitude sound speed decreases linearly");

      --  At rest in 120 kt headwind at 500 m: ground speed 0, apparent airspeed ~120 kt, baro alt 500 m.
      T := Read_Telemetry (W, 1);
      Check (T.Ground_Speed_Kt = 0, "ground speed 0 at rest");
      Check (T.Airspeed_Kt in 119 .. 121, "apparent airspeed ~120 kt in default headwind");
      Check (T.Wind_Speed_Kt in 119 .. 121, "wind speed ~120 kt");
      Check (T.Baro_Alt_M = 500, "barometric altitude 500 m");
      Check (T.Radar_Alt_M in 495 .. 501, "radar altitude ~498 m above sea");
      Check (T.Mach_100 in 17 .. 19, "Mach ~0.18 at 120 kt");
      Check (T.Hull_Pct = 100, "hull 100 percent");

      --  Command forward velocity and step 200 ticks; ground speed and FPM respond.
      Step (W, [(1, Set_Translation, 2_000_000, 0, 0, 0)], Ev);
      for K in 1 .. 200 loop
         Step (W, [1 .. 0 => (1, Noop, 0, 0, 0, 0)], Ev);
      end loop;
      T := Read_Telemetry (W, 1);
      Check (T.Ground_Speed_Kt > 100, "ground speed rises after forward command");
      Check (T.Fpm_Valid, "flight-path marker valid in forward flight");

      Build_Cockpit (W, 1, 50, False, Evt_None, 0, DL1);
      Build_Cockpit (W, 1, 50, False, Evt_None, 0, DL2);
      Check (DL1.Count >= 100, "cockpit draw list contains instrument primitives");
      Check (DL1.Count = DL2.Count, "draw list count is deterministic");
      for I in 1 .. DL1.Count loop
         if DL1.Ops (I) /= DL2.Ops (I) then
            Valid_Ops := False;
         end if;
         if DL1.Ops (I).Kind < Op_Rect or else DL1.Ops (I).Kind > Op_Circle then
            Valid_Ops := False;
         end if;
         case DL1.Ops (I).Kind is
            when Op_Rect | Op_Line =>
               if DL1.Ops (I).E < 0 or else DL1.Ops (I).E > Max_Color then
                  Valid_Ops := False;
               end if;
            when Op_Arc =>
               if DL1.Ops (I).F < 0 or else DL1.Ops (I).F > Max_Color then
                  Valid_Ops := False;
               end if;
            when Op_Circle =>
               if DL1.Ops (I).D < 0 or else DL1.Ops (I).D > Max_Color then
                  Valid_Ops := False;
               end if;
            when others =>
               Valid_Ops := False;
         end case;
      end loop;
      Check (Valid_Ops, "all draw-list ops are deterministic and within valid opcode/colour bounds");
   end Test_Inv_Cockpit_Draw_List_Valid;

   procedure Test_Inv_Metric_Reciprocal is
      use Ufo_Kern.Metric;
      Ok : Boolean := True;
   begin
      Start ("Inv_Metric_Reciprocal");
      Check (Field_K_Ppm (0, False) = Ppm_One, "unchanged vacuum has K = 1_000_000 ppm");
      Check (Field_K_Ppm (500, True) > Ppm_One and then Field_K_Ppm (1_000, True) > Field_K_Ppm (500, True),
             "K grows with throttle T when warp is on");
      Check (Apparent_W_Mc (0, True) = 0 and then Apparent_W_Mc (200, True) = 400
             and then Apparent_W_Mc (1_000, True) = 10_000,
             "apparent speed factor W grows with T squared");
      for T in Warp_Throttle range 0 .. 1_000 loop
         declare
            K    : constant I64 := Field_K_Ppm (T, True);
            G00  : constant I64 := Metric_G00_Ppm (K);
            G11  : constant I64 := Metric_G11_Ppm (K);
            Prod : constant I64 := (G00 * G11) / Ppm_One;
            Clk  : constant I64 := Clock_Ratio_Ppm (K);
            Mass : constant I64 := Effective_Mass_Kg (K);
            Idx  : constant I64 := Refractive_Index_Ppm (K);
         begin
            Ok := Ok and then abs (Prod - Ppm_One) <= 1
              and then Clk = Ufo_Base.Ints.Isqrt (G00 * Ppm_One)
              and then Mass = (Rest_Mass_Kg * G00) / Ppm_One
              and then Idx = K;
         end;
      end loop;
      Check (Ok, "g00 * g11 = 1 within 1 ppm, clock ratio = sqrt(g00), effective mass = rest * g00, n = K");
      Check (Blueshift_Ppm (0) = 0 and then Blueshift_Ppm (10_000) = Ppm_One
             and then Blueshift_Ppm (400) > Blueshift_Ppm (100),
             "blueshift grows with apparent speed factor W");
   end Test_Inv_Metric_Reciprocal;

   procedure Test_Inv_Energy_Balance is
      use Ufo_Kern.Metric;
      E1, E2, E3, E4 : I64;
      C              : Craft := New_Craft (1);
      Collapsed      : Boolean;
      Heat_Dmg       : I64;
      Spent, Rech    : I64;
      Before         : I64;
      Ok             : Boolean := True;
   begin
      Start ("Inv_Energy_Balance");
      E1 := Energy_Rate_Per_Sec (400, 100, 100, 0);
      E2 := Energy_Rate_Per_Sec (1_000, 100, 100, 0);
      E3 := Energy_Rate_Per_Sec (400, 200, 100, 0);
      E4 := Energy_Rate_Per_Sec (400, 100, 50, 0);
      Check (E1 > 0 and then E2 > E1 and then E3 > E1 and then E4 < E1,
             "energy rate grows with W and R, and a thinner wall costs less");
      Check (Energy_Rate_Per_Sec (400, 100, 100, 3) > Energy_Rate_Per_Sec (400, 100, 100, 0),
             "higher hull hardening costs more energy");
      C.Transit := Atmospheric_Cruise;
      C.Warp_On := True;
      C.Warp_T := 200;
      C.Reactor := 500_000_000;
      for K in 1 .. 20 loop
         Before := C.Reactor;
         Step_Metric (C, 500, Collapsed, Heat_Dmg, Spent, Rech);
         Ok := Ok and then not Collapsed and then Spent > 0
           and then C.Reactor = Before - Spent + Rech;
      end loop;
      Check (Ok, "reactor energy is accounted exactly each tick");
      Check (C.Clock_Lag > 0, "accumulated clock lag grows while warp is active");
   end Test_Inv_Energy_Balance;

   procedure Test_Inv_Bubble_Collapse_Event is
      use Ufo_Kern.Metric;
      W : World := New_World (91, [1 => Human, others => Empty]);
      E : Event_List;
      H0 : I64;
   begin
      Start ("Inv_Bubble_Collapse_Event");
      H0 := W.Slots (1).Ship.Hull;
      --  Thin wall s=10 cm with R=100 dm and T=300 drops stability margin below threshold.
      Check (Stability_Margin (100, 10, 300, True) < Stability_Threshold,
             "thin wall at T=300 falls below stability threshold");
      Step (W, [Cmd (1, Select_Mode, Transit_Mode'Pos (Atmospheric_Cruise))], E);
      Step (W, [Cmd (1, Set_Warp, 1, 100, 10, 300)], E);
      Check (Count_Events (E, Bubble_Collapse) = 1, "unstable bubble emits Bubble_Collapse event");
      Check (not W.Slots (1).Ship.Warp_On and then W.Slots (1).Ship.Warp_T = 0
             and then W.Slots (1).Ship.Transit = Hover_Hold,
             "collapse turns warp off, zeroes T, and drops to Hover_Hold");
      Check (W.Slots (1).Ship.Hull = H0 - Collapse_Damage, "collapse inflicts defined hull damage");
   end Test_Inv_Bubble_Collapse_Event;

   procedure Test_Inv_Transit_Interlock is
      W, Before : World := New_World (92, [1 => Human, others => Empty]);
      E         : Event_List;
   begin
      Start ("Inv_Transit_Interlock");
      --  At 500 m (Air), Interstellar_Warp and Orbital must be refused with Interlock_Violated.
      Before := W;
      Step (W, [Cmd (1, Select_Mode, Transit_Mode'Pos (Interstellar_Warp))], E);
      Check (E.Count = 1 and then E.Items (1).Reason = Interlock_Violated,
             "Interstellar_Warp in Air is refused with Interlock_Violated");
      Check (W.Slots (1).Ship = Before.Slots (1).Ship, "refused Select_Mode leaves craft unchanged");

      Before := W;
      Step (W, [Cmd (1, Set_Warp, 1, 100, 100, 200)], E);
      Check (E.Count = 1 and then E.Items (1).Reason = Interlock_Violated,
             "Set_Warp in Hover_Hold is refused with Interlock_Violated");
      Check (W.Slots (1).Ship = Before.Slots (1).Ship, "refused Set_Warp leaves craft unchanged");

      Step (W, [Cmd (1, Select_Mode, Transit_Mode'Pos (Atmospheric_Cruise))], E);
      Check (E.Count = 1 and then E.Items (1).Reason = None
             and then W.Slots (1).Ship.Transit = Atmospheric_Cruise,
             "Atmospheric_Cruise in Air is accepted");
      Before := W;
      Step (W, [Cmd (1, Set_Warp, 1, 100, 100, 900)], E);
      Check (E.Count = 1 and then E.Items (1).Reason = Interlock_Violated,
             "throttle above Atmospheric_Cruise limit is refused");
      Check (W.Slots (1).Ship = Before.Slots (1).Ship, "refused over-limit throttle leaves craft unchanged");
   end Test_Inv_Transit_Interlock;

   procedure Test_Inv_Heat_Rate_Not_Clamp is
      use Ufo_Kern.Metric;
      W       : World := New_World (93, [1 => Human, others => Empty]);
      E       : Event_List;
      Dmg_Evs : Natural := 0;
      H0      : I64;
   begin
      Start ("Inv_Heat_Rate_Not_Clamp");
      Check (Density_Ppm (0) = Ppm_One and then Density_Ppm (500) > 0 and then Density_Ppm (100_000) = 0,
             "water > air > vacuum density");
      H0 := W.Slots (1).Ship.Hull;
      Step (W, [Cmd (1, Select_Mode, Transit_Mode'Pos (Low_Dash)),
                Cmd (1, Set_Warp, 1, 100, 200, 600)], E);
      for K in 1 .. 150 loop
         Step (W, No_Commands, E);
         Dmg_Evs := Dmg_Evs + Count_Events (E, Heat_Damage);
      end loop;
      Check (W.Slots (1).Ship.Hull_Heat > Heat_Tolerance (0),
             "high apparent speed in Air heats hull above level-0 tolerance without clamping");
      Check (Dmg_Evs > 0 and then W.Slots (1).Ship.Hull < H0,
             "insufficient hardening causes heat damage over time with Heat_Damage events");
   end Test_Inv_Heat_Rate_Not_Clamp;

   procedure Test_Inv_Felt_Field_Gradient is
      use Ufo_Kern.Crew;
      C1, C2 : Craft := New_Craft (1);
      L0, L1, L2 : Crew_Load;
   begin
      Start ("Inv_Felt_Field_Gradient");
      L0 := Load (C1);
      Check (L0.Felt_Field = 0, "Felt_Field is 0 when warp field is off");
      C1.Warp_On := True;
      C1.Warp_T := 500;
      C1.Bubble_R := 100;
      C1.Bubble_S := 100;
      L1 := Load (C1);
      Check (L1.Magnitude = L0.Magnitude, "rigid crew load is unchanged when warp is on");
      Check (L1.Felt_Field > 0, "Felt_Field is positive over 1.87 m when warp is active");
      C2 := C1;
      C2.Bubble_S := 25;   --  4x thinner wall => stronger gradient over 1.87 m
      L2 := Load (C2);
      Check (L2.Felt_Field > L1.Felt_Field, "thinner bubble wall increases Felt_Field gradient");
      C2.Hull_Accel := (96_000, 0, 0);   --  ~40 g
      Check (Load (C2).Magnitude > 35 * G and then Load (C2).Felt_Field > L2.Felt_Field,
             "neither rigid load nor Felt_Field is clamped at Witness_Extreme acceleration");
   end Test_Inv_Felt_Field_Gradient;

   procedure Test_M6_Witness_Extreme_And_Save_V3 is
      W : World := New_World (94, [1 => Human, others => Empty]);
      E : Event_List;
      L : Ufo_Kern.Motion.Limits;
   begin
      Start ("M6_Witness_Extreme_And_Save_V3");
      Check (W.Slots (1).Ship.Profile = Standard_Profile, "Standard_Profile remains default");
      Step (W, [Cmd (1, Set_Performance, Performance'Pos (Witness_Extreme))], E);
      Check (E.Count = 1 and then E.Items (1).Reason = None
             and then W.Slots (1).Ship.Profile = Witness_Extreme,
             "Witness_Extreme can be chosen at rest");
      L := Ufo_Kern.Motion.Limits_Of (Witness_Extreme);
      Check (L.Accel_Max * 4_096 >= 25 * Ufo_Kern.Crew.G
             and then L.Accel_Max * 4_096 <= 50 * Ufo_Kern.Crew.G,
             "Witness_Extreme acceleration is within 25 .. 50 g");
      declare
         Data : Ufo_Kern.Save.Encoded_World;
         Pos  : Positive := 9;
         Ver  : I64;
      begin
         Ufo_Kern.Save.Encode (W, Data);
         Ufo_Base.Codec.Get_I64 (Data, Pos, Ver);
         Check (Ver = 3, "save format version bumped to 3 for M6");
      end;
   end Test_M6_Witness_Extreme_And_Save_V3;

   procedure Test_Inv_Flight_Test_Reaches_Orbit is
      procedure Run_Profile (Seed : U64; Prof : Performance; Pre_Warp : Boolean; Tag : String) is
         W                 : World := New_World (Seed, [1 => Human, others => Empty]);
         E                 : Event_List;
         Max_Alt_M         : I64 := 0;
         Min_Hull          : I64 := 100;
         Max_Hard          : I64 := 0;
         Space_Ticks       : Natural := 0;
         Saw_Orbital       : Boolean := False;
         Heat_Dmg_Count    : Natural := 0;
         Collapse_Count    : Natural := 0;
         Top_Contact_Count : Natural := 0;
         Full_Count        : Natural := 0;
         Limit_Ticks       : constant Natural := Natural (16 * Record_Capacity + 200);
      begin
         if Prof /= Standard_Profile then
            Step (W, [Cmd (1, Set_Performance, Performance'Pos (Prof))], E);
         end if;
         if Pre_Warp then
            Step (W, [Cmd (1, Select_Mode, Transit_Mode'Pos (Atmospheric_Cruise)),
                      Cmd (1, Set_Warp, 1, 100, 100, 200)], E);
         end if;
         Step (W, [Cmd (1, Toggle_Flight_Test)], E);
         for T in 1 .. Limit_Ticks loop
            Step (W, [], E);
            for I in 1 .. E.Count loop
               case E.Items (I).What is
                  when Recorder_Full   => Full_Count := Full_Count + 1;
                  when Heat_Damage     => Heat_Dmg_Count := Heat_Dmg_Count + 1;
                  when Bubble_Collapse => Collapse_Count := Collapse_Count + 1;
                  when Top_Contact     => Top_Contact_Count := Top_Contact_Count + 1;
                  when others          => null;
               end case;
            end loop;
            declare
               C     : Craft renames W.Slots (1).Ship;
               Alt_M : constant I64 := (C.Position.Z - C.Radius) / 1_000_000;
            begin
               if Alt_M > Max_Alt_M then
                  Max_Alt_M := Alt_M;
               end if;
               if I64 (C.Hull) < Min_Hull then
                  Min_Hull := I64 (C.Hull);
               end if;
               if I64 (C.Hardening) > Max_Hard then
                  Max_Hard := I64 (C.Hardening);
               end if;
               if Alt_M >= 20_000 and then C.Transit = Orbital then
                  Saw_Orbital := True;
               end if;
               if Alt_M > 100_000 and then C.Mode = Flight_Test then
                  Space_Ticks := Space_Ticks + 1;
               end if;
            end;
            exit when Full_Count > 0;
         end loop;
         Check (W.Slots (1).Ship.Test_Samples >= 2_048,
                Tag & ": recorder capacity covers ascent and orbital flight (>= 2048 samples)");
         Check (Full_Count = 1 and then W.Slots (1).Ship.Mode = Manual
                and then W.Slots (1).Ship.Export_Ready,
                Tag & ": test ends on Recorder_Full in Manual with export ready");
         Check (Saw_Orbital, Tag & ": switches to Orbital mode from 20 km");
         Check (Max_Alt_M > 100_000 and then Space_Ticks > 640,
                Tag & ": reaches space (>100 km) and continues flying in space");
         Check (Max_Hard >= 1, Tag & ": sets hardening during atmospheric passage");
         Check (Min_Hull = 100 and then Heat_Dmg_Count = 0 and then Collapse_Count = 0
                and then Top_Contact_Count = 0,
                Tag & ": hull stays 100 with zero heat damage, collapse or top contact");
      end Run_Profile;
   begin
      Start ("Inv_Flight_Test_Reaches_Orbit");
      Run_Profile (2026, Standard_Profile, False, "standard");
      Run_Profile (2027, Test_Profile, False, "test_profile");
      Run_Profile (2028, Standard_Profile, True, "pre_warp");
   end Test_Inv_Flight_Test_Reaches_Orbit;

   procedure Test_Cockpit_Recorder_Full_Event is
      use Ufo_Kern.Cockpit;
      W       : constant World := New_World (2029, [1 => Human, others => Empty]);
      DL_Nom  : Draw_List;
      DL_On   : Draw_List;
      DL_Full : Draw_List;
      Same_N  : Boolean := True;
      Same_On : Boolean := True;
   begin
      Start ("Cockpit_Recorder_Full_Event");
      Build_Cockpit (W, 1, 50, False, 99, 0, DL_Nom);
      Build_Cockpit (W, 1, 50, False, 4, 0, DL_On);
      Build_Cockpit (W, 1, 50, False, 23, Record_Capacity, DL_Full);
      Same_N := DL_Full.Count = DL_Nom.Count;
      if Same_N then
         for I in 1 .. DL_Full.Count loop
            if DL_Full.Ops (I) /= DL_Nom.Ops (I) then
               Same_N := False;
               exit;
            end if;
         end loop;
      end if;
      Same_On := DL_Full.Count = DL_On.Count;
      if Same_On then
         for I in 1 .. DL_Full.Count loop
            if DL_Full.Ops (I) /= DL_On.Ops (I) then
               Same_On := False;
               exit;
            end if;
         end loop;
      end if;
      Check (DL_Full.Count > 0 and then not Same_N and then not Same_On,
             "event code 23 renders a distinct recorder-full label (not NOMINAL or FLIGHT TEST ACTIVE)");
   end Test_Cockpit_Recorder_Full_Event;

begin
   Test_Base_Ints;
   Test_Base_Hash;
   Test_Base_Rng;
   Test_Base_Codec;
   Test_Base_Trig;
   Test_Base_Crc32;
   Test_Base_Hypot;
   Test_Inv_Sea_Height_Pure;
   Test_Inv_Sea_Height_Bounded;
   Test_Inv_Roundtrip_Identity;
   Test_Inv_Format_Version_Checked;
   Test_Inv_Bounds_Hold;
   Test_Inv_Attitude_Unit_Length;
   Test_Attitude_Quarter_Turn;
   Test_Inv_Tick_Is_Exact;
   Test_Inv_Command_Order;
   Test_Inv_Interlock_Refuses_Cleanly;
   Test_Inv_Slot_Switch_Keeps_Craft;
   Test_Inv_Rotation_Leaves_Trajectory;
   Test_Inv_Seed_Reproduces_Run;
   Test_Inv_Mode_Toggle_Returns_Manual;
   Test_Inv_Replay_Same_Hash;
   Test_Inv_No_Aero_Force;
   Test_Inv_Hold_Against_Wind;
   Test_Inv_Velocity_Continuity;
   Test_Inv_Arrives_Exactly;
   Test_Inv_Rate_Continuity;
   Test_Performance_Profiles;
   Test_Inv_Contact_Is_An_Event;
   Test_Inv_Destroyed_Is_Final;
   Test_Inv_Felt_Is_Proper_Acceleration;
   Test_Inv_Felt_Rotation_Terms;
   Test_Inv_Crew_Load_Never_Steers;
   Test_Inv_Shape_Data_Consistent;
   Test_Inv_Auto_Arrives;
   Test_Inv_Auto_Landing_Soft;
   Test_Inv_Landed_Hovers;
   Test_Inv_Disturbance_Is_Pure;
   Test_Inv_Programme_From_Seed;
   Test_Inv_Manoeuvre_Ends_Defined;
   Test_Inv_Spin_And_Rocking_Leave_Trajectory;
   Test_Inv_Formation_Holds;
   Test_AI_Profiles;
   Test_Inv_Sensor_Data_Never_Steers;
   Test_Inv_Sample_Rate_Exact;
   Test_Inv_Recorder_Bounded_Visible;
   Test_Inv_Recorder_Matches_Replay;
   Test_Inv_Record_Roundtrip;
   Test_Inv_Record_Checked;
   Test_Inv_Music_Deterministic;
   Test_Inv_Cockpit_Draw_List_Valid;
   Test_Inv_Metric_Reciprocal;
   Test_Inv_Energy_Balance;
   Test_Inv_Bubble_Collapse_Event;
   Test_Inv_Transit_Interlock;
   Test_Inv_Heat_Rate_Not_Clamp;
   Test_Inv_Felt_Field_Gradient;
   Test_M6_Witness_Extreme_And_Save_V3;
   Test_Inv_Flight_Test_Reaches_Orbit;
   Test_Cockpit_Recorder_Full_Event;
   Finish;
end Kern_Tests;
