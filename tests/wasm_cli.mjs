// Script runner for the WASM host ABI (same script format as app/ufo_cli.adb).
// Usage: node tests/wasm_cli.mjs <wasm-path> <script-path> [--out-dir <dir>]
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import { dirname, basename, join } from "node:path";

const args = process.argv.slice(2);
let wasmPath = "";
let scriptPath = "";
let outDir = "";
for (let i = 0; i < args.length; i++) {
  if (args[i] === "--out-dir" && i + 1 < args.length) {
    outDir = args[++i];
  } else if (!wasmPath) {
    wasmPath = args[i];
  } else if (!scriptPath) {
    scriptPath = args[i];
  }
}
if (!wasmPath || !scriptPath) {
  console.error("usage: node tests/wasm_cli.mjs <wasm-path> <script-path> [--out-dir <dir>]");
  process.exit(2);
}

const KIND = {
  noop: 0,
  translate: 1,
  rotate: 2,
  hold: 3,
  controller: 4,
  destination: 5,
  auto: 6,
  flighttest: 7,
  performance: 8,
  shape: 9,
  formation: 10,
  aiprofile: 11,
  lowobs: 12,
  sensor: 13,
  mode: 14,
  warp: 15,
  hardening: 16,
};

const MODE_NAME = ["MANUAL", "AUTO", "FLIGHT_TEST"];
const PHASE_NAME = ["IDLE", "CRUISE", "APPROACH", "ARRIVED", "LANDING", "LANDED"];

function split64(v) {
  const u = BigInt.asUintN(64, BigInt(v));
  const lo = Number(u & 0xffffffffn) | 0;
  const hi = Number((u >> 32n) & 0xffffffffn) | 0;
  return [lo, hi];
}

function joinU64(lo, hi) {
  return (BigInt(hi >>> 0) << 32n) | BigInt(lo >>> 0);
}

function joinI64(lo, hi) {
  return BigInt.asIntN(64, joinU64(lo, hi));
}

function hex16(u64) {
  return u64.toString(16).padStart(16, "0");
}

function mapPath(p) {
  if (!outDir) return p;
  return join(outDir, basename(p));
}

const wasmBytes = readFileSync(wasmPath);
let mem = null;

function readCString(ptr) {
  if (!mem || !ptr) return "";
  const u8 = new Uint8Array(mem.buffer);
  let end = ptr;
  while (end < u8.length && u8[end] !== 0 && end - ptr < 512) end++;
  return new TextDecoder("utf-8").decode(u8.subarray(ptr, end));
}

const { instance } = await WebAssembly.instantiate(wasmBytes, {
  env: {
    ufo_js_trap(msgPtr, line) {
      const msg = readCString(msgPtr);
      throw new Error(`WASM last-chance trap: ${msg}:${line}`);
    },
  },
});

const ex = instance.exports;
mem = ex.memory;

const scriptLines = readFileSync(scriptPath, "utf8").split(/\r?\n/);
const pending = [];
let started = false;
let refused = 0;

function fail(lineNo, msg) {
  console.error(`${scriptPath}:${lineNo}: ${msg}`);
  process.exit(1);
}

function parseSlotKinds(s, lineNo) {
  if (s.length !== 6) fail(lineNo, "new needs 6 slot letters (H, A or E)");
  const out = [];
  for (const ch of s) {
    if (ch === "E") out.push(0);
    else if (ch === "H") out.push(1);
    else if (ch === "A") out.push(2);
    else fail(lineNo, `bad slot letter: ${ch}`);
  }
  return out;
}

function currentTick() {
  return joinI64(ex.ufo_tick_lo(), ex.ufo_tick_hi());
}

for (let i = 0; i < scriptLines.length; i++) {
  const lineNo = i + 1;
  const raw = scriptLines[i].trim();
  if (!raw || raw.startsWith("#")) continue;
  const w = raw.split(/\s+/);
  const op = w[0];

  if (op === "new") {
    if (w.length !== 3) fail(lineNo, "new <seed> <6 letters>");
    const [slo, shi] = split64(w[1]);
    const k = parseSlotKinds(w[2], lineNo);
    const rc = ex.ufo_init(slo, shi, k[0], k[1], k[2], k[3], k[4], k[5]);
    if (rc !== 0) fail(lineNo, `ufo_init refused: ${rc}`);
    started = true;
  } else if (op === "cmd") {
    if (w.length < 4 || w.length > 8) fail(lineNo, "cmd <tick> <slot> <kind> [p1..p4]");
    const tick = BigInt(w[1]);
    const slot = Number(w[2]);
    const kind = KIND[w[3]];
    if (kind === undefined) fail(lineNo, `unknown command kind: ${w[3]}`);
    const p1 = split64(w[4] ?? "0");
    const p2 = split64(w[5] ?? "0");
    const p3 = split64(w[6] ?? "0");
    const p4 = split64(w[7] ?? "0");
    pending.push({ tick, slot, kind, p1, p2, p3, p4 });
  } else if (op === "run") {
    if (!started) fail(lineNo, "run before new");
    if (w.length !== 2) fail(lineNo, "run <tick>");
    const target = BigInt(w[1]);
    if (target < currentTick()) fail(lineNo, "run target lies in the past");
    while (currentTick() < target) {
      const t = currentTick();
      for (const c of pending) {
        if (c.tick === t) {
          const rc = ex.ufo_push_cmd(
            c.slot, c.kind,
            c.p1[0], c.p1[1], c.p2[0], c.p2[1],
            c.p3[0], c.p3[1], c.p4[0], c.p4[1]
          );
          if (rc !== 0) fail(lineNo, `ufo_push_cmd failed: ${rc}`);
        }
      }
      const rc = ex.ufo_tick(1);
      if (rc !== 0) fail(lineNo, `ufo_tick failed: ${rc}`);
      const ec = ex.ufo_event_count();
      for (let e = 0; e < ec; e++) {
        if (ex.ufo_event_reason(e) !== 0) refused++;
      }
    }
  } else if (op === "hash") {
    if (!started) fail(lineNo, "hash before new");
    const t = currentTick();
    const h = joinU64(ex.ufo_hash_lo(), ex.ufo_hash_hi());
    console.log(`tick ${t} hash ${hex16(h)} refused ${refused}`);
  } else if (op === "craft") {
    if (!started) fail(lineNo, "craft before new");
    if (w.length !== 2) fail(lineNo, "craft <slot>");
    const s = Number(w[1]);
    const mode = MODE_NAME[ex.ufo_craft_mode(s)];
    const phase = PHASE_NAME[ex.ufo_craft_phase(s)];
    const hull = ex.ufo_craft_hull(s);
    const px = joinI64(ex.ufo_craft_pos_lo(s, 0), ex.ufo_craft_pos_hi(s, 0));
    const py = joinI64(ex.ufo_craft_pos_lo(s, 1), ex.ufo_craft_pos_hi(s, 1));
    const pz = joinI64(ex.ufo_craft_pos_lo(s, 2), ex.ufo_craft_pos_hi(s, 2));
    const vx = joinI64(ex.ufo_craft_vel_lo(s, 0), ex.ufo_craft_vel_hi(s, 0));
    const vy = joinI64(ex.ufo_craft_vel_lo(s, 1), ex.ufo_craft_vel_hi(s, 1));
    const vz = joinI64(ex.ufo_craft_vel_lo(s, 2), ex.ufo_craft_vel_hi(s, 2));
    console.log(`craft ${s} ${mode} ${phase} hull ${hull} pos ${px} ${py} ${pz} vel ${vx} ${vy} ${vz}`);
  } else if (op === "record") {
    if (!started) fail(lineNo, "record before new");
    const counts = [];
    for (let s = 1; s <= 6; s++) counts.push(ex.ufo_rec_samples(s));
    const rh = joinU64(ex.ufo_rec_hash_lo(), ex.ufo_rec_hash_hi());
    console.log(`record samples ${counts.join(" ")} hash ${hex16(rh)}`);
  } else if (op === "save") {
    if (!started) fail(lineNo, "save before new");
    if (w.length !== 2) fail(lineNo, "save <file>");
    const dest = mapPath(w[1]);
    mkdirSync(dirname(dest), { recursive: true });
    const wLen = ex.ufo_save_world();
    if (wLen <= 0) fail(lineNo, `ufo_save_world failed: ${wLen}`);
    const ptr = ex.ufo_buf_addr() >>> 0;
    const wBytes = new Uint8Array(mem.buffer.slice(ptr, ptr + wLen));
    const rLen = ex.ufo_save_recorder();
    if (rLen <= 0) fail(lineNo, `ufo_save_recorder failed: ${rLen}`);
    const rBytes = new Uint8Array(mem.buffer.slice(ptr, ptr + rLen));
    const combined = new Uint8Array(wLen + rLen);
    combined.set(wBytes, 0);
    combined.set(rBytes, wLen);
    writeFileSync(dest, combined);
  } else if (op === "load") {
    if (w.length !== 2) fail(lineNo, "load <file>");
    const src = mapPath(w[1]);
    const raw = readFileSync(src);
    const wSize = ex.ufo_world_save_size();
    if (raw.length < wSize) fail(lineNo, `save too small: ${src}`);
    const ptr = ex.ufo_buf_addr() >>> 0;
    new Uint8Array(mem.buffer, ptr, wSize).set(raw.subarray(0, wSize));
    const st = ex.ufo_load_world(wSize);
    if (st !== 0) fail(lineNo, `ufo_load_world refused: ${st}`);
    if (raw.length > wSize) {
      const rLen = raw.length - wSize;
      new Uint8Array(mem.buffer, ptr, rLen).set(raw.subarray(wSize));
      const rst = ex.ufo_load_recorder(rLen);
      if (rst !== 0) fail(lineNo, `ufo_load_recorder refused: ${rst}`);
    }
    started = true;
  } else if (op === "export") {
    if (!started) fail(lineNo, "export before new");
    if (w.length !== 3) fail(lineNo, "export <slot> <file>");
    const s = Number(w[1]);
    const dest = mapPath(w[2]);
    mkdirSync(dirname(dest), { recursive: true });
    const eLen = ex.ufo_export_record(s);
    if (eLen <= 0) fail(lineNo, `ufo_export_record failed: ${eLen}`);
    const ptr = ex.ufo_buf_addr() >>> 0;
    writeFileSync(dest, new Uint8Array(mem.buffer.slice(ptr, ptr + eLen)));
  } else {
    fail(lineNo, `unknown directive: ${op}`);
  }
}
