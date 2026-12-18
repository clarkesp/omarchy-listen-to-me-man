import QtQuick
import Quickshell.Io

// What the speech pop-up knows and does, kept apart from its looks. dictate.sh
// records and transcribes; it runs only from one click on the microphone to
// the text.
Item {
  id: root
  property string script: ""
  property bool locked: false
  onLockedChanged: if (locked) cancel()
  // idle, starting, recording, transcribing or failed
  property string phase: "idle"
  property string problem: ""
  // Everything said so far, with the user's own corrections. Kept, in memory
  // only, until the user clears it.
  property string words: ""
  property int seconds: 0
  readonly property bool listening: phase === "starting" || phase === "recording"
  readonly property bool busy: listening || phase === "transcribing"
  // True for a moment after a copy, or until the words change.
  property bool justCopied: false
  onWordsChanged: justCopied = false
  onPhaseChanged: justCopied = false

  function toggle() {
    if (root.listening) worker.write("stop\n")
    else if (!worker.running && !root.locked) {
      root.seconds = 0
      root.phase = "starting"
      worker.running = true
    }
  }
  function cancel() { if (root.listening) worker.write("cancel\n") }

  function copy() {
    if (root.busy || root.words.trim() === "" || clipboard.running) return
    clipboard.stdinEnabled = true
    clipboard.running = true
  }

  function fail(reason) {
    root.problem = ["missing", "microphone", "silence"].indexOf(reason) >= 0 ? reason : "failed"
    root.phase = "failed"
  }

  function heard(line) {
    if (line === "recording" || line === "transcribing") root.phase = line
    else if (line === "cancelled") root.phase = "idle"
    else if (line.indexOf("error ") === 0) root.fail(line.slice(6))
    else if (line.indexOf("text ") === 0) {
      // A second recording carries on after the first.
      var before = root.words.replace(/\s+$/, "")
      root.words = (before === "" ? "" : before + " ") + line.slice(5)
      root.phase = "idle"
    }
  }

  Process {
    id: worker
    command: ["bash", root.script]
    stdinEnabled: true
    stdout: SplitParser { onRead: function(line) { root.heard(line) } }
    onExited: if (root.busy) root.fail("failed")
  }

  // The words go in by stdin, so they never show in the process list.
  Process {
    id: clipboard
    command: ["wl-copy", "--type", "text/plain"]
    onStarted: {
      write(root.words.trim())
      stdinEnabled = false
    }
    onExited: function(code) { if (code === 0) root.justCopied = true; else root.fail("copy") }
  }

  Timer { interval: 2500; running: root.justCopied; onTriggered: root.justCopied = false }

  Timer {
    interval: 1000
    running: root.phase === "recording"
    repeat: true
    onTriggered: root.seconds++
  }
}
