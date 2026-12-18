# Listen to Me Man: notes for agents

An Omarchy shell bar widget (id `io.github.clarkesp.listen-to-me-man`). Its button
opens a pop-up that turns speech into text to copy.

- Version lives in `manifest.json` only.
- `README.md` lists what each file does.
- `dictate.sh` and `Dictation.qml` talk in lines: the top of `dictate.sh` lists them.

## Rules

1. **The microphone is on only between two clicks.** `dictate.sh` drops the
   recording when its stdin closes, so it cannot outlive the bar. Locking the
   session cancels the recording too.
2. **Nothing leaves the computer.** The only network use is `dictate.sh setup`,
   which the user runs, and it checks what it downloaded.
3. **Nothing spoken is kept.** Recordings go to the runtime directory (memory)
   and are deleted at once. The text lives in `Dictation.words` only.
4. **The user closes the pop-up and clears the text.** Copy does neither, and the
   pop-up must not block the windows around it.
5. **Commands run by argv**, never through a shell string with data in it. The
   text reaches `wl-copy` by stdin. All text shown is plain.

## Things worth knowing

- Whisper writes words such as "you" for silence, so the voice detection model is
  always used.
- `--audio-ctx` fits Whisper's window to the recording: about twice as fast for a
  short prompt.
- Stop `pw-record` with TERM: bash starts background jobs with INT ignored.
- Test with the stand-ins in `tests/`, not the user's microphone, and do not open
  the pop-up on the user's screen while they work.
- A symlinked plugin loads new QML only after `omarchy-restart-shell`.
