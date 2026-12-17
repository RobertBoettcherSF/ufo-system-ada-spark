with Ufo_System_Tests;

--  Probe for the test runner itself: one deliberately failing test.
--  run-tests.sh expects this program to exit with a non-zero status.
procedure Verdict_Probe is
   procedure Failing is
   begin
      Ufo_System_Tests.Assert (False, "deliberate failure");
   end Failing;
begin
   Ufo_System_Tests.Register_Test ("deliberate failure", Failing'Unrestricted_Access);
   Ufo_System_Tests.Run_All_Tests;
end Verdict_Probe;
