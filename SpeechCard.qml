import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// The pop-up's card: a big microphone, the text it heard, and Copy.
BorderSurface {
  id: root
  required property var dictation
  required property var strings
  signal closeRequested()

  readonly property color ink: Commons.Color.popups.text
  readonly property bool recording: dictation.phase === "recording"
  readonly property bool hasWords: dictation.words.trim() !== ""
  readonly property string status: {
    if (dictation.phase === "failed") return strings.t("error." + dictation.problem)
    if (dictation.justCopied) return strings.t("copied")
    if (recording) return strings.t("recording").arg(Math.floor(dictation.seconds / 60) + ":" + String(dictation.seconds % 60).padStart(2, "0"))
    if (dictation.phase === "idle") return strings.t(hasWords ? "more" : "idle")
    return strings.t("" + dictation.phase)
  }
  function tint(color, alpha) { return Qt.rgba(color.r, color.g, color.b, alpha) }
  function takeKeys() { keys.forceActiveFocus() }

  implicitWidth: Style.space(520)
  implicitHeight: column.implicitHeight + Style.space(48)
  radius: Style.cornerRadius
  color: Commons.Color.popups.background
  borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Math.max(1, Style.space(2)))

  // Clicks on the card stay on the card.
  MouseArea { anchors.fill: parent; onClicked: root.takeKeys() }

  // Space records and stops, Enter copies, Esc stops and then closes. While the
  // text is being edited, Space and Enter type as usual and Ctrl+Enter copies.
  Item {
    id: keys
    focus: true
    Keys.onPressed: function(event) {
      if (event.isAutoRepeat) return
      if (event.key === Qt.Key_Space) root.dictation.toggle()
      else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.matches(StandardKey.Copy)) root.dictation.copy()
      else if (event.key === Qt.Key_Escape) root.back()
      else return
      event.accepted = true
    }
  }
  function back() {
    if (dictation.listening) dictation.cancel()
    else closeRequested()
  }

  Button {
    anchors.top: parent.top
    anchors.right: parent.right
    anchors.margins: Style.space(10)
    z: 1
    iconText: "󰅖"
    foreground: root.ink
    onClicked: root.closeRequested()
  }

  Column {
    id: column
    anchors.left: parent.left
    anchors.right: parent.right
    anchors.top: parent.top
    anchors.margins: Style.space(24)
    spacing: Style.space(16)

    Rectangle {
      id: mic
      anchors.horizontalCenter: parent.horizontalCenter
      width: Style.space(88)
      height: width
      radius: width / 2
      readonly property color tone: root.recording ? Commons.Color.urgent : Commons.Color.accent
      color: root.recording ? tone : root.tint(tone, micMouse.containsMouse ? 0.28 : 0.16)
      border.width: Math.max(1, Style.space(2))
      border.color: tone
      opacity: root.dictation.phase === "starting" || root.dictation.phase === "transcribing" ? 0.5 : 1
      Behavior on color { ColorAnimation { duration: Style.duration(120) } }

      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        // A stop sign while it records, dots while it writes.
        text: root.recording ? "󰓛" : root.dictation.phase === "transcribing" ? "󰇘" : "󰍬"
        color: root.recording ? Commons.Color.popups.background : mic.tone
        font.family: Style.font.family
        font.pixelSize: Style.space(40)
      }
      MouseArea {
        id: micMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { root.takeKeys(); root.dictation.toggle() }
      }
    }

    Text {
      width: parent.width
      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.WordWrap
      textFormat: Text.PlainText
      text: root.status
      color: root.dictation.phase === "failed" ? Commons.Color.urgent : root.ink
      opacity: root.dictation.phase === "failed" ? 1 : 0.7
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }

    Rectangle {
      width: parent.width
      height: Style.space(170)
      radius: Style.cornerRadius
      color: root.tint(root.ink, 0.05)
      border.width: Math.max(1, Style.space(1))
      border.color: root.tint(root.ink, edit.activeFocus ? 0.35 : 0.12)

      Flickable {
        id: flick
        anchors.fill: parent
        anchors.margins: Style.space(12)
        contentWidth: width
        contentHeight: Math.max(height, edit.implicitHeight)
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        function follow(r) {
          if (contentY > r.y) contentY = r.y
          else if (contentY + height < r.y + r.height) contentY = r.y + r.height - height
        }

        TextEdit {
          id: edit
          width: flick.width
          height: flick.contentHeight
          textFormat: TextEdit.PlainText
          wrapMode: TextEdit.Wrap
          readOnly: root.dictation.busy
          selectByMouse: true
          color: root.ink
          selectionColor: root.tint(Commons.Color.accent, 0.4)
          selectedTextColor: root.ink
          font.family: Style.font.family
          font.pixelSize: Style.font.subtitle
          onCursorRectangleChanged: flick.follow(cursorRectangle)
          onTextChanged: if (root.dictation.words !== text) root.dictation.words = text
          Keys.onPressed: function(event) {
            if (event.key === Qt.Key_Escape) root.takeKeys()
            else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ControlModifier)) root.dictation.copy()
            else return
            event.accepted = true
          }
          function show() {
            if (text === root.dictation.words) return
            text = root.dictation.words
            cursorPosition = length
          }
          Component.onCompleted: show()
          Connections { target: root.dictation; function onWordsChanged() { edit.show() } }
        }
      }
      Text {
        anchors.centerIn: parent
        visible: edit.text === "" && !edit.activeFocus
        textFormat: Text.PlainText
        text: root.strings.t("empty")
        color: root.ink
        opacity: 0.4
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }
    }

    Item {
      width: parent.width
      implicitHeight: copyButton.implicitHeight
      Button {
        id: clearButton
        anchors.left: parent.left
        text: root.strings.t("clear")
        foreground: root.ink
        enabled: root.hasWords && !root.dictation.busy
        opacity: enabled ? 1 : 0.35
        onClicked: { root.dictation.words = ""; root.takeKeys() }
      }
      Button {
        id: copyButton
        anchors.right: parent.right
        text: root.strings.t("copy")
        iconText: root.dictation.justCopied ? "󰄬" : "󰆏"
        bordered: true
        selected: enabled
        foreground: root.ink
        enabled: root.hasWords && !root.dictation.busy
        opacity: enabled ? 1 : 0.35
        onClicked: root.dictation.copy()
      }
    }
  }
}
