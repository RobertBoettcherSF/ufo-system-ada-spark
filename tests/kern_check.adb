with Ada.Text_IO;
with Ada.Command_Line;

package body Kern_Check is
   Tests    : Natural := 0;
   Failures : Natural := 0;
   Failed_Tests : Natural := 0;
   Current_Failed : Boolean := False;
   Current : String (1 .. 80) := [others => ' '];
   Current_Length : Natural := 0;

   procedure Close_Current is
   begin
      if Tests > 0 and then Current_Failed then
         Failed_Tests := Failed_Tests + 1;
      end if;
   end Close_Current;

   procedure Start (Name : String) is
      L : constant Natural := Natural'Min (Name'Length, Current'Length);
   begin
      Close_Current;
      Tests := Tests + 1;
      Current_Failed := False;
      Current (1 .. L) := Name (Name'First .. Name'First + L - 1);
      Current_Length := L;
   end Start;

   procedure Check (Condition : Boolean; Message : String) is
   begin
      if not Condition then
         Failures := Failures + 1;
         Current_Failed := True;
         Ada.Text_IO.Put_Line ("FAIL " & Current (1 .. Current_Length) & ": " & Message);
      end if;
   end Check;

   procedure Finish is
   begin
      Close_Current;
      Ada.Text_IO.Put_Line ("kern tests:" & Natural'Image (Tests) & " tests," & Natural'Image (Failed_Tests)
                            & " failed," & Natural'Image (Failures) & " failed checks");
      if Failures > 0 then
         Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
      end if;
   end Finish;
end Kern_Check;
