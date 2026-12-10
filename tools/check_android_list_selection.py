"""Check the last selected list after Android kills the app process."""

import re
import subprocess
import time
import xml.etree.ElementTree as ET

PACKAGE = "com.github.dickhorner.keks"
DEFAULT_LIST = "Shopping list"
OTHER_LIST = "Hardware"
DUMP = "/sdcard/keks-ui.xml"


def adb(*args):
    return subprocess.check_output(("adb", *args), text=True, timeout=30)


def find(label):
    deadline = time.monotonic() + 15
    labels = []
    while time.monotonic() < deadline:
        dump = adb("shell", "uiautomator", "dump", DUMP)
        if "dumped" not in dump:
            time.sleep(0.5)
            continue
        tree = ET.fromstring(adb("shell", "cat", DUMP))
        labels = []
        for node in tree.iter("node"):
            text = node.get("text", "")
            description = node.get("content-desc", "")
            lines = f"{text}\n{description}".splitlines()
            labels.extend(line for line in lines if line)
            if label in lines:
                bounds = re.findall(r"\d+", node.attrib["bounds"])
                left, top, right, bottom = map(int, bounds)
                if right > left and bottom > top:
                    return (left + right) // 2, (top + bottom) // 2
    raise AssertionError(f"{label!r} missing. Android accessibility labels: {labels}")


def tap(label):
    x, y = find(label)
    adb("shell", "input", "tap", str(x), str(y))


def cold_launch():
    adb("shell", "am", "force-stop", PACKAGE)
    result = adb("shell", "am", "start", "-W", "-n", f"{PACKAGE}/.MainActivity")
    if "Status: ok" not in result:
        raise AssertionError(result)


def main():
    cold_launch()
    find(DEFAULT_LIST)
    tap("New list")
    find("List name")
    adb("shell", "input", "text", OTHER_LIST)
    tap("Create")
    tap(OTHER_LIST)
    tap(DEFAULT_LIST)
    tap(DEFAULT_LIST)
    tap(OTHER_LIST)
    find(OTHER_LIST)

    for restart in range(1, 4):
        cold_launch()
        find(OTHER_LIST)
        print(f"Android cold launch {restart}: restored {OTHER_LIST}", flush=True)


if __name__ == "__main__":
    main()
