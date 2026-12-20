"""Generate the launchd plist embedded in the menu app."""
import base64
import plistlib
import sys
from pathlib import Path

helper = {
    "Label": "local.plugged.power",
    "ProgramArguments": ["/bin/bash", "-c", Path(sys.argv[1]).read_text()],
    "KeepAlive": True,
    "RunAtLoad": True,
    "ThrottleInterval": 5,
}
payload = base64.b64encode(plistlib.dumps(helper)).decode("ascii")
Path(sys.argv[2]).write_text(f'let payload = "{payload}"\n')
