with Ufo_Base.Codec;
with Ufo_Base.Hash;
with Ufo_Base.Ints; use Ufo_Base.Ints;
with Ufo_Kern.Crew;
with Ufo_Kern.Sea;

package body Ufo_Kern.Recorder with SPARK_Mode => Off is
   --  Body outside SPARK for now (large in-out records and loops over bytes);
   --  the contracts are checked at run time (-gnata).

   procedure Clear (R : out Recorder_Set) is
   begin
      for T of R loop
         T := Empty_Track;
      end loop;
   end Clear;

   function Sample_Of (W : World; S : Slot_Index; Peak : I64) return Sample is
      C : Craft renames W.Slots (S).Ship;
      L : constant Ufo_Kern.Crew.Crew_Load := Ufo_Kern.Crew.Load (C);
   begin
      return
        [Ch_Tick         => W.Tick,
         Ch_Pos_X        => C.Position.X, Ch_Pos_Y => C.Position.Y, Ch_Pos_Z => C.Position.Z,
         Ch_Vel_X        => C.Velocity.X, Ch_Vel_Y => C.Velocity.Y, Ch_Vel_Z => C.Velocity.Z,
         Ch_Hull_Acc_X   => C.Hull_Accel.X, Ch_Hull_Acc_Y => C.Hull_Accel.Y, Ch_Hull_Acc_Z => C.Hull_Accel.Z,
         Ch_Felt_X       => L.Middle.X, Ch_Felt_Y => L.Middle.Y, Ch_Felt_Z => L.Middle.Z,
         Ch_Felt_Peak    => Peak,
         Ch_Felt_Edge    => L.Edge_Max,
         Ch_Head_Feet    => L.Head_Feet,
         Ch_Felt_Field   => L.Felt_Field,
         Ch_Att_W        => C.Attitude.W, Ch_Att_X => C.Attitude.X, Ch_Att_Y => C.Attitude.Y,
         Ch_Att_Z        => C.Attitude.Z,
         Ch_Rate_X       => C.Rates.X, Ch_Rate_Y => C.Rates.Y, Ch_Rate_Z => C.Rates.Z,
         Ch_Ground_Speed => Hypot3 (C.Velocity.X, C.Velocity.Y, 0),
         Ch_Airspeed     => Hypot3 (C.Velocity.X - W.Wind.X, C.Velocity.Y - W.Wind.Y, C.Velocity.Z - W.Wind.Z),
         Ch_Altitude     => C.Position.Z - C.Radius
                              - Ufo_Kern.Sea.Height (W.Seed, C.Position.X, C.Position.Y, W.Tick),
         Ch_Mode         => Flight_Mode'Pos (C.Mode),
         Ch_Phase        => Auto_Phase'Pos (C.Phase),
         Ch_Man_Kind     => Manoeuvre_Kind'Pos (C.Man_Kind),
         Ch_Man_Step     => C.Man_Step];
   end Sample_Of;

   procedure Observe (R : in out Recorder_Set; W : World) is
   begin
      for S in Slot_Index loop
         declare
            C : Craft renames W.Slots (S).Ship;
            T : Track renames R (S);
         begin
            if W.Slots (S).Kind /= Empty and then C.Mode = Flight_Test and then C.Test_Ticks = 1 then
               T := Empty_Track;
               T.Active := True;
               T.Test_Seed := C.Test_Seed;
               T.First_Tick := W.Tick - 1;
            end if;
            if T.Active and then W.Slots (S).Kind /= Empty and then C.Test_Seed = T.Test_Seed then
               declare
                  M : constant I64 := Ufo_Kern.Crew.Load (C).Magnitude;
               begin
                  T.Last_Tick := W.Tick;
                  T.Peak := I64'Max (T.Peak, M);
                  if M > Ufo_Kern.Crew.Mark_Low then
                     T.Over_Low := T.Over_Low + 1;
                  end if;
                  if M > Ufo_Kern.Crew.Mark_High then
                     T.Over_High := T.Over_High + 1;
                  end if;
                  if C.Test_Samples > T.Count then
                     T.Count := T.Count + 1;
                     T.Samples (Positive (T.Count)) := Sample_Of (W, S, T.Peak);
                     T.Peak := 0;
                  end if;
                  T.Active := C.Mode = Flight_Test;
               end;
            elsif T.Active then
               T.Active := False;   --  the slot was emptied or another test took over
            end if;
         end;
      end loop;
   end Observe;

   function Encoded_Size (R : Recorder_Set) return Positive is
      N : Natural := 2;
   begin
      for T of R loop
         N := N + Track_Header + Natural (T.Count) * Channel_Count;
      end loop;
      return 8 * N;
   end Encoded_Size;

   function B (V : Boolean) return I64 is (if V then 1 else 0);

   procedure Encode (R : Recorder_Set; Data : out Byte_Array) is
      Pos : Positive := 1;
      procedure Put (V : I64) is
      begin
         Ufo_Base.Codec.Put_I64 (Data, Pos, V);
      end Put;
   begin
      Data := [others => 0];
      Put (Magic);
      Put (Format_Version);
      for T of R loop
         Put (B (T.Active));
         Put (To_I64 (T.Test_Seed));
         Put (T.First_Tick);
         Put (T.Last_Tick);
         Put (T.Count);
         Put (T.Peak);
         Put (T.Over_Low);
         Put (T.Over_High);
         for I in 1 .. Natural (T.Count) loop
            for V of T.Samples (I) loop
               Put (V);
            end loop;
         end loop;
      end loop;
   end Encode;

   procedure Decode (Data : Byte_Array; R : out Recorder_Set; Status : out Decode_Status) is
      Pos : Positive := 1;
      V   : I64;
      function Room (Values : Natural) return Boolean is (Pos - 1 + 8 * Values <= Data'Length);
      procedure Get is
      begin
         Ufo_Base.Codec.Get_I64 (Data, Pos, V);
      end Get;
   begin
      Clear (R);
      Status := Ok;
      if Data'Length < 16 or else Data'Length mod 8 /= 0 then
         Status := Bad_Size;
         return;
      end if;
      Get;
      if V /= Magic then
         Status := Bad_Magic;
         return;
      end if;
      Get;
      if V /= Format_Version then
         Status := Bad_Version;
         return;
      end if;
      for T of R loop
         if not Room (Track_Header) then
            Status := Bad_Size;
            exit;
         end if;
         Get;
         if V not in 0 .. 1 then
            Status := Bad_Value;
            exit;
         end if;
         T.Active := V = 1;
         Get;
         T.Test_Seed := To_U64 (V);
         Get;
         if V not in Tick_Count then
            Status := Bad_Value;
            exit;
         end if;
         T.First_Tick := V;
         Get;
         if V not in T.First_Tick .. Tick_Count'Last then
            Status := Bad_Value;
            exit;
         end if;
         T.Last_Tick := V;
         Get;
         if V not in 0 .. Record_Capacity then
            Status := Bad_Value;
            exit;
         end if;
         T.Count := V;
         Get;
         if V < 0 then
            Status := Bad_Value;
            exit;
         end if;
         T.Peak := V;
         Get;
         if V not in Test_Count then
            Status := Bad_Value;
            exit;
         end if;
         T.Over_Low := V;
         Get;
         if V not in 0 .. T.Over_Low then
            Status := Bad_Value;
            exit;
         end if;
         T.Over_High := V;
         if not Room (Natural (T.Count) * Channel_Count) then
            Status := Bad_Size;
            exit;
         end if;
         for I in 1 .. Natural (T.Count) loop
            for X of T.Samples (I) loop
               Get;
               X := V;
            end loop;
         end loop;
      end loop;
      if Status = Ok and then Pos /= Data'Length + 1 then
         Status := Bad_Size;
      end if;
      if Status /= Ok then
         Clear (R);
      end if;
   end Decode;

   function Recorder_Hash (R : Recorder_Set) return U64 is
      Data : Byte_Array (1 .. Encoded_Size (R));
   begin
      Encode (R, Data);
      return Ufo_Base.Hash.Of_Bytes (Data);
   end Recorder_Hash;

end Ufo_Kern.Recorder;
