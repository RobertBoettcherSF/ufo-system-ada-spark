with Ada.Unchecked_Conversion;
with System.Storage_Elements;
with Ufo_Base; use Ufo_Base;
with Ufo_Kern; use Ufo_Kern;
with Ufo_Kern.Crafts; use Ufo_Kern.Crafts;
with Ufo_Kern.Worlds; use Ufo_Kern.Worlds;
with Ufo_Kern.Commands; use Ufo_Kern.Commands;
with Ufo_Kern.Sim; use Ufo_Kern.Sim;
with Ufo_Kern.Save; use Ufo_Kern.Save;
with Ufo_Kern.Recorder;
with Ufo_Kern.Flight_Record;
with Ufo_Kern.Music;
with Ufo_Kern.Cockpit;
with Ufo_Kern.Metric;

package body Ufo_Host is

   use type Interfaces.Integer_32;

   function To_I64 is new Ada.Unchecked_Conversion (U64, I64);
   function To_U64 is new Ada.Unchecked_Conversion (I64, U64);

   function Join_U64 (Lo, Hi : U32) return U64 is
     (U64 (Lo) or (U64 (Hi) * 2**32));

   function Join_I64 (Lo, Hi : U32) return I64 is
     (To_I64 (Join_U64 (Lo, Hi)));

   function Lo_Of (V : U64) return U32 is
     (U32 (V and 16#FFFF_FFFF#));

   function Hi_Of (V : U64) return U32 is
     (U32 (V / 2**32));

   IO_Cap : constant := 3_200_000;

   W            : World;
   Rec          : Ufo_Kern.Recorder.Recorder_Set;
   Initialized  : Boolean := False;
   Pending      : Command_List (1 .. Max_Commands);
   Pending_N    : Natural range 0 .. Max_Commands := 0;
   Last_Events  : Event_List;
   Hash_Valid   : Boolean := False;
   Cached_Hash  : U64 := 0;
   RHash_Valid  : Boolean := False;
   Cached_RHash : U64 := 0;
   IO_Buf       : Byte_Array (1 .. IO_Cap);
   Cockpit_DL   : Ufo_Kern.Cockpit.Draw_List;

   procedure Invalidate_Hashes is
   begin
      Hash_Valid := False;
      RHash_Valid := False;
   end Invalidate_Hashes;

   function Current_Hash return U64 is
   begin
      if not Hash_Valid then
         Cached_Hash := World_Hash (W);
         Hash_Valid := True;
      end if;
      return Cached_Hash;
   end Current_Hash;

   function Current_Rec_Hash return U64 is
   begin
      if not RHash_Valid then
         Cached_RHash := Ufo_Kern.Recorder.Recorder_Hash (Rec);
         RHash_Valid := True;
      end if;
      return Cached_RHash;
   end Current_Rec_Hash;

   function Valid_Slot (Slot : I32) return Boolean is
     (Initialized and then Slot >= 1 and then Slot <= I32 (Max_Slots));

   function Valid_Event (Idx : I32) return Boolean is
     (Initialized and then Idx >= 0 and then Idx < I32 (Last_Events.Count));

   function Ufo_ABI_Version return I32 is (ABI_Version);

   function Ufo_World_Save_Size return I32 is (I32 (Encoded_Size));

   function Ufo_Buf_Addr return U32 is
      use System.Storage_Elements;
      Raw : constant Integer_Address := To_Integer (IO_Buf (1)'Address);
   begin
      return U32 (Raw and 16#FFFF_FFFF#);
   end Ufo_Buf_Addr;

   function Ufo_Buf_Cap return I32 is (IO_Cap);

   function Ufo_Init (Seed_Lo, Seed_Hi : U32;
                      S1, S2, S3, S4, S5, S6 : I32) return I32 is
      Raw   : constant array (Slot_Index) of I32 := [S1, S2, S3, S4, S5, S6];
      Kinds : Kind_Array;
      Occ   : Natural := 0;
   begin
      for S in Slot_Index loop
         if Raw (S) < 0 or else Raw (S) > 2 then
            return -1;
         end if;
         Kinds (S) := Controller_Kind'Val (Raw (S));
         if Kinds (S) /= Empty then
            Occ := Occ + 1;
         end if;
      end loop;
      if Occ = 0 then
         return -1;
      end if;
      W := New_World (Join_U64 (Seed_Lo, Seed_Hi), Kinds);
      Ufo_Kern.Recorder.Clear (Rec);
      Pending_N := 0;
      Last_Events.Count := 0;
      Initialized := True;
      Invalidate_Hashes;
      return 0;
   end Ufo_Init;

   function Ufo_Push_Cmd (Slot, Kind : I32;
                          P1_Lo, P1_Hi, P2_Lo, P2_Hi,
                          P3_Lo, P3_Hi, P4_Lo, P4_Hi : U32) return I32 is
   begin
      if not Initialized then
         return -1;
      end if;
      if Kind < 0 or else Kind > Command_Kind'Pos (Command_Kind'Last) then
         return -1;
      end if;
      if Pending_N = Max_Commands then
         return -1;
      end if;
      Pending_N := Pending_N + 1;
      Pending (Pending_N) :=
        (Slot => I64 (Slot),
         Kind => Command_Kind'Val (Kind),
         P1   => Join_I64 (P1_Lo, P1_Hi),
         P2   => Join_I64 (P2_Lo, P2_Hi),
         P3   => Join_I64 (P3_Lo, P3_Hi),
         P4   => Join_I64 (P4_Lo, P4_Hi));
      return 0;
   end Ufo_Push_Cmd;

   function Ufo_Tick (Steps : I32) return I32 is
      Empty_Cmds : constant Command_List (1 .. 0) := [];
   begin
      if not Initialized or else Steps < 0 then
         return -1;
      end if;
      for K in 1 .. Steps loop
         if not Can_Step (W) then
            return -1;
         end if;
         if K = 1 then
            Step (W, Pending (1 .. Pending_N), Last_Events);
            Pending_N := 0;
         else
            Step (W, Empty_Cmds, Last_Events);
         end if;
         Ufo_Kern.Recorder.Observe (Rec, W);
      end loop;
      if Steps > 0 then
         Invalidate_Hashes;
      end if;
      return 0;
   end Ufo_Tick;

   function Ufo_Tick_Lo return U32 is
     (if Initialized then Lo_Of (To_U64 (W.Tick)) else 0);

   function Ufo_Tick_Hi return U32 is
     (if Initialized then Hi_Of (To_U64 (W.Tick)) else 0);

   function Ufo_Seed_Lo return U32 is
     (if Initialized then Lo_Of (W.Seed) else 0);

   function Ufo_Seed_Hi return U32 is
     (if Initialized then Hi_Of (W.Seed) else 0);

   function Ufo_Hash_Lo return U32 is
     (if Initialized then Lo_Of (Current_Hash) else 0);

   function Ufo_Hash_Hi return U32 is
     (if Initialized then Hi_Of (Current_Hash) else 0);

   function Ufo_Slot_Kind (Slot : I32) return I32 is
     (if Valid_Slot (Slot) then Controller_Kind'Pos (W.Slots (Slot_Index (Slot)).Kind) else -1);

   function Ufo_Craft_Mode (Slot : I32) return I32 is
     (if Valid_Slot (Slot) then Flight_Mode'Pos (W.Slots (Slot_Index (Slot)).Ship.Mode) else -1);

   function Ufo_Craft_Phase (Slot : I32) return I32 is
     (if Valid_Slot (Slot) then Auto_Phase'Pos (W.Slots (Slot_Index (Slot)).Ship.Phase) else -1);

   function Ufo_Craft_Hull (Slot : I32) return I32 is
     (if Valid_Slot (Slot) then I32 (W.Slots (Slot_Index (Slot)).Ship.Hull) else -1);

   function Pos_Of (Slot, Axis : I32) return I64 is
      P : Position_Vec renames W.Slots (Slot_Index (Slot)).Ship.Position;
   begin
      case Axis is
         when 0 => return P.X;
         when 1 => return P.Y;
         when 2 => return P.Z;
         when others => return 0;
      end case;
   end Pos_Of;

   function Vel_Of (Slot, Axis : I32) return I64 is
      V : Speed_Vec renames W.Slots (Slot_Index (Slot)).Ship.Velocity;
   begin
      case Axis is
         when 0 => return V.X;
         when 1 => return V.Y;
         when 2 => return V.Z;
         when others => return 0;
      end case;
   end Vel_Of;

   function Ufo_Craft_Pos_Lo (Slot, Axis : I32) return U32 is
     (if Valid_Slot (Slot) then Lo_Of (To_U64 (Pos_Of (Slot, Axis))) else 0);

   function Ufo_Craft_Pos_Hi (Slot, Axis : I32) return U32 is
     (if Valid_Slot (Slot) then Hi_Of (To_U64 (Pos_Of (Slot, Axis))) else 0);

   function Ufo_Craft_Vel_Lo (Slot, Axis : I32) return U32 is
     (if Valid_Slot (Slot) then Lo_Of (To_U64 (Vel_Of (Slot, Axis))) else 0);

   function Ufo_Craft_Vel_Hi (Slot, Axis : I32) return U32 is
     (if Valid_Slot (Slot) then Hi_Of (To_U64 (Vel_Of (Slot, Axis))) else 0);

   function Ufo_Craft_Att (Slot, Comp : I32) return I32 is
   begin
      if not Valid_Slot (Slot) then
         return 0;
      end if;
      declare
         Q : Quat renames W.Slots (Slot_Index (Slot)).Ship.Attitude;
      begin
         case Comp is
            when 0 => return I32 (Q.W);
            when 1 => return I32 (Q.X);
            when 2 => return I32 (Q.Y);
            when 3 => return I32 (Q.Z);
            when others => return 0;
         end case;
      end;
   end Ufo_Craft_Att;

   function Ufo_Craft_Profile (Slot : I32) return I32 is
     (if Valid_Slot (Slot) then Performance'Pos (W.Slots (Slot_Index (Slot)).Ship.Profile) else -1);

   function Ufo_Craft_Shape (Slot : I32) return I32 is
     (if Valid_Slot (Slot) then Hull_Shape'Pos (W.Slots (Slot_Index (Slot)).Ship.Shape) else -1);

   function Ufo_Craft_Radius (Slot : I32) return I32 is
     (if Valid_Slot (Slot) then I32 (W.Slots (Slot_Index (Slot)).Ship.Radius) else -1);

   function Ufo_Wind (Axis : I32) return I32 is
   begin
      if not Initialized then
         return 0;
      end if;
      case Axis is
         when 0 => return I32 (W.Wind.X);
         when 1 => return I32 (W.Wind.Y);
         when 2 => return I32 (W.Wind.Z);
         when others => return 0;
      end case;
   end Ufo_Wind;

   function Ufo_Event_Count return I32 is
     (if Initialized then I32 (Last_Events.Count) else 0);

   function Ufo_Event_Slot (Idx : I32) return I32 is
     (if Valid_Event (Idx) then I32 (Last_Events.Items (Natural (Idx) + 1).Slot) else -1);

   function Ufo_Event_What (Idx : I32) return I32 is
     (if Valid_Event (Idx) then Event_Kind'Pos (Last_Events.Items (Natural (Idx) + 1).What) else -1);

   function Ufo_Event_Kind (Idx : I32) return I32 is
     (if Valid_Event (Idx) then Command_Kind'Pos (Last_Events.Items (Natural (Idx) + 1).Kind) else -1);

   function Ufo_Event_Source (Idx : I32) return I32 is
     (if Valid_Event (Idx) then Source_Kind'Pos (Last_Events.Items (Natural (Idx) + 1).Source) else -1);

   function Ufo_Event_Reason (Idx : I32) return I32 is
     (if Valid_Event (Idx) then Refusal'Pos (Last_Events.Items (Natural (Idx) + 1).Reason) else -1);

   function Ufo_Event_Value_Lo (Idx : I32) return U32 is
     (if Valid_Event (Idx) then Lo_Of (To_U64 (Last_Events.Items (Natural (Idx) + 1).Value)) else 0);

   function Ufo_Event_Value_Hi (Idx : I32) return U32 is
     (if Valid_Event (Idx) then Hi_Of (To_U64 (Last_Events.Items (Natural (Idx) + 1).Value)) else 0);

   function Ufo_Rec_Samples (Slot : I32) return I32 is
     (if Valid_Slot (Slot) then I32 (Rec (Slot_Index (Slot)).Count) else -1);

   function Ufo_Rec_Hash_Lo return U32 is
     (if Initialized then Lo_Of (Current_Rec_Hash) else 0);

   function Ufo_Rec_Hash_Hi return U32 is
     (if Initialized then Hi_Of (Current_Rec_Hash) else 0);

   function Ufo_Save_World return I32 is
      Part : Encoded_World;
   begin
      if not Initialized then
         return -1;
      end if;
      Encode (W, Part);
      IO_Buf (1 .. Encoded_Size) := Part;
      return I32 (Encoded_Size);
   end Ufo_Save_World;

   function Ufo_Load_World (Len : I32) return I32 is
      Part : Encoded_World;
      St   : Decode_Status;
      Bad  : Natural;
   begin
      if Len /= I32 (Encoded_Size) then
         return -1;
      end if;
      Part := IO_Buf (1 .. Encoded_Size);
      Decode (Part, W, St, Bad);
      if St = Ok then
         Ufo_Kern.Recorder.Clear (Rec);
         Pending_N := 0;
         Last_Events.Count := 0;
         Initialized := True;
         Invalidate_Hashes;
      end if;
      return Decode_Status'Pos (St);
   end Ufo_Load_World;

   function Ufo_Save_Recorder return I32 is
      Sz : Positive;
   begin
      if not Initialized then
         return -1;
      end if;
      Sz := Ufo_Kern.Recorder.Encoded_Size (Rec);
      if Sz > IO_Cap then
         return -1;
      end if;
      Ufo_Kern.Recorder.Encode (Rec, IO_Buf (1 .. Sz));
      return I32 (Sz);
   end Ufo_Save_Recorder;

   function Ufo_Load_Recorder (Len : I32) return I32 is
      St : Ufo_Kern.Recorder.Decode_Status;
   begin
      if not Initialized or else Len < 1 or else Len > IO_Cap then
         return -1;
      end if;
      Ufo_Kern.Recorder.Decode (IO_Buf (1 .. Positive (Len)), Rec, St);
      Invalidate_Hashes;
      return Ufo_Kern.Recorder.Decode_Status'Pos (St);
   end Ufo_Load_Recorder;

   function Ufo_Export_Record (Slot : I32) return I32 is
   begin
      if not Valid_Slot (Slot) then
         return -1;
      end if;
      declare
         S  : constant Slot_Index := Slot_Index (Slot);
         T  : Ufo_Kern.Recorder.Track renames Rec (S);
         Sz : constant Positive := Ufo_Kern.Flight_Record.Size_Of (T.Count);
         H  : constant Ufo_Kern.Flight_Record.Header :=
           (World_Seed => W.Seed,
            Test_Seed  => T.Test_Seed,
            Slot       => S,
            First_Tick => T.First_Tick,
            Last_Tick  => T.Last_Tick,
            Stop_Hash  => Current_Hash,
            Over_Low   => T.Over_Low,
            Over_High  => T.Over_High,
            Count      => T.Count);
      begin
         if Sz > IO_Cap then
            return -1;
         end if;
         Ufo_Kern.Flight_Record.Encode (H, T, IO_Buf (1 .. Sz));
         return I32 (Sz);
      end;
   end Ufo_Export_Record;

   procedure Put_I32_LE (At_Idx : Positive; V : I32) is
      use type Interfaces.Unsigned_32;
      function To_U32 is new Ada.Unchecked_Conversion (I32, U32);
      U : constant U32 := To_U32 (V);
   begin
      IO_Buf (At_Idx)     := Byte (U and 16#FF#);
      IO_Buf (At_Idx + 1) := Byte ((U / 2**8) and 16#FF#);
      IO_Buf (At_Idx + 2) := Byte ((U / 2**16) and 16#FF#);
      IO_Buf (At_Idx + 3) := Byte ((U / 2**24) and 16#FF#);
   end Put_I32_LE;

   function Ufo_Craft_Has_Dest (Slot : I32) return I32 is
   begin
      if not Valid_Slot (Slot) then
         return -1;
      end if;
      return (if W.Slots (Slot_Index (Slot)).Ship.Has_Destination then 1 else 0);
   end Ufo_Craft_Has_Dest;

   function Ufo_Craft_Dest_Lo (Slot, Axis : I32) return U32 is
      P : Position_Vec;
   begin
      if not Valid_Slot (Slot) then
         return 0;
      end if;
      P := W.Slots (Slot_Index (Slot)).Ship.Destination;
      case Axis is
         when 0 => return Lo_Of (To_U64 (P.X));
         when 1 => return Lo_Of (To_U64 (P.Y));
         when 2 => return Lo_Of (To_U64 (P.Z));
         when others => return 0;
      end case;
   end Ufo_Craft_Dest_Lo;

   function Ufo_Craft_Dest_Hi (Slot, Axis : I32) return U32 is
      P : Position_Vec;
   begin
      if not Valid_Slot (Slot) then
         return 0;
      end if;
      P := W.Slots (Slot_Index (Slot)).Ship.Destination;
      case Axis is
         when 0 => return Hi_Of (To_U64 (P.X));
         when 1 => return Hi_Of (To_U64 (P.Y));
         when 2 => return Hi_Of (To_U64 (P.Z));
         when others => return 0;
      end case;
   end Ufo_Craft_Dest_Hi;

   function Ufo_Craft_Dest_Kind (Slot : I32) return I32 is
   begin
      if not Valid_Slot (Slot) then
         return -1;
      end if;
      return Destination_Kind'Pos (W.Slots (Slot_Index (Slot)).Ship.Dest_Kind);
   end Ufo_Craft_Dest_Kind;

   function Ufo_Craft_Rates (Slot, Axis : I32) return I32 is
      R : Rate_Vec;
   begin
      if not Valid_Slot (Slot) then
         return 0;
      end if;
      R := W.Slots (Slot_Index (Slot)).Ship.Rates;
      case Axis is
         when 0 => return I32 (R.X);
         when 1 => return I32 (R.Y);
         when 2 => return I32 (R.Z);
         when others => return 0;
      end case;
   end Ufo_Craft_Rates;

   function Ufo_Music_Freq (Beat_Lo, Beat_Hi : U32) return I32 is
   begin
      if not Initialized then
         return -1;
      end if;
      return I32 (Ufo_Kern.Music.Beat_Freq_Hz (W.Seed, Join_U64 (Beat_Lo, Beat_Hi)));
   end Ufo_Music_Freq;

   function Ufo_Build_Cockpit (Slot, Throttle_Pct, Spin_On,
                               Event_Code, Event_Val : I32) return I32 is
      Pos : Positive := 1;
   begin
      if not Valid_Slot (Slot) then
         return -1;
      end if;
      Ufo_Kern.Cockpit.Build_Cockpit
        (W            => W,
         Slot         => Slot_Index (Slot),
         Throttle_Pct => I64 (Throttle_Pct),
         Spin_On      => Spin_On /= 0,
         Event_Code   => I64 (Event_Code),
         Event_Val    => I64 (Event_Val),
         List         => Cockpit_DL);
      for I in 1 .. Cockpit_DL.Count loop
         declare
            Op : Ufo_Kern.Cockpit.Draw_Op renames Cockpit_DL.Ops (I);
         begin
            Put_I32_LE (Pos,      I32 (Op.Kind));
            Put_I32_LE (Pos + 4,  I32 (Op.A));
            Put_I32_LE (Pos + 8,  I32 (Op.B));
            Put_I32_LE (Pos + 12, I32 (Op.C));
            Put_I32_LE (Pos + 16, I32 (Op.D));
            Put_I32_LE (Pos + 20, I32 (Op.E));
            Put_I32_LE (Pos + 24, I32 (Op.F));
            Pos := Pos + 28;
         end;
      end loop;
      return I32 (Cockpit_DL.Count);
   end Ufo_Build_Cockpit;

   function Ufo_Craft_Warp_Info (Slot, Field : I32) return I32 is
   begin
      if not Valid_Slot (Slot) then
         return -1;
      end if;
      declare
         C : Craft renames W.Slots (Slot_Index (Slot)).Ship;
         K : constant I64 := Ufo_Kern.Metric.Field_K_Ppm (C.Warp_T, C.Warp_On);
         W_Mc : constant I64 := Ufo_Kern.Metric.Apparent_W_Mc (C.Warp_T, C.Warp_On);
      begin
         case Field is
            when 0  => return (if C.Warp_On then 1 else 0);
            when 1  => return I32 (Transit_Mode'Pos (C.Transit));
            when 2  => return I32 (C.Bubble_R);
            when 3  => return I32 (C.Bubble_S);
            when 4  => return I32 (C.Warp_T);
            when 5  => return I32 (C.Hardening);
            when 6  => return I32 (Ufo_Kern.Metric.Blueshift_Ppm (W_Mc));
            when 7  => return I32 (Ufo_Kern.Metric.Refractive_Index_Ppm (K));
            when 8  => return I32 (W_Mc);
            when 9  => return I32 (Ufo_Kern.Metric.Stability_Margin (C.Bubble_R, C.Bubble_S, C.Warp_T, C.Warp_On));
            when 10 => return I32 (Performance'Pos (C.Profile));
            when 11 => return I32 ((C.Reactor * 100) / Ufo_Kern.Metric.Reactor_Max);
            when 12 => return I32 (C.Hull_Heat);
            when others => return -1;
         end case;
      end;
   end Ufo_Craft_Warp_Info;

   function Ufo_Energy_Plan (W_Mc, R_Dm, S_Cm, Hardening : I32) return I32 is
   begin
      if W_Mc not in 0 .. 10_000
        or else I64 (R_Dm) not in Bubble_Radius
        or else I64 (S_Cm) not in Bubble_Wall
        or else I64 (Hardening) not in Hardening_Level
      then
         return -1;
      end if;
      declare
         Rate : constant I64 :=
           Ufo_Kern.Metric.Energy_Rate_Per_Sec (I64 (W_Mc), I64 (R_Dm), I64 (S_Cm), I64 (Hardening));
      begin
         return (if Rate > I64 (I32'Last) then I32'Last else I32 (Rate));
      end;
   end Ufo_Energy_Plan;

end Ufo_Host;
