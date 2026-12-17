--  Bidirectional contract check.
--  Usage: inv_check <spec dir> <contract document> <test dir>
--  Every "-- INV: Name" comment in a .ads file of <spec dir> needs a table row
--  "| Name | ..." in the contract document and a test "procedure Test_Inv_Name"
--  in a .adb file of <test dir>; every row and every such test needs its INV.
--  Each problem is printed as "inv: file:line: message"; the exit status is 1
--  when there is any problem.
with Ada.Text_IO;
with Ada.Directories;
with Ada.Command_Line;
with Ada.Strings.Unbounded; use Ada.Strings.Unbounded;

procedure Inv_Check is
   package IO renames Ada.Text_IO;
   package Dirs renames Ada.Directories;
   package CL renames Ada.Command_Line;

   Max_Items : constant := 1000;

   type Item is record
      Name : Unbounded_String;
      File : Unbounded_String;
      Line : Natural := 0;
   end record;
   type Item_Array is array (1 .. Max_Items) of Item;

   type Item_Set is record
      Items : Item_Array;
      Count : Natural := 0;
   end record;

   Invs, Rows, Tests : Item_Set;
   Errors : Natural := 0;

   procedure Report (File : Unbounded_String; Line : Natural; Message : String) is
   begin
      IO.Put_Line ("inv: " & To_String (File) & ":" & Natural'Image (Line)(2 .. Natural'Image (Line)'Last)
                   & ": " & Message);
      Errors := Errors + 1;
   end Report;

   function Is_Ident_Char (C : Character) return Boolean is
     (C in 'A' .. 'Z' | 'a' .. 'z' | '0' .. '9' | '_');

   --  Identifier that starts at From (empty if none).
   function Ident_At (S : String; From : Positive) return String is
      Last : Natural := From - 1;
   begin
      while Last + 1 <= S'Last and then Is_Ident_Char (S (Last + 1)) loop
         Last := Last + 1;
      end loop;
      return S (From .. Last);
   end Ident_At;

   function Find (S, Pattern : String) return Natural is
   begin
      if Pattern'Length > S'Length then
         return 0;
      end if;
      for I in S'First .. S'Last - Pattern'Length + 1 loop
         if S (I .. I + Pattern'Length - 1) = Pattern then
            return I;
         end if;
      end loop;
      return 0;
   end Find;

   function Index_Of (Set : Item_Set; Name : String) return Natural is
   begin
      for I in 1 .. Set.Count loop
         if To_String (Set.Items (I).Name) = Name then
            return I;
         end if;
      end loop;
      return 0;
   end Index_Of;

   procedure Add (Set : in out Item_Set; Name, File : String; Line : Natural) is
   begin
      if Set.Count = Max_Items then
         Report (To_Unbounded_String (File), Line, "more than 1000 items");
         return;
      end if;
      Set.Count := Set.Count + 1;
      Set.Items (Set.Count) := (To_Unbounded_String (Name), To_Unbounded_String (File), Line);
   end Add;

   type Kind is (Spec_Kind, Doc_Kind, Test_Kind);

   procedure Scan_File (Path : String; K : Kind) is
      F : IO.File_Type;
      N : Natural := 0;
   begin
      IO.Open (F, IO.In_File, Path);
      while not IO.End_Of_File (F) loop
         declare
            S : constant String := IO.Get_Line (F);
            P : Natural;
         begin
            N := N + 1;
            case K is
               when Spec_Kind =>
                  P := Find (S, "-- INV: ");
                  if P > 0 and then P + 8 <= S'Last then
                     declare
                        Name : constant String := Ident_At (S, P + 8);
                     begin
                        if Name'Length = 0 then
                           Report (To_Unbounded_String (Path), N, "INV comment without a name");
                        elsif Index_Of (Invs, Name) > 0 then
                           Report (To_Unbounded_String (Path), N, "duplicate INV " & Name);
                        else
                           Add (Invs, Name, Path, N);
                        end if;
                     end;
                  end if;
               when Doc_Kind =>
                  if S'Length > 2 and then S (S'First .. S'First + 1) = "| " then
                     declare
                        Name : constant String := Ident_At (S, S'First + 2);
                     begin
                        if Name'Length > 0 and then Name /= "INV" then
                           Add (Rows, Name, Path, N);
                        end if;
                     end;
                  end if;
               when Test_Kind =>
                  P := Find (S, "procedure Test_Inv_");
                  if P > 0 and then P + 19 <= S'Last then
                     declare
                        Name : constant String := Ident_At (S, P + 19);
                     begin
                        if Name'Length > 0 then
                           Add (Tests, Name, Path, N);
                        end if;
                     end;
                  end if;
            end case;
         end;
      end loop;
      IO.Close (F);
   end Scan_File;

   --  Scan the files of Dir with the given extension in name order.
   procedure Scan_Dir (Dir, Ext : String; K : Kind) is
      Names : array (1 .. Max_Items) of Unbounded_String;
      Count : Natural := 0;
      Search : Dirs.Search_Type;
      E : Dirs.Directory_Entry_Type;
   begin
      Dirs.Start_Search (Search, Dir, "*." & Ext, [Dirs.Ordinary_File => True, others => False]);
      while Dirs.More_Entries (Search) loop
         Dirs.Get_Next_Entry (Search, E);
         if Count < Max_Items then
            Count := Count + 1;
            Names (Count) := To_Unbounded_String (Dirs.Full_Name (E));
         end if;
      end loop;
      Dirs.End_Search (Search);
      for I in 2 .. Count loop
         for J in reverse 2 .. I loop
            exit when Names (J - 1) <= Names (J);
            declare
               T : constant Unbounded_String := Names (J);
            begin
               Names (J) := Names (J - 1);
               Names (J - 1) := T;
            end;
         end loop;
      end loop;
      for I in 1 .. Count loop
         Scan_File (Dirs.Compose (Dir, Dirs.Simple_Name (To_String (Names (I)))), K);
      end loop;
   end Scan_Dir;

begin
   if CL.Argument_Count /= 3 then
      IO.Put_Line ("usage: inv_check <spec dir> <contract document> <test dir>");
      CL.Set_Exit_Status (CL.Failure);
      return;
   end if;
   Scan_Dir (CL.Argument (1), "ads", Spec_Kind);
   Scan_File (CL.Argument (2), Doc_Kind);
   Scan_Dir (CL.Argument (3), "adb", Test_Kind);

   for I in 1 .. Invs.Count loop
      declare
         It : Item renames Invs.Items (I);
         Name : constant String := To_String (It.Name);
      begin
         if Index_Of (Rows, Name) = 0 then
            Report (It.File, It.Line, "INV " & Name & " has no row in the contract document");
         end if;
         if Index_Of (Tests, Name) = 0 then
            Report (It.File, It.Line, "INV " & Name & " has no test Test_Inv_" & Name);
         end if;
      end;
   end loop;
   for I in 1 .. Rows.Count loop
      if Index_Of (Invs, To_String (Rows.Items (I).Name)) = 0 then
         Report (Rows.Items (I).File, Rows.Items (I).Line,
                 "row " & To_String (Rows.Items (I).Name) & " names no INV");
      end if;
   end loop;
   for I in 1 .. Tests.Count loop
      if Index_Of (Invs, To_String (Tests.Items (I).Name)) = 0 then
         Report (Tests.Items (I).File, Tests.Items (I).Line,
                 "test Test_Inv_" & To_String (Tests.Items (I).Name) & " names no INV");
      end if;
   end loop;

   if Errors > 0 then
      IO.Put_Line ("inv check failed:" & Natural'Image (Errors) & " problems");
      CL.Set_Exit_Status (CL.Failure);
   else
      IO.Put_Line ("inv ok:" & Natural'Image (Invs.Count) & " contracts, each with a document row and a test");
   end if;
end Inv_Check;
