with Kern_Check; use Kern_Check;

--  Probe for the test framework itself: one deliberately failing check.
--  run-tests.sh expects this program to exit with a non-zero status.
procedure Verdict_Probe is
begin
   Start ("Deliberate_Failure");
   Check (False, "deliberate failure");
   Finish;
end Verdict_Probe;
