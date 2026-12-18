#!/usr/bin/env node
// Verify web/template.html handles Recorder_Full (what === 4) and guards
// potentially craft-destroying actions with the approved confirmation dialog.
import fs from "node:fs";

const html = fs.readFileSync(new URL("../web/template.html", import.meta.url), "utf8");
let failed = 0;

function check(cond, msg) {
  if (!cond) {
    console.error("FAIL web_ui_check: " + msg);
    failed++;
  }
}

check(html.includes("EVT_RECORDER_FULL = 23"), "EVT_RECORDER_FULL = 23 constant defined");
check(/what === 4[\s\S]{0,200}EVT_RECORDER_FULL/.test(html), "pollEvents handles what === 4 (Recorder_Full) and sets EVT_RECORDER_FULL");
check(html.includes("You really want to do this? Craft may be destroyed"), "exact English destruction warning present");
check(html.includes('id="confirm-danger-dialog"'), "confirm-danger-dialog element present");
check(html.includes('id="btn-danger-continue"') && html.includes('id="btn-danger-cancel"'), "continue and cancel buttons present");
check(/de:[\s\S]*?dangerConfirm:/m.test(html) || /"de":[\s\S]*?dangerConfirm:/m.test(html), "German translation of dangerConfirm present");
check(/"es":[\s\S]*?dangerConfirm:/m.test(html), "Spanish translation of dangerConfirm present");
check(/"fr":[\s\S]*?dangerConfirm:/m.test(html), "French translation of dangerConfirm present");
check(html.includes("confirmIfDangerous"), "confirmIfDangerous guard implemented and used");

if (failed > 0) {
  console.error(`web_ui_check: ${failed} check(s) failed`);
  process.exit(1);
}
console.log("web ui check ok: Recorder_Full event + destruction confirmation dialog verified");
