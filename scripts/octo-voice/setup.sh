#!/bin/sh
# One-time setup for Octo's voice: a private Python environment and the speech model, all in
# ~/.cache/quickshell/voice (delete that folder to remove everything). Needs `uv` and `parec`.
#   Downloads: hassil and moonshine-voice (PyPI), and two English Moonshine models from download.moonshine.ai:
#   tiny (44 MB, the fallback) and small streaming (143 MB, the one used).
set -e
dir="${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/voice"
mkdir -p "$dir"
[ -x "$dir/venv/bin/python" ] || uv venv --python python3 "$dir/venv" -q
uv pip install --python "$dir/venv/bin/python" -q hassil moonshine-voice
"$dir/venv/bin/python" -I - "$dir/models" <<'EOF'
import sys
from pathlib import Path
import moonshine_voice as m
# the small model is the fallback, the streaming one (143 MB) is what the daemon uses
for arch in (m.ModelArch.TINY, m.ModelArch.SMALL_STREAMING):
    root, _ = m.get_model_for_language("en", arch, cache_root=Path(sys.argv[1]))
    print("model ready:", root)
EOF
echo "Octo's voice is set up. Turn it on in Settings > Assistant."
