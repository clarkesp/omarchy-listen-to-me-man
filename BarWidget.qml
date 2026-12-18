import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Ui

// Listen to Me Man: a microphone for the bar. It opens a pop-up in the middle of
// the screen: record there, see the text, correct it, copy it.
//
// Nothing runs until the microphone in the pop-up is clicked.
BarWidget {
  id: root
  moduleName: "io.github.clarkesp.listen-to-me-man"
  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // By other names: inside the card, its own properties would hide these ids.
  readonly property var speech: dictation
  readonly property var texts: strings
  property bool speechOpen: false
  // Locking the session throws the recording away, and none starts behind the lock.
  readonly property bool sessionLocked: bar ? bar.sessionLocked === true : false

  function openSpeech() {
    if (dictation.phase === "failed") dictation.phase = "idle"
    root.speechOpen = true
  }
  function closeSpeech() {
    dictation.cancel()
    root.speechOpen = false
  }

  Dictation {
    id: dictation
    locked: root.sessionLocked
    script: decodeURIComponent(String(Qt.resolvedUrl("dictate.sh")).replace(/^file:\/\//, ""))
  }

  // For a hotkey: omarchy-shell io.github.clarkesp.listen-to-me-man toggle
  // opens the pop-up, then starts and stops the recording.
  ShellIpc {
    target: "io.github.clarkesp.listen-to-me-man"
    function toggle(): void { if (root.speechOpen) dictation.toggle(); else root.openSpeech() }
    function close(): void { root.closeSpeech() }
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // Red while it listens, a check mark for a moment after a copy.
    active: dictation.phase === "recording"
    text: dictation.justCopied ? "󰄬" : "󰍬"
    tooltipText: strings.t(dictation.justCopied ? "copied" : "tooltip")
    onPressed: root.speechOpen ? root.closeSpeech() : root.openSpeech()
  }

  OverlayWindow {
    id: speechWindow
    shown: root.speechOpen
    WlrLayershell.namespace: "listen-to-me-man"
    // It stays up until the user closes it, and only the card takes clicks and
    // keys: everything around it works as usual, to paste while it is open.
    shownKeyboardFocus: WlrKeyboardFocus.OnDemand
    mask: Region { item: speechCard }
    onContentRevealedChanged: if (contentRevealed) speechCard.takeKeys()

    SpeechCard {
      id: speechCard
      anchors.centerIn: parent
      width: Math.min(implicitWidth, parent.width - Style.space(40))
      height: implicitHeight
      dictation: root.speech
      strings: root.texts
      onCloseRequested: root.closeSpeech()
    }
  }
}
