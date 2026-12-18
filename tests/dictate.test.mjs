// Runs dictate.sh with stand-ins for the microphone and whisper.cpp. Run: node tests/dictate.test.mjs
import { chmodSync, existsSync, mkdtempSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs"
import { spawn } from "node:child_process"
import { createServer } from "node:http"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { fileURLToPath } from "node:url"
import assert from "node:assert/strict"
import { test } from "node:test"

const script = fileURLToPath(new URL("../dictate.sh", import.meta.url))

function run(word, whisper, recorder = 'for f; do :; done; head -c 4000 /dev/zero > "$f"; trap "exit 0" INT TERM; while :; do sleep 0.05; done') {
  const dir = mkdtempSync(join(tmpdir(), "dictate-test-"))
  const bin = join(dir, "bin"), runtime = join(dir, "run"), clip = join(dir, "clip")
  mkdirSync(bin); mkdirSync(runtime)
  const models = join(dir, "data", "listen-to-me-man")
  mkdirSync(models, { recursive: true })
  if (whisper !== "no models") for (const m of ["ggml-base.en.bin", "ggml-silero-v5.1.2.bin"]) writeFileSync(join(models, m), "")
  writeFileSync(join(dir, "words"), whisper)
  const tool = (name, body) => { writeFileSync(join(bin, name), "#!/bin/bash\n" + body + "\n"); chmodSync(join(bin, name), 0o755) }
  tool("pw-record", recorder)
  tool("whisper-cli", whisper === "crash" ? "exit 3" : `cat "${dir}/words"`)
  tool("wl-copy", `cat > "${clip}"`)
  return new Promise(resolve => {
    const p = spawn("bash", [script], { env: { ...process.env, PATH: bin + ":" + process.env.PATH, XDG_RUNTIME_DIR: runtime, XDG_DATA_HOME: join(dir, "data") } })
    let out = "", sent = false
    p.stdin.on("error", () => {})
    p.stdout.on("data", d => {
      out += d
      if (sent || !out.includes("recording")) return
      sent = true
      word === null ? p.stdin.end() : p.stdin.write(word + "\n")
    })
    p.on("close", () => {
      const result = { lines: out.trim().split("\n"), clip: existsSync(clip) ? readFileSync(clip, "utf8") : null, left: readdirSync(runtime) }
      rmSync(dir, { recursive: true })
      resolve(result)
    })
  })
}

test("stop: the words come back exactly, on one line, and the recording is deleted", async () => {
  const text = "Say \"hi\" to $(whoami) & <b>é</b> * line two"
  assert.deepEqual(await run("stop", "\n Say \"hi\" to $(whoami) & <b>é</b> *\n line two\n"), { lines: ["recording", "transcribing", "text " + text], clip: null, left: [] })
})
test("silence and errors are told apart", async () => {
  const quiet = await run("stop", "\n")
  assert.deepEqual([quiet.lines.at(-1), quiet.clip, quiet.left], ["error silence", null, []])
  const broken = await run("stop", "crash")
  assert.deepEqual([broken.lines.at(-1), broken.clip, broken.left], ["error failed", null, []])
})
test("cancel, or the bar going away, throws the recording away", async () => {
  for (const word of ["cancel", null])
    assert.deepEqual(await run(word, "x"), { lines: ["recording", "cancelled"], clip: null, left: [] })
})
test("no microphone", async () => {
  assert.deepEqual(await run("stop", "x", "exit 1"), { lines: ["error microphone"], clip: null, left: [] })
})
test("models not downloaded yet", async () => {
  assert.deepEqual(await run("stop", "no models"), { lines: ["error missing"], clip: null, left: [] })
})

// The real curl, sent to a local server by a stand-in that also shortens the stall limit.
async function setup(serve, signal) {
  const dir = mkdtempSync(join(tmpdir(), "dictate-test-")), bin = join(dir, "bin"), models = join(dir, "listen-to-me-man")
  let sent = 0
  const server = createServer((_, res) => serve(res, n => { sent += n; return Buffer.alloc(n) }))
  await new Promise(r => server.listen(0, "127.0.0.1", r))
  mkdirSync(bin); mkdirSync(models)
  writeFileSync(join(models, "ggml-base.en.bin"), "") // only the small model is missing
  writeFileSync(join(bin, "curl"), `#!/bin/bash
args=()
for a; do case $a in =https) a==http ;; https://*) a=http://127.0.0.1:${server.address().port}/ ;; esac
  [[ \${args[-1]:-} == --speed-time ]] && a=1; args+=("$a"); done
exec "$REAL_CURL" "\${args[@]}"
`)
  chmodSync(join(bin, "curl"), 0o755)
  const real = process.env.PATH.split(":").map(p => join(p, "curl")).find(existsSync)
  const p = spawn("bash", [script, "setup"], { detached: true, env: { ...process.env, REAL_CURL: real, PATH: bin + ":" + process.env.PATH, XDG_DATA_HOME: dir } })
  let err = ""
  p.stderr.on("data", d => { err += d })
  p.stdout.resume()
  if (signal) {
    while (!existsSync(join(models, "ggml-silero-v5.1.2.bin.part"))) await new Promise(r => setTimeout(r, 20))
    process.kill(-p.pid, signal) // the whole group, as Ctrl+C does
  }
  const code = await new Promise(r => p.on("close", r))
  server.closeAllConnections(); server.close()
  const left = readdirSync(models)
  rmSync(dir, { recursive: true })
  return { code, err, sent, left }
}
const only = ["ggml-base.en.bin"]

test("setup: an oversized download is cut off, announced or not", async () => {
  const announced = await setup((res, data) => { res.writeHead(200, { "content-length": 5e7 }); res.write(data(1000)) })
  assert.deepEqual([announced.code, announced.left], [1, only])
  assert.match(announced.err, /curl: \(63\)/)
  const endless = await setup((res, data) => { const t = setInterval(() => res.write(data(200000)), 5); res.on("close", () => clearInterval(t)) })
  assert.deepEqual([endless.code, endless.left], [1, only])
  assert.match(endless.err, /curl: \(63\)/)
})
test("setup: a stalled download is given up", async () => {
  const r = await setup((res, data) => res.write(data(1000)))
  assert.deepEqual([r.code, r.left], [1, only])
  assert.match(r.err, /curl: \(28\)/)
})
test("setup: the wrong file is not kept", async () => {
  const r = await setup((res, data) => res.end(data(1000)))
  assert.deepEqual([r.code, r.left], [1, only])
})
test("setup: Ctrl+C leaves no partial file", async () => {
  const r = await setup((res, data) => res.write(data(1000)), "SIGINT")
  assert.deepEqual(r.left, only)
  assert.notEqual(r.code, 0)
})

test("every string in pt exists in en, and every one used exists", () => {
  const read = f => readFileSync(new URL("../" + f, import.meta.url), "utf8")
  const en = Object.keys(JSON.parse(read("i18n/en.json"))).sort()
  assert.deepEqual(Object.keys(JSON.parse(read("i18n/pt.json"))).sort(), en)
  for (const phase of ["starting", "transcribing", "error.missing", "error.microphone", "error.silence", "error.failed"]) assert.ok(en.includes(phase), phase)
  for (const [, key] of (read("SpeechCard.qml") + read("BarWidget.qml")).matchAll(/strings\.t\("([a-z.]+)"\)/g)) assert.ok(en.includes(key), key)
})
