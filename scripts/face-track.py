#!/usr/bin/python3
"""Where is the face in front of the camera? One JSON line per detection on stdout, for Octo's eyes.

  {"seen": true, "x": 0.31, "y": 0.52}   the middle of the biggest face, 0..1 across the picture
  {"seen": false}                        no face

Only the colour camera is used (never the IR one Howdy scans with), pictures stay in this process
and are never saved. The shell starts it while a face scan runs and ends it afterwards.
usage: face-track.py [/dev/video0]
"""
import glob
import json
import os
import signal
import sys
import time

import cv2

DEVICE = sys.argv[1] if len(sys.argv) > 1 else "/dev/video0"
MODELS = ["/usr/share/howdy/models/face_detection_yunet_*.onnx"]
FPS = 12

running = True


def stop(*_):
    global running
    running = False


signal.signal(signal.SIGTERM, stop)
signal.signal(signal.SIGINT, stop)
signal.signal(signal.SIGHUP, stop)


def say(obj):
    sys.stdout.write(json.dumps(obj) + "\n")
    sys.stdout.flush()


def main():
    models = sorted(glob.glob(MODELS[0]))
    if not models:
        say({"error": "no face detection model"})
        return 1
    cap = cv2.VideoCapture(DEVICE, cv2.CAP_V4L2)
    if not cap.isOpened():
        say({"error": "cannot open " + DEVICE})
        return 1
    cap.set(cv2.CAP_PROP_BUFFERSIZE, 1)
    detector = None
    gray_frames = 0
    period = 1.0 / FPS
    while running:
        started = time.time()
        ok, frame = cap.read()
        if not ok or frame is None:
            time.sleep(0.1)
            continue
        h, w = frame.shape[:2]
        scale = 320.0 / w
        small = cv2.resize(frame, (320, max(1, int(h * scale))))
        # the IR camera gives grey pictures: never track on that one
        if abs(float(small[:, :, 0].mean()) - float(small[:, :, 2].mean())) < 0.5 and float(small.std(axis=2).mean()) < 1.0:
            gray_frames += 1
            if gray_frames > 5:
                say({"error": DEVICE + " is not the colour camera"})
                return 1
        sh, sw = small.shape[:2]
        if detector is None:
            detector = cv2.FaceDetectorYN.create(models[-1], "", (sw, sh), 0.7, 0.3, 5)
        _, faces = detector.detect(small)
        if faces is None or len(faces) == 0:
            say({"seen": False})
        else:
            best = max(faces, key=lambda f: f[2] * f[3])
            say({"seen": True, "x": round(float((best[0] + best[2] / 2) / sw), 3), "y": round(float((best[1] + best[3] / 2) / sh), 3)})
        rest = period - (time.time() - started)
        if rest > 0:
            time.sleep(rest)
    cap.release()
    return 0


sys.exit(main())
