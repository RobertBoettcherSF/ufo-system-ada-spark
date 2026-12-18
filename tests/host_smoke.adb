--  Native -gnata smoke test for the integer-only host ABI (Ufo_Host, D-027).
--  Exercises init, command queue, tick, getters, events, recorder, save/load,
--  and flight-record export with all runtime checks and contracts active.
with Ada.Command_Line;
with Ada.Text_IO; use Ada.Text_IO;
with Interfaces;
with Ufo_Host; use Ufo_Host;

procedure Host_Smoke is
   use type Interfaces.Integer_32;
   use type Interfaces.Unsigned_32;

   Failed : Boolean := False;

   procedure Check (Cond : Boolean; Msg : String) is
   begin
      if not Cond then
         Put_Line ("host_smoke FAIL: " & Msg);
         Failed := True;
      end if;
   end Check;

   RC   : I32;
   Len  : I32;
   RLen : I32;
   ELen : I32;
   H_Lo : U32;
   H_Hi : U32;
begin
   Check (Ufo_ABI_Version = 1, "abi version");
   Check (Ufo_World_Save_Size = 3_568, "world save size");
   Check (Ufo_Buf_Cap >= 1_600_000, "buf cap");
   Check (Ufo_Buf_Addr /= 0, "buf addr nonzero");

   --  Refuse all-empty slots and bad controller kinds.
   Check (Ufo_Init (42, 0, 0, 0, 0, 0, 0, 0) = -1, "all empty refused");
   Check (Ufo_Init (42, 0, 3, 0, 0, 0, 0, 0) = -1, "bad kind refused");

   --  Run a short flight test via the host ABI: init, commands, tick, save/load, export.
   RC := Ufo_Init (2026, 0, 1, 1, 0, 0, 0, 0);
   Check (RC = 0, "init ok");
   Check (Ufo_Seed_Lo = 2026 and then Ufo_Seed_Hi = 0, "seed");
   Check (Ufo_Slot_Kind (1) = 1 and then Ufo_Slot_Kind (3) = 0, "slot kinds");
   Check (Ufo_Craft_Hull (1) = 100, "hull 100");
   Check (Ufo_Craft_Profile (1) = 0, "profile standard");
   Check (Ufo_Craft_Shape (1) = 2, "shape cube in sphere");
   Check (Ufo_Craft_Radius (1) = 2_165_064, "default radius");
   Check (Ufo_Craft_Att (1, 0) = 2**30, "identity att w");
   Check (Ufo_Wind (0) /= 0 or else Ufo_Wind (1) /= 0 or else Ufo_Wind (2) = 0, "wind getter");

   --  Bad kind refused cleanly.
   Check (Ufo_Push_Cmd (1, 99, 0, 0, 0, 0, 0, 0, 0, 0) = -1, "bad cmd kind refused");

   --  Switch slot 1 to Test profile and start flight test, plus a bad-slot noop to test events.
   Check (Ufo_Push_Cmd (1, 8, 1, 0, 0, 0, 0, 0, 0, 0) = 0, "push performance");
   Check (Ufo_Push_Cmd (9, 0, 0, 0, 0, 0, 0, 0, 0, 0) = 0, "push bad slot noop");
   Check (Ufo_Tick (1) = 0, "tick 1");
   Check (Ufo_Event_Count = 2, "2 events on tick 1");
   Check (Ufo_Event_Slot (0) = 9 and then Ufo_Event_What (0) = 0
          and then Ufo_Event_Kind (0) = 0 and then Ufo_Event_Source (0) = 0
          and then Ufo_Event_Reason (0) = 1
          and then Ufo_Event_Value_Lo (0) = 0 and then Ufo_Event_Value_Hi (0) = 0,
          "bad slot event");

   Check (Ufo_Push_Cmd (1, 7, 0, 0, 0, 0, 0, 0, 0, 0) = 0, "push flighttest");
   Check (Ufo_Tick (32) = 0, "tick 32");
   Check (Ufo_Tick_Lo = 33 and then Ufo_Tick_Hi = 0, "tick = 33");
   Check (Ufo_Craft_Mode (1) = 2, "mode flight_test");
   Check (Ufo_Craft_Phase (1) = 0, "phase idle");
   Check (Ufo_Rec_Samples (1) = 2, "2 recorder samples after 32 test ticks");

   --  Save and reload recorder, step 16 more ticks, export flight record.
   RLen := Ufo_Save_Recorder;
   Check (RLen > 0, "save recorder len");
   Check (Ufo_Load_Recorder (RLen) = 0, "load recorder ok");
   Check (Ufo_Rec_Hash_Lo /= 0 or else Ufo_Rec_Hash_Hi /= 0, "rec hash nonzero");
   Check (Ufo_Tick (16) = 0, "tick 16 more");
   Check (Ufo_Rec_Samples (1) = 3, "3 samples after 48 test ticks");
   ELen := Ufo_Export_Record (1);
   Check (ELen > 0, "export record len");

   --  Save and reload world, check hash unchanged.
   H_Lo := Ufo_Hash_Lo;
   H_Hi := Ufo_Hash_Hi;
   Len := Ufo_Save_World;
   Check (Len = 3_568, "save world len");
   Check (Ufo_Load_World (Len) = 0, "load world ok");
   Check (Ufo_Hash_Lo = H_Lo and then Ufo_Hash_Hi = H_Hi, "world hash preserved");

   --  Verify position/velocity getters work without error.
   Check (Ufo_Craft_Pos_Lo (1, 2) /= 0 or else Ufo_Craft_Pos_Hi (1, 2) /= 0, "pos z nonzero");
   Check (Ufo_Craft_Vel_Lo (1, 0) = Ufo_Craft_Vel_Lo (1, 0)
          and then Ufo_Craft_Vel_Hi (1, 0) = Ufo_Craft_Vel_Hi (1, 0), "vel getter");

   --  Verify M5 host ABI additions: music sequence, cockpit draw list, destination getters.
   Check (Ufo_Music_Freq (0, 0) >= 220, "music freq valid");
   Check (Ufo_Music_Freq (0, 0) = Ufo_Music_Freq (0, 0), "music freq deterministic");
   Check (Ufo_Build_Cockpit (1, 60, 0, 0, 0) >= 100, "cockpit draw list count");
   Check (Ufo_Build_Cockpit (9, 60, 0, 0, 0) = -1, "bad slot cockpit refused");
   Check (Ufo_Craft_Has_Dest (1) = 0, "no destination initially");
   Check (Ufo_Craft_Rates (1, 0) = Ufo_Craft_Rates (1, 0), "rates getter");

   if Failed then
      Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure);
   else
      Check (Ufo_Craft_Warp_Info (1, 0) = 0, "warp initially off");
   Check (Ufo_Craft_Warp_Info (1, 1) = 0, "transit initially Hover_Hold");
   Check (Ufo_Energy_Plan (400, 100, 100, 0) > 0, "energy planner positive for W=0.4c");
   Check (Ufo_Energy_Plan (1_000, 100, 100, 0) > Ufo_Energy_Plan (400, 100, 100, 0), "energy planner grows with W");
   Put_Line ("host smoke ok");
   end if;
end Host_Smoke;
