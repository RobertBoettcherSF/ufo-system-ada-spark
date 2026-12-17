with Ufo_Base.Codec;
with Ufo_Base.Hash;
with Ufo_Base.Ints;
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;
with Ufo_Kern.Attitude;

package body Ufo_Kern.Save with SPARK_Mode => Off is
   --  Body outside SPARK for now (nested procedures with side effects);
   --  the contracts in the specification are checked at run time (-gnata).

   type Value_Array is array (1 .. Value_Count) of I64;

   function B (V : Boolean) return I64 is (if V then 1 else 0);

   procedure Encode (W : World; Data : out Encoded_World) is
      Vals : Value_Array := [others => 0];
      N    : Natural := 0;
      Pos  : Positive := 1;

      procedure Put (V : I64) is
      begin
         N := N + 1;
         Vals (N) := V;
      end Put;

      procedure Put3 (X, Y, Z : I64) is
      begin
         Put (X);
         Put (Y);
         Put (Z);
      end Put3;
   begin
      Put (Magic);
      Put (Format_Version);
      Put (W.Tick);
      Put (Ufo_Base.Ints.To_I64 (W.Seed));
      Put (Ufo_Base.Ints.To_I64 (W.Rng_State));
      Put3 (W.Wind.X, W.Wind.Y, W.Wind.Z);
      for S in Slot_Index loop
         declare
            L : Slot renames W.Slots (S);
            C : Craft renames L.Ship;
         begin
            Put (Controller_Kind'Pos (L.Kind));
            Put (AI_Profile'Pos (L.Profile));
            Put (C.Radius);
            Put3 (C.Position.X, C.Position.Y, C.Position.Z);
            Put3 (C.Velocity.X, C.Velocity.Y, C.Velocity.Z);
            Put3 (C.Demand.X, C.Demand.Y, C.Demand.Z);
            Put (C.Attitude.W);
            Put3 (C.Attitude.X, C.Attitude.Y, C.Attitude.Z);
            Put3 (C.Rates.X, C.Rates.Y, C.Rates.Z);
            Put (C.Hull);
            Put (Flight_Mode'Pos (C.Mode));
            Put (B (C.Has_Destination));
            Put3 (C.Destination.X, C.Destination.Y, C.Destination.Z);
            Put (Destination_Kind'Pos (C.Dest_Kind));
            Put (Auto_Phase'Pos (C.Phase));
            Put (Ufo_Base.Ints.To_I64 (C.Test_Seed));
            Put (C.Test_Ticks);
            Put (C.Test_Samples);
            Put (B (C.Export_Ready));
         end;
      end loop;
      pragma Assert (N = Value_Count);
      Data := [others => 0];
      for V of Vals loop
         Ufo_Base.Codec.Put_I64 (Data, Pos, V);
      end loop;
   end Encode;

   procedure Decode (Data      : Encoded_World;
                     W         : out World;
                     Status    : out Decode_Status;
                     Bad_Index : out Natural)
   is
      Vals : Value_Array;
      Pos  : Positive := 1;
      Idx  : Positive := 1;
      R    : World := New_World (0, [1 => Human, others => Empty]);
      V    : I64;

      --  Reads the next value into V; on the first value outside Lo .. Hi
      --  the decode is refused (Status, Bad_Index) and V is set to Lo so that
      --  the scan can finish; R is then thrown away.
      procedure Take (Lo, Hi : I64) is
      begin
         V := Vals (Idx);
         if Status = Ok and then V not in Lo .. Hi then
            Status := Bad_Value;
            Bad_Index := Idx;
         end if;
         if Status /= Ok then
            V := Lo;
         end if;
         Idx := Idx + 1;
      end Take;

      procedure Take_Coord (C : out Coord) is
      begin
         Take (Coord'First, Coord'Last);
         C := V;
      end Take_Coord;

      procedure Take_Speed (C : out Speed) is
      begin
         Take (Speed'First, Speed'Last);
         C := V;
      end Take_Speed;

      procedure Take_Rate (C : out Rate) is
      begin
         Take (Rate'First, Rate'Last);
         C := V;
      end Take_Rate;

      procedure Take_Part (C : out Quat_Part) is
      begin
         Take (Quat_Part'First, Quat_Part'Last);
         C := V;
      end Take_Part;

      procedure Take_Bool (C : out Boolean) is
      begin
         Take (0, 1);
         C := V = 1;
      end Take_Bool;

      procedure Take_Bits (C : out U64) is
      begin
         C := Ufo_Base.Ints.To_U64 (Vals (Idx));
         Idx := Idx + 1;
      end Take_Bits;
   begin
      for I in Vals'Range loop
         Ufo_Base.Codec.Get_I64 (Data, Pos, Vals (I));
      end loop;
      Status := Ok;
      Bad_Index := 0;
      if Vals (1) /= Magic then
         Status := Bad_Magic;
         Bad_Index := 1;
      elsif Vals (2) /= Format_Version then
         Status := Bad_Version;
         Bad_Index := 2;
      else
         Idx := 3;
         Take (Tick_Count'First, Tick_Count'Last);
         R.Tick := V;
         Take_Bits (R.Seed);
         Take_Bits (R.Rng_State);
         Take_Speed (R.Wind.X);
         Take_Speed (R.Wind.Y);
         Take_Speed (R.Wind.Z);
         for S in Slot_Index loop
            declare
               L : Slot renames R.Slots (S);
               C : Craft renames L.Ship;
            begin
               Take (0, Controller_Kind'Pos (Controller_Kind'Last));
               L.Kind := Controller_Kind'Val (V);
               Take (0, AI_Profile'Pos (AI_Profile'Last));
               L.Profile := AI_Profile'Val (V);
               Take (Radius_Range'First, Radius_Range'Last);
               C.Radius := V;
               Take_Coord (C.Position.X);
               Take_Coord (C.Position.Y);
               Take_Coord (C.Position.Z);
               Take_Speed (C.Velocity.X);
               Take_Speed (C.Velocity.Y);
               Take_Speed (C.Velocity.Z);
               Take_Speed (C.Demand.X);
               Take_Speed (C.Demand.Y);
               Take_Speed (C.Demand.Z);
               Take_Part (C.Attitude.W);
               Take_Part (C.Attitude.X);
               Take_Part (C.Attitude.Y);
               Take_Part (C.Attitude.Z);
               if Status = Ok and then not Ufo_Kern.Attitude.Is_Unit (C.Attitude) then
                  Status := Bad_Value;
                  Bad_Index := Idx - 4;   --  first attitude value of this slot
               end if;
               Take_Rate (C.Rates.X);
               Take_Rate (C.Rates.Y);
               Take_Rate (C.Rates.Z);
               Take (Hull_Range'First, Hull_Range'Last);
               C.Hull := V;
               Take (0, Flight_Mode'Pos (Flight_Mode'Last));
               C.Mode := Flight_Mode'Val (V);
               Take_Bool (C.Has_Destination);
               Take_Coord (C.Destination.X);
               Take_Coord (C.Destination.Y);
               Take_Coord (C.Destination.Z);
               Take (0, Destination_Kind'Pos (Destination_Kind'Last));
               C.Dest_Kind := Destination_Kind'Val (V);
               Take (0, Auto_Phase'Pos (Auto_Phase'Last));
               C.Phase := Auto_Phase'Val (V);
               Take_Bits (C.Test_Seed);
               Take (Test_Count'First, Test_Count'Last);
               C.Test_Ticks := V;
               Take (Test_Count'First, Test_Count'Last);
               C.Test_Samples := V;
               Take_Bool (C.Export_Ready);
            end;
         end loop;
         pragma Assert (Idx = Value_Count + 1);
         if Status = Ok and then Occupied (R) = 0 then
            Status := Bad_Value;
            Bad_Index := Header_Values + 1;  --  kind of slot 1
         end if;
      end if;
      if Status = Ok then
         W := R;
      else
         W := New_World (0, [1 => Human, others => Empty]);
      end if;
   end Decode;

   function World_Hash (W : World) return U64 is
      Data : Encoded_World;
   begin
      Encode (W, Data);
      return Ufo_Base.Hash.Of_Bytes (Data);
   end World_Hash;

end Ufo_Kern.Save;
