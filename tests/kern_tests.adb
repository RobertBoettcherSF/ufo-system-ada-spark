--  Kernel and base tests. Tests named Test_Inv_<Name> belong to the contract
--  "-- INV: <Name>" in a kern specification (see docs/kern-vertraege.md).
with Kern_Check; use Kern_Check;
with Ufo_Base; use Ufo_Base;
with Ufo_Base.Ints;
with Ufo_Base.Hash;
with Ufo_Base.Rng;
with Ufo_Base.Codec;
with Ufo_Kern; use Ufo_Kern;
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;
with Ufo_Kern.Worlds; use Ufo_Kern.Worlds;
with Ufo_Kern.Save; use Ufo_Kern.Save;
with Ufo_Kern.Attitude;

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
      W.Slots (4).Ship.Destination := (5, 6, -8);
      W.Slots (4).Ship.Dest_Kind := On_Surface;
      W.Slots (4).Ship.Phase := Landed;
      W.Slots (6).Ship.Mode := Flight_Test;
      W.Slots (6).Ship.Test_Seed := U64'Last;
      W.Slots (6).Ship.Test_Ticks := Test_Count'Last;
      W.Slots (6).Ship.Test_Samples := 3;
      W.Slots (6).Ship.Export_Ready := True;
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
      Hull_1 : constant := Header_Values + 20;   --  hull of slot 1
      Pos_X_2 : constant := Header_Values + Slot_Values + 4;   --  position x of slot 2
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

begin
   Test_Base_Ints;
   Test_Base_Hash;
   Test_Base_Rng;
   Test_Base_Codec;
   Test_Inv_Roundtrip_Identity;
   Test_Inv_Format_Version_Checked;
   Test_Inv_Bounds_Hold;
   Test_Inv_Attitude_Unit_Length;
   Test_Attitude_Quarter_Turn;
   Finish;
end Kern_Tests;
