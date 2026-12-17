--  Script runner for the kernel: replays human commands and prints hashes.
--  It uses the same command path as the game, the network and save files.
--
--  Script lines (blank lines and lines starting with # are skipped):
--    new <seed> <six letters H, A or E>   new world, slot kinds 1 to 6
--    cmd <tick> <slot> <kind> [p1 [p2 [p3 [p4]]]]
--        kind: noop translate rotate hold controller destination auto flighttest
--              performance shape formation aiprofile lowobs sensor
--    run <tick>        step until the world reaches this tick
--    hash              print "tick <t> hash <16 hex digits> refused <n>"
--    save <file>       write the world in the save format, then the recorder
--    load <file>       read a save; a refused save stops the run
--    record            print "record samples <n per slot> hash <recorder hash>"
--    export <slot> <file>  write the flight record of that slot's last test
--    craft <slot>      print "craft <slot> <mode> <phase> hull <n> pos <x> <y> <z> vel <x> <y> <z>"
--                      (micrometres and micrometres per tick)
--  The recorder observes every step (flight-test telemetry, outside the world).
--  Commands are kept by the runner, so a load does not lose later commands.
--  Any error prints "<script>:<line>: <message>" and exits with status 1.
with Ada.Command_Line;
with Ada.Text_IO;
with Ada.Streams;
with Ada.Streams.Stream_IO;
with Ufo_Base; use Ufo_Base;
with Ufo_Base.Hash;
with Ufo_Kern; use Ufo_Kern;
with Ufo_Kern.Crafts;
with Ufo_Kern.Worlds; use Ufo_Kern.Worlds;
with Ufo_Kern.Commands; use Ufo_Kern.Commands;
with Ufo_Kern.Sim; use Ufo_Kern.Sim;
with Ufo_Kern.Save; use Ufo_Kern.Save;
with Ufo_Kern.Recorder;
with Ufo_Kern.Flight_Record;

procedure Ufo_Cli is
   use Ada.Text_IO;

   Script_Error : exception;

   Max_Script : constant := 4_096;
   type Timed is record
      Tick : Tick_Count;
      C    : Command;
   end record;
   Pending : array (1 .. Max_Script) of Timed;
   Count   : Natural := 0;

   W       : World := New_World (0, [1 => Human, others => Empty]);
   type Set_Access is access Ufo_Kern.Recorder.Recorder_Set;
   Rec     : constant Set_Access := new Ufo_Kern.Recorder.Recorder_Set;
   type Bytes_Access is access Byte_Array;
   Started : Boolean := False;
   Refused : Natural := 0;

   Max_Words : constant := 8;
   type Word is record
      First, Last : Natural := 0;
   end record;
   type Word_Array is array (1 .. Max_Words) of Word;

   Message : String (1 .. 200);
   Msg_Len : Natural := 0;

   procedure Fail (Text : String) is
   begin
      Msg_Len := Natural'Min (Text'Length, Message'Length);
      Message (1 .. Msg_Len) := Text (Text'First .. Text'First + Msg_Len - 1);
      raise Script_Error;
   end Fail;

   function Number (S : String) return I64 is
   begin
      return I64'Value (S);
   exception
      when Constraint_Error =>
         Fail ("not a number: " & S);
         return 0;
   end Number;

   function Kind_Of (S : String) return Command_Kind is
   begin
      if S = "noop" then
         return Noop;
      elsif S = "translate" then
         return Set_Translation;
      elsif S = "rotate" then
         return Set_Rotation;
      elsif S = "hold" then
         return Hold_Station;
      elsif S = "controller" then
         return Set_Slot_Controller;
      elsif S = "destination" then
         return Set_Destination;
      elsif S = "auto" then
         return Toggle_Auto;
      elsif S = "flighttest" then
         return Toggle_Flight_Test;
      elsif S = "performance" then
         return Set_Performance;
      elsif S = "shape" then
         return Set_Hull_Shape;
      elsif S = "formation" then
         return Set_Formation;
      elsif S = "aiprofile" then
         return Set_AI_Profile;
      elsif S = "lowobs" then
         return Set_Low_Observability;
      elsif S = "sensor" then
         return Set_Sensor_Effect;
      end if;
      Fail ("unknown command kind: " & S);
      return Noop;
   end Kind_Of;

   procedure Run_To (Target : Tick_Count) is
      E : Event_List;
   begin
      if Target < W.Tick then
         Fail ("run target lies in the past");
      end if;
      while W.Tick < Target loop
         declare
            N    : Natural := 0;
            List : Command_List (1 .. Max_Commands);
         begin
            for I in 1 .. Count loop
               if Pending (I).Tick = W.Tick then
                  if N = Max_Commands then
                     Fail ("more than 64 commands in one tick");
                  end if;
                  N := N + 1;
                  List (N) := Pending (I).C;
               end if;
            end loop;
            if not Can_Step (W) then
               Fail ("the world reached its last tick");
            end if;
            Step (W, List (1 .. N), E);
            Ufo_Kern.Recorder.Observe (Rec.all, W);
            for I in 1 .. E.Count loop
               if E.Items (I).Reason /= None then
                  Refused := Refused + 1;
               end if;
            end loop;
         end;
      end loop;
   end Run_To;

   procedure Write_File (Path : String; Data : Byte_Array) is
      use Ada.Streams;
      Raw : Stream_Element_Array (1 .. Stream_Element_Offset (Data'Length));
      F   : Stream_IO.File_Type;
   begin
      for I in Data'Range loop
         Raw (Stream_Element_Offset (I - Data'First + 1)) := Stream_Element (Data (I));
      end loop;
      Stream_IO.Create (F, Stream_IO.Out_File, Path);
      Stream_IO.Write (F, Raw);
      Stream_IO.Close (F);
   end Write_File;

   procedure Save_To (Path : String) is
      Size : constant Positive := Encoded_Size + Ufo_Kern.Recorder.Encoded_Size (Rec.all);
      Data : constant Bytes_Access := new Byte_Array (1 .. Size);
      Rest : constant Bytes_Access := new Byte_Array (1 .. Size - Encoded_Size);
      Part : Encoded_World;
   begin
      Encode (W, Part);
      Data (1 .. Encoded_Size) := Part;
      Ufo_Kern.Recorder.Encode (Rec.all, Rest.all);
      Data (Encoded_Size + 1 .. Size) := Rest.all;
      Write_File (Path, Data.all);
   end Save_To;

   procedure Load_From (Path : String) is
      use Ada.Streams;
      use type Stream_IO.Count;
      use type Ufo_Kern.Recorder.Decode_Status;
      F    : Stream_IO.File_Type;
      Size : Stream_IO.Count;
      St   : Decode_Status;
      RSt  : Ufo_Kern.Recorder.Decode_Status;
      Bad  : Natural;
   begin
      Stream_IO.Open (F, Stream_IO.In_File, Path);
      Size := Stream_IO.Size (F);
      if Size < Stream_IO.Count (Encoded_Size) or else Size > 2**28 then
         Stream_IO.Close (F);
         Fail ("save has the wrong size: " & Path);
      end if;
      declare
         Raw  : Stream_Element_Array (1 .. Stream_Element_Offset (Size));
         Last : Stream_Element_Offset;
         Data : constant Bytes_Access := new Byte_Array (1 .. Positive (Size));
         Part : Encoded_World;
      begin
         Stream_IO.Read (F, Raw, Last);
         Stream_IO.Close (F);
         for I in Data'Range loop
            Data (I) := Byte (Raw (Stream_Element_Offset (I)));
         end loop;
         Part := Data (1 .. Encoded_Size);
         Decode (Part, W, St, Bad);
         if St /= Ok then
            Fail ("save refused: " & St'Image & " at value" & Bad'Image);
         end if;
         if Data'Length = Encoded_Size then
            Ufo_Kern.Recorder.Clear (Rec.all);
         else
            declare
               Rest : constant Bytes_Access := new Byte_Array (1 .. Data'Length - Encoded_Size);
            begin
               Rest.all := Data (Encoded_Size + 1 .. Data'Last);
               Ufo_Kern.Recorder.Decode (Rest.all, Rec.all, RSt);
               if RSt /= Ufo_Kern.Recorder.Ok then
                  Fail ("recorder refused: " & RSt'Image);
               end if;
            end;
         end if;
      end;
   end Load_From;

   procedure Export (Slot : I64; Path : String) is
      T : Ufo_Kern.Recorder.Track renames Rec (Slot_Index (Slot));
      H : constant Ufo_Kern.Flight_Record.Header :=
        (World_Seed => W.Seed, Test_Seed => T.Test_Seed, Slot => Slot_Index (Slot),
         First_Tick => T.First_Tick, Last_Tick => T.Last_Tick, Stop_Hash => World_Hash (W),
         Over_Low => T.Over_Low, Over_High => T.Over_High, Count => T.Count);
      Data : constant Bytes_Access := new Byte_Array (1 .. Ufo_Kern.Flight_Record.Size_Of (T.Count));
   begin
      Ufo_Kern.Flight_Record.Encode (H, T, Data.all);
      Write_File (Path, Data.all);
   end Export;

   procedure Do_Line (Line : String) is
      Words : Word_Array;
      N     : Natural := 0;
      I     : Natural := Line'First;

      function Arg (K : Positive) return String is (Line (Words (K).First .. Words (K).Last));

      procedure Need (Lo, Hi : Natural) is
      begin
         if N < Lo or else N > Hi then
            Fail ("wrong number of words for " & Arg (1));
         end if;
      end Need;
   begin
      while I <= Line'Last and then Line (I) = ' ' loop
         I := I + 1;
      end loop;
      if I > Line'Last or else Line (I) = '#' then
         return;
      end if;
      while I <= Line'Last loop
         if Line (I) = ' ' then
            I := I + 1;
         else
            if N = Max_Words then
               Fail ("too many words");
            end if;
            N := N + 1;
            Words (N).First := I;
            while I <= Line'Last and then Line (I) /= ' ' loop
               I := I + 1;
            end loop;
            Words (N).Last := I - 1;
         end if;
      end loop;
      if Arg (1) = "new" then
         Need (3, 3);
         declare
            Letters : constant String := Arg (3);
            Kinds   : Kind_Array;
         begin
            if Letters'Length /= Max_Slots then
               Fail ("need six slot letters");
            end if;
            for S in Slot_Index loop
               case Letters (Letters'First + Natural (S) - 1) is
                  when 'H' => Kinds (S) := Human;
                  when 'A' => Kinds (S) := AI;
                  when 'E' => Kinds (S) := Empty;
                  when others => Fail ("slot letters are H, A or E");
               end case;
            end loop;
            if (for all K of Kinds => K = Empty) then
               Fail ("at least one slot must be occupied");
            end if;
            W := New_World (U64'Value (Arg (2)), Kinds);
            Ufo_Kern.Recorder.Clear (Rec.all);
            Started := True;
         exception
            when Constraint_Error =>
               Fail ("seed must be 0 .. 2**64-1");
         end;
      elsif not Started then
         Fail ("the script must start with new");
      elsif Arg (1) = "cmd" then
         Need (4, 8);
         if Count = Max_Script then
            Fail ("too many commands");
         end if;
         declare
            P : array (1 .. 4) of I64 := [others => 0];
            T : constant I64 := Number (Arg (2));
         begin
            if T not in Tick_Count then
               Fail ("tick out of range");
            end if;
            for K in 5 .. N loop
               P (K - 4) := Number (Arg (K));
            end loop;
            Count := Count + 1;
            Pending (Count) := (Tick => T,
                                C    => (Slot => Number (Arg (3)), Kind => Kind_Of (Arg (4)),
                                         P1 => P (1), P2 => P (2), P3 => P (3), P4 => P (4)));
         end;
      elsif Arg (1) = "run" then
         Need (2, 2);
         declare
            T : constant I64 := Number (Arg (2));
         begin
            if T not in Tick_Count then
               Fail ("tick out of range");
            end if;
            Run_To (T);
         end;
      elsif Arg (1) = "hash" then
         Need (1, 1);
         Put_Line ("tick" & W.Tick'Image & " hash " & Ufo_Base.Hash.Hex (World_Hash (W))
                   & " refused" & Refused'Image);
      elsif Arg (1) = "record" then
         Need (1, 1);
         Put ("record samples");
         for T of Rec.all loop
            Put (T.Count'Image);
         end loop;
         Put_Line (" hash " & Ufo_Base.Hash.Hex (Ufo_Kern.Recorder.Recorder_Hash (Rec.all)));
      elsif Arg (1) = "craft" then
         Need (2, 2);
         declare
            S : constant I64 := Number (Arg (2));
         begin
            if S not in 1 .. Max_Slots then
               Fail ("slot must be 1 .. 6");
            end if;
            declare
               C : Ufo_Kern.Crafts.Craft renames W.Slots (Slot_Index (S)).Ship;
               function Img (V : I64) return String is
                 (if V < 0 then " " & V'Image else V'Image);
            begin
               Put_Line ("craft" & S'Image & " " & C.Mode'Image & " " & C.Phase'Image
                         & " hull" & C.Hull'Image
                         & " pos" & Img (I64 (C.Position.X)) & Img (I64 (C.Position.Y))
                         & Img (I64 (C.Position.Z))
                         & " vel" & Img (I64 (C.Velocity.X)) & Img (I64 (C.Velocity.Y))
                         & Img (I64 (C.Velocity.Z)));
            end;
         end;
      elsif Arg (1) = "export" then
         Need (3, 3);
         declare
            S : constant I64 := Number (Arg (2));
         begin
            if S not in 1 .. Max_Slots then
               Fail ("slot must be 1 .. 6");
            end if;
            Export (S, Arg (3));
         end;
      elsif Arg (1) = "save" then
         Need (2, 2);
         Save_To (Arg (2));
      elsif Arg (1) = "load" then
         Need (2, 2);
         Load_From (Arg (2));
      else
         Fail ("unknown word: " & Arg (1));
      end if;
   end Do_Line;

   F       : File_Type;
   Line_No : Natural := 0;
begin
   if Ada.Command_Line.Argument_Count /= 1 then
      Put_Line (Standard_Error, "usage: ufo_cli <script>");
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      return;
   end if;
   Open (F, In_File, Ada.Command_Line.Argument (1));
   while not End_Of_File (F) loop
      Line_No := Line_No + 1;
      Do_Line (Get_Line (F));
   end loop;
   Close (F);
exception
   when Script_Error =>
      Put_Line (Standard_Error, Ada.Command_Line.Argument (1) & ":" & Line_No'Image & ": "
                & Message (1 .. Msg_Len));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   when Name_Error | Use_Error =>
      Put_Line (Standard_Error, "cannot open a file named in " & Ada.Command_Line.Argument (1));
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
end Ufo_Cli;
