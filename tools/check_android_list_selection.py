"""Check the last selected list across Android launch paths."""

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


def launch():
    result = adb(
        "shell", "am", "start", "-W", "-a", "android.intent.action.MAIN",
        "-c", "android.intent.category.LAUNCHER", "-f", "0x10200000",
        "-n", f"{PACKAGE}/.MainActivity",
    )
    if "Status: ok" not in result:
        raise AssertionError(result)


def wait_for(description, condition):
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline:
        if condition():
            return
        time.sleep(0.25)
    raise AssertionError(description)


def app_in_foreground():
    activities = adb("shell", "dumpsys", "activity", "activities")
    return any(
        PACKAGE in line for line in activities.splitlines()
        if "mResumedActivity:" in line or "topResumedActivity=" in line
    )


def app_in_recents():
    tasks = adb("shell", "dumpsys", "activity", "recents")
    return any(PACKAGE in line for line in tasks.splitlines() if "Recent #" in line)


def leave_with_back():
    wait_for("K.E.K.S. was not in the foreground before Back", app_in_foreground)
    for _ in range(3):
        adb("shell", "input", "keyevent", "KEYCODE_BACK")
        if not app_in_foreground():
            return
    wait_for("Back did not leave K.E.K.S.", lambda: not app_in_foreground())


def swipe_from_recents():
    if not app_in_recents():
        raise AssertionError("K.E.K.S. was missing from Recents before the swipe")
    adb("shell", "input", "keyevent", "KEYCODE_HOME")
    wait_for("Home did not leave K.E.K.S.", lambda: not app_in_foreground())
    adb("shell", "input", "keyevent", "KEYCODE_APP_SWITCH")
    adb("shell", "uiautomator", "dump", DUMP)
    overview = adb("shell", "cat", DUMP)
    tree = ET.fromstring(overview)
    cards = [node for node in tree.iter("node") if node.get("resource-id", "").endswith(":id/snapshot")]
    if len(cards) != 1:
        raise AssertionError(f"Expected a single recent app card: {overview}")
    left, top, right, bottom = map(int, re.findall(r"\d+", cards[0].attrib["bounds"]))
    x = str((left + right) // 2)
    start_y = str(top + 3 * (bottom - top) // 4)
    adb("shell", "input", "swipe", x, start_y, x, "4", "150")
    try:
        wait_for("Swipe did not remove K.E.K.S. from Recents", lambda: not app_in_recents())
    except AssertionError:
        print(adb("shell", "dumpsys", "activity", "recents"), flush=True)
        raise


def main():
    launch()
    find(DEFAULT_LIST)
    tap("New list")
    find("Create")  # The list-name field already has autofocus.
    adb("shell", "input", "text", OTHER_LIST)
    tap("Create")
    tap(OTHER_LIST)
    tap(DEFAULT_LIST)
    tap(DEFAULT_LIST)
    tap(OTHER_LIST)
    find(OTHER_LIST)

    for restart in range(1, 4):
        adb("shell", "am", "force-stop", PACKAGE)
        launch()
        find(OTHER_LIST)
        print(f"Android cold launch {restart}: restored {OTHER_LIST}", flush=True)

    for action, description in (
        (leave_with_back, "Back to launcher"),
        (swipe_from_recents, "Removed from Recents"),
    ):
        before = adb("shell", "pidof", PACKAGE).strip()
        print(f"Checking {description} (process {before})", flush=True)
        action()
        launch()
        find(OTHER_LIST)
        after = adb("shell", "pidof", PACKAGE).strip()
        print(f"{description}: restored {OTHER_LIST} (process {after})", flush=True)


if __name__ == "__main__":
    main()
