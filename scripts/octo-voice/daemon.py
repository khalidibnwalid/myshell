#!/usr/bin/env python3
"""Octo's ears. Say "Octo", then what you want ("open Sound settings", "go to workspace 3").

Run by the shell (modules/Assistant/Voice.qml) with the private environment from setup.sh. Everything stays
on this computer: the microphone is read through `parec`, a quiet-gate finds spoken segments, and only those
go to the small English Moonshine model. A segment that does not start with the wake word is dropped at once:
it is never stored, logged or sent anywhere. Commands are matched with hassil sentence templates.

stdout, one JSON object per line:
  {"event": "ready"}
  {"event": "wake"}                              "Octo" was heard
  {"event": "heard", "text": "..."}              what came after it
  {"event": "command", "intent": ..., ..., "reply": "..."}
  {"event": "unknown", "text": "..."}            heard, but not something it can do
  {"event": "timeout"}                           "Octo" and then nothing
  {"event": "error", "text": "..."}
  only while the preview is on (Settings > Assistant is open), for showing and forgetting, never saved:
  {"event": "transcript", "text": "...", "wake": true|false}   every spoken segment, also those not for Octo
  {"event": "level", "v": 0..1}                                how far above the room's noise it is
  {"event": "skipped", "text": "..."}
stdin, one JSON object per line:
  {"type": "entities", "pages": [{"key", "name", "keywords"}], "apps": [{"id", "name", "keywords"}]}
  {"type": "preview", "on": true|false}
  {"type": "quit"}
"""
import array
import collections
import json
import math
import os
import re
import signal
import subprocess
import sys
import threading
import time
from pathlib import Path

RATE = 16000
CHUNK = 480  # samples, 30 ms
PRE_ROLL = 10  # chunks kept from before speech starts
START_CHUNKS = 3  # this many loud chunks in a row start a segment
END_SILENCE = 27  # about 0.8 s of quiet ends it
MAX_CHUNKS = 230  # 7 s: longer than any command
FLOOR_MARGIN_DB = 12.0  # how much louder than the room counts as speech
FLOOR_RISE_DB = 0.05  # how fast the room level may rise, per 30 ms chunk
MIN_CHUNKS = 8  # shorter than 0.25 s is a click, not speech
ARM_SECONDS = 7.0  # after "Octo" alone, how long it waits for the command
WAKE = re.compile(r"^(?:hey |ok |okay )?(octo|okto|octa|octor|ocho|oc to)\b")

VOICE_DIR = Path.home() / ".cache" / "quickshell" / "voice"


def emit(**event):
    print(json.dumps(event), flush=True)


def normalise(text):
    text = text.lower().replace("’", "'").replace("&", " and ")
    text = re.sub(r"[^a-z0-9' ]+", " ", text)
    return re.sub(r"\s+", " ", text).strip()


class Router:
    """Turns a sentence into one of a few things the shell can do. Nothing else is ever run."""

    def __init__(self):
        from hassil import Intents
        self.Intents = Intents
        self.pages = {}
        self.apps = {}
        self.workspace = Intents.from_dict({
            "language": "en",
            "intents": {
                "Workspace": {"data": [{"sentences": ["(go to|switch to|show|open) [the] (workspace|desktop) {n}", "workspace {n}"]}]},
                "NextWorkspace": {"data": [{"sentences": ["(go to|switch to|show) [the] next (workspace|desktop)", "next (workspace|desktop)"]}]},
                "PreviousWorkspace": {"data": [{"sentences": ["(go to|switch to|show) [the] (previous|last) (workspace|desktop)", "(previous|last) (workspace|desktop)"]}]},
            },
            "lists": {"n": {"range": {"from": 1, "to": 10}}},
        })
        self.settings = Intents.from_dict({
            "language": "en",
            "intents": {
                "OpenSettings": {"data": [{"sentences": ["(open|show|go to) [the] settings"]}]},
                "OpenPage": {"data": [{"sentences": ["(open|show|go to|take me to|switch to) [the] {page} [settings|page|panel]"]}]},
            },
        })
        self.app = Intents.from_dict({
            "language": "en",
            "intents": {"OpenApp": {"data": [{"sentences": ["(open|launch|start|show) [the] {app} [app]"]}]}},
        })

    def set_entities(self, message):
        self.pages = self._lookup([(p["key"], p["name"], p.get("keywords", "")) for p in message.get("pages", [])])
        self.apps = self._lookup([(a["id"], a["name"], " ".join(a.get("keywords", []))) for a in message.get("apps", [])])

    @staticmethod
    def _lookup(entries):
        """spoken name -> (id, shown name); names win over keywords."""
        out = {}
        for ident, name, _ in entries:
            plain = normalise(name)
            for spoken in {plain, plain.replace(" ", ""), plain.replace(" and ", " ")}:
                if spoken:
                    out.setdefault(spoken, (ident, name))
        for ident, name, keywords in entries:
            for word in keywords.split():
                word = normalise(word)
                if len(word) >= 3:
                    out.setdefault(word, (ident, name))
        return out

    def route(self, text):
        from hassil import recognize
        from hassil.intents import TextSlotList
        found = recognize(text, self.workspace)
        if found is not None:
            if found.intent.name == "Workspace":
                n = int(found.entities["n"].value)
                return {"intent": "workspace", "n": n, "reply": "Workspace %d" % n}
            by = 1 if found.intent.name == "NextWorkspace" else -1
            return {"intent": "workspace_step", "by": by, "reply": "Next workspace" if by > 0 else "Previous workspace"}
        found = recognize(text, self.settings, slot_lists={"page": TextSlotList.from_tuples([(k, k) for k in self.pages] or [("\u0000", "")])})
        if found is not None:
            if found.intent.name == "OpenSettings":
                return {"intent": "page", "key": "", "reply": "Opening Settings"}
            ident, name = self.pages[found.entities["page"].value]
            return {"intent": "page", "key": ident, "reply": "Opening %s" % name}
        found = recognize(text, self.app, slot_lists={"app": TextSlotList.from_tuples([(k, k) for k in self.apps] or [("\u0000", "")])})
        if found is not None:
            ident, name = self.apps[found.entities["app"].value]
            return {"intent": "app", "id": ident, "reply": "Opening %s" % name}
        return None


class Ears:
    def __init__(self, better=True):
        import moonshine_voice as m
        from moonshine_voice.transcriber import Transcriber
        # the bigger streaming model hears much better and can be told which words to expect; the small one is
        # the fallback when it was not downloaded (setup.sh fetches both). A missing model is never fetched here.
        models = VOICE_DIR / "models" / "download.moonshine.ai" / "model"
        small = better and (models / "small-streaming-en").is_dir()
        wanted = m.ModelArch.SMALL_STREAMING if small else m.ModelArch.TINY
        root, arch = m.get_model_for_language("en", wanted, cache_root=VOICE_DIR / "models")
        self.streaming = small
        self.transcriber = Transcriber(root, arch)
        self.set_terms([])
        self.router = Router()
        self.armed_until = 0.0
        self.lock = threading.Lock()
        # Settings > Assistant is open: it also gets the words that are not for Octo, to show and forget
        self.preview = False

    def set_terms(self, names):
        """Bias the model towards "Octo" and the names it can open, so they are heard instead of look-alikes."""
        if not self.streaming:
            return
        terms = ["Octo"]
        for name in names:
            name = str(name).strip()
            if name and "," not in name and len(name) <= 30 and name not in terms:
                terms.append(name)
        try:
            self.transcriber.set_keyterms(terms)
        except Exception as error:
            print("keyterms: %s" % error, file=sys.stderr)

    def transcribe(self, pcm):
        samples = array.array("h")
        samples.frombytes(pcm[: len(pcm) // 2 * 2])
        result = self.transcriber.transcribe_without_streaming([s / 32768.0 for s in samples], RATE)
        return normalise(" ".join(line.text for line in result.lines))

    def handle(self, text):
        emit(event="heard", text=text)
        with self.lock:
            command = self.router.route(text)
        if command is None:
            emit(event="unknown", text=text)
        else:
            emit(event="command", **command)

    def segment(self, pcm):
        """One spoken segment: wake word, or the command after one, or nothing to do with us."""
        text = self.transcribe(pcm)
        if not text:
            return
        found = WAKE.match(text)
        if self.preview:
            emit(event="transcript", text=text, wake=found is not None or time.time() < self.armed_until)
        if found:
            emit(event="wake")
            rest = text[found.end():].strip(" ,")
            if rest:
                self.armed_until = 0.0
                self.handle(rest)
            else:
                self.armed_until = time.time() + ARM_SECONDS
        elif time.time() < self.armed_until:
            self.armed_until = 0.0
            self.handle(text)
        # anything else was not for Octo: dropped here

    def listen(self):
        proc = subprocess.Popen(
            ["parec", "--raw", "--format=s16le", "--rate=%d" % RATE, "--channels=1", "--latency-msec=30"],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
        )
        signal.signal(signal.SIGTERM, lambda *_: (proc.terminate(), sys.exit(0)))
        pre = collections.deque(maxlen=PRE_ROLL)
        floor = -50.0  # the room's own noise, followed up and down
        loud = 0
        quiet = 0
        segment = None
        # after a segment too long to be a command (music, a call, a video) wait for real quiet again
        cooldown = 0
        ticks = 0
        emit(event="ready")
        try:
            while True:
                data = proc.stdout.read(CHUNK * 2)
                if not data:
                    emit(event="error", text="The microphone stream ended")
                    return
                samples = array.array("h")
                samples.frombytes(data[: len(data) // 2 * 2])
                if not samples:
                    continue
                ticks += 1
                rms = math.sqrt(sum(s * s for s in samples) / len(samples))
                db = 20 * math.log10(max(rms, 1.0) / 32768.0)
                # speech is clearly louder than the room; the room's level drops fast and rises slowly, so a
                # fan, music or a noisy microphone stops counting as speech after a few seconds
                speaking = db > floor + FLOOR_MARGIN_DB
                if db < floor:
                    floor = floor * 0.9 + db * 0.1
                else:
                    floor = min(floor + FLOOR_RISE_DB, db)
                if self.preview and ticks % 3 == 0:
                    emit(event="level", v=round(max(0.0, min(1.0, (db - floor) / 40.0)), 2))
                if self.armed_until and time.time() > self.armed_until and segment is None:
                    self.armed_until = 0.0
                    emit(event="timeout")
                if cooldown:
                    cooldown = cooldown - 1 if not speaking else END_SILENCE
                    continue
                if segment is None:
                    pre.append(data)
                    loud = loud + 1 if speaking else 0
                    if loud >= START_CHUNKS:
                        segment = list(pre)
                        quiet = 0
                    continue
                segment.append(data)
                quiet = 0 if speaking else quiet + 1
                if len(segment) >= MAX_CHUNKS:
                    # a command is a few seconds: this is something else, never transcribed
                    if self.preview:
                        emit(event="skipped", text="A long sound, too long to be a command: skipped without listening")
                    segment = None
                    loud = 0
                    pre.clear()
                    cooldown = END_SILENCE
                elif quiet >= END_SILENCE:
                    spoken = len(segment) - quiet
                    chunk = b"".join(segment)
                    segment = None
                    loud = 0
                    pre.clear()
                    if spoken >= MIN_CHUNKS:
                        self.segment(chunk)
        finally:
            proc.terminate()


def read_commands(ears):
    for line in sys.stdin:
        try:
            message = json.loads(line)
        except ValueError:
            continue
        if message.get("type") == "entities":
            with ears.lock:
                ears.router.set_entities(message)
                ears.set_terms([p["name"] for p in message.get("pages", [])] + [a["name"] for a in message.get("apps", [])])
        elif message.get("type") == "preview":
            ears.preview = bool(message.get("on"))
        elif message.get("type") == "quit":
            break
    # the shell closed our input: it is gone, so are we
    signal.raise_signal(signal.SIGTERM)


def main():
    # a background job: never in the way of what you are doing
    os.nice(10)
    # --model light: the tiny model (about 140 MB of memory, hears less); anything else: the better one (about 430 MB)
    better = not (len(sys.argv) > 2 and sys.argv[1] == "--model" and sys.argv[2] == "light")
    try:
        ears = Ears(better)
    except Exception as error:  # a missing environment or model: tell the shell, do not crash-loop
        emit(event="error", text="Voice is not set up (%s)" % error)
        return 1
    threading.Thread(target=read_commands, args=(ears,), daemon=True).start()
    ears.listen()
    return 0


if __name__ == "__main__":
    sys.exit(main())
