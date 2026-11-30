#!/usr/bin/env python3
"""Prints how loud the default microphone is, as a number from 0 to 1 about 20 times a second.

Used by the assistant (modules/Assistant) for the sound wave around its border, only while Octo is
listening. It reads raw samples from `parec`, keeps nothing, and writes nothing but the level.
It ends when its output is closed or when it is stopped, and takes parec with it.
"""
import array
import math
import signal
import subprocess
import sys

RATE = 16000
CHUNK = 800  # samples: 50 ms
FLOOR_DB = -58.0  # quieter than this is silence
SPAN_DB = 40.0  # the range from silence to loud speech


def main():
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    proc = subprocess.Popen(
        ["parec", "--raw", "--format=s16le", f"--rate={RATE}", "--channels=1", "--latency-msec=40"],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
    )
    smooth = 0.0
    try:
        while True:
            data = proc.stdout.read(CHUNK * 2)
            if not data:
                break
            samples = array.array("h")
            samples.frombytes(data[: len(data) // 2 * 2])
            if not samples:
                continue
            rms = math.sqrt(sum(s * s for s in samples) / len(samples))
            db = 20 * math.log10(max(rms, 1.0) / 32768.0)
            level = max(0.0, min(1.0, (db - FLOOR_DB) / SPAN_DB))
            # quick to rise, slower to fall: the bars breathe instead of flickering
            smooth = level if level > smooth else smooth * 0.8 + level * 0.2
            print(f"{smooth:.2f}", flush=True)
    except (BrokenPipeError, KeyboardInterrupt):
        pass
    finally:
        proc.terminate()


if __name__ == "__main__":
    main()
