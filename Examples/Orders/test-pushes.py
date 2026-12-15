"""Run the Orders UI test and inject real Simulator notifications at its checkpoints."""

import argparse
import os
from pathlib import Path
import subprocess
import sys

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("device", help="iPhone simulator UDID")
parser.add_argument("--scheme", choices=["Orders", "Orders Forwarding"], default="Orders")
args = parser.parse_args()
example = Path(__file__).resolve().parent

command = [
    "xcodebuild", "test", "-project", str(example / "Orders.xcodeproj"),
    "-scheme", args.scheme, "-destination", "id=" + args.device,
    "-parallel-testing-enabled", "NO", "-testLanguage", "en", "-testRegion", "US",
]
with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                      env={**os.environ, "NSUnbufferedIO": "YES"}, text=True) as build:
    for line in build.stdout:
        print(line, end="", flush=True)
        if "Deliver order.apns while " in line and "t =" in line:
            subprocess.run(["xcrun", "simctl", "push", args.device,
                            str(example.parent / "order.apns")], check=True)
    sys.exit(build.wait())
