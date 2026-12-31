# Starts the built app on the offline sample account, drives its window and takes pictures.
import json, os, pathlib, re, shlex, shutil, subprocess, sys, time

ROOT = pathlib.Path.cwd()
LABEL = sys.argv[1]
THEME = sys.argv[2]
STEPS = sys.argv[3]
SHOTS = pathlib.Path("/Users/runner/shots") / LABEL / THEME
SHOTS.mkdir(parents=True, exist_ok=True)
TEMP = pathlib.Path(os.environ["RUNNER_TEMP"]) / f"run-{LABEL}-{THEME}"
shutil.rmtree(TEMP, ignore_errors=True)
HOME, SEED, APP = TEMP / "home", TEMP / "seed", TEMP / "Telegram.app"
for part in ("Library/Preferences", "Library/Application Support", "Library/Caches"):
    (HOME / part).mkdir(parents=True)
SEED.mkdir()
BUILT = pathlib.Path(os.environ["DD"]) / "Build/Products/Debug/Telegram.app"
INPUT = str(TEMP / "input")
PROFILE = "ci"
report = open(SHOTS / "report.txt", "w")
missing = 0


def say(*parts):
    print(*parts, flush=True)
    print(*parts, file=report, flush=True)


def run(*args, check=False, **kw):
    return subprocess.run(list(map(str, args)), capture_output=True, text=True, errors="replace", check=check, timeout=120, **kw)


def shaders(folder):
    for name in ("CallVideoLayer_CallVideoLayer", "MetalEngine_MetalEngine"):
        for resources in folder.glob(f"**/{name}.bundle/Contents/Resources"):
            sources = sorted(resources.glob("*.metal"))
            if sources and not (resources / "default.metallib").exists():
                run("xcrun", "-sdk", "macosx", "metal", "-std=metal3.2", "-mmacosx-version-min=12.0", "-o", resources / "default.metallib", *sources)


def sign(copy):
    # Ad-hoc, as tools/farm does: own frameworks, and helpers keep their sandbox entitlement.
    for file in [copy / "Contents/MacOS/Telegram", *copy.glob("Contents/MacOS/*.dylib"), *copy.glob("Contents/XPCServices/*/Contents/MacOS/*")]:
        listing = run("otool", "-l", file).stdout
        for path in dict.fromkeys(re.findall(r"cmd LC_RPATH\n.*\n\s+path (\S+)", listing)):
            if "/Build/Products/" in path:
                run("install_name_tool", "-delete_rpath", path, file)
    for binary in [*copy.glob("Contents/Frameworks/*"), *copy.glob("Contents/MacOS/*.dylib")]:
        run("codesign", "--force", "-s", "-", binary)
    for helper in copy.glob("Contents/XPCServices/*.xpc"):
        entitlements = ROOT / "Telegram-Mac" / helper.stem / f"{helper.stem}.entitlements"
        run("codesign", "--force", "-s", "-", *(["--entitlements", entitlements] if entitlements.exists() else []), helper)
    for extension in copy.glob("Contents/PlugIns/*.appex"):
        run("codesign", "--force", "-s", "-", extension)
    say("codesign", run("codesign", "--force", "-s", "-", copy).returncode)


def tgdev(*args):
    env = dict(os.environ, HOME=str(HOME), TG_ISOLATED_PROFILE=PROFILE)
    done = run(sys.executable, "-B", ROOT / "tools/tgdev/tgdev", *args, env=env)
    return done.returncode, done.stdout + done.stderr


def window():
    done = run(INPUT, "window", app.pid)
    return [int(v) for v in done.stdout.split()] if done.returncode == 0 else None


def shot(name):
    info = window()
    if info:
        run("screencapture", "-x", "-o", f"-l{info[0]}", SHOTS / f"{name}.png")
    else:
        run("screencapture", "-x", SHOTS / f"{name}-screen.png")
    tgdev("shot", "-o", SHOTS / f"{name}-inapp.png")
    say("shot", name, "window", info)


def elements():
    code, text = tgdev("--json", "tree", "--limit", "4000", "--tokens", "64000")
    if code:
        say("tree failed", text[:300])
        return []
    return [e for view in json.loads(text).get("loom", []) for e in view.get("elements", []) if e.get("visible", True) and not e.get("offscreen")]


def screen_point(frame, fx=0.5, fy=0.5):
    info = window()
    return info[1] + frame[0] + frame[2] * fx, info[2] + frame[1] + frame[3] * fy


def input_(*args):
    done = run(INPUT, *args)
    say("input", *args, "->", done.returncode, done.stderr.strip()[:200])
    time.sleep(1.5)


def row_point(name):
    info = window()
    found = [e for e in elements() if name in e.get("text", "") and e["frame"][0] < info[3] * 0.45]
    say("row", name, [e["frame"] for e in found][:3])
    if not found:
        return None
    return screen_point(found[0]["frame"])


def swipe(name, row, dx):
    say("== swipe", name, "dx", dx)
    shot(f"{name}-0-before")
    movie = subprocess.Popen(["screencapture", "-x", "-v", "-V", "9", str(SHOTS / f"{name}.mov")], stdin=subprocess.DEVNULL)
    time.sleep(1.5)
    gesture = subprocess.Popen([INPUT, "swipe", str(row[0]), str(row[1]), str(dx), "3000"])
    time.sleep(1.8)
    shot(f"{name}-1-held")
    gesture.wait(timeout=30)
    info = window()
    for i in range(6):
        run("screencapture", "-x", "-o", f"-l{info[0]}", SHOTS / f"{name}-2-settling-{i}.png")
    time.sleep(2)
    shot(f"{name}-3-rest")
    try:
        movie.wait(timeout=30)
    except subprocess.TimeoutExpired:
        movie.kill()


def element_point(text):
    """The middle of the shortest visible element that holds the text."""
    found = [e for e in elements() if text in e.get("text", "")]
    if not found:
        return None
    return screen_point(min(found, key=lambda e: len(e["text"]))["frame"])


def at(x, y):
    """A point given in fractions of the window."""
    info = window()
    return info[1] + info[3] * float(x), info[2] + info[4] * float(y)


def steps():
    global missing
    lines = (ROOT / ".github/mac-app/steps" / f"{STEPS}.txt").read_text().splitlines()
    lines = [shlex.split(line) for line in lines if line.strip() and not line.startswith("#")]
    for number, (command, *args) in enumerate(lines, 1):
        say("== step", number, command, *args)
        if command in ("open", "back", "close", "key"):
            code, text = tgdev(command, *args)
            missing += bool(code)
            say(text[:200])
        elif command in ("click", "right-click", "swipe"):
            point = element_point(args[0])
            if not point:
                missing += 1
                say("NOT FOUND:", args[0])
            elif command == "swipe":
                input_("swipe", *point, args[1], 1500)
            elif command == "right-click":
                say(tgdev("click", "--right", "--point", f"{point[0] - window()[1]},{point[1] - window()[2]}")[1][:200])
            else:
                input_("click", *point)
        elif command == "click-at":
            input_("click", *at(*args))
        elif command == "scroll-at":
            input_("scroll", *at(*args[:2]), 0, args[2])
        elif command == "type":
            input_("type", args[0])
        elif command == "wait":
            time.sleep(float(args[0]))
        else:
            sys.exit("unknown step " + command)
        time.sleep(2.5)
        shot(f"{number:02d}-{command}")
        (SHOTS / f"{number:02d}-{command}-tree.txt").write_text(tgdev("tree", "--limit", "4000", "--tokens", "64000")[1])


def scenario():
    if STEPS != "swipe":
        return steps()
    info = window()
    row = row_point("Message Lab") or (info[1] + 160, info[2] + 180)
    for name, dx in (("left", -200), ("right", 200)):
        swipe(name, row, dx)
        # A click elsewhere closes the open row.
        input_("click", info[1] + info[3] * 0.7, info[2] + info[4] * 0.4)
        time.sleep(1)
    say("== the same row with the mouse")
    drag = subprocess.Popen([INPUT, "drag", str(row[0]), str(row[1]), "-200", "2500"])
    time.sleep(2.2)
    shot("mouse-1-held")
    drag.wait(timeout=30)
    time.sleep(2)
    shot("mouse-2-rest")
    input_("click", info[1] + info[3] * 0.7, info[2] + info[4] * 0.4)
    (SHOTS / "tree-after.txt").write_text(tgdev("tree", "--limit", "4000", "--tokens", "64000")[1])

    say("== chat and field")
    row = row_point("Message Lab")
    if row:
        input_("click", *row)
    else:
        say(tgdev("open", f"chat:{(1 << 32) + 7770100}")[1][:300])
    time.sleep(4)
    shot("chat")
    input_("click", info[1] + info[3] * 0.62, info[2] + info[4] - 26)
    input_("type", "Hello from CI")
    shot("typed")
    input_("scroll", info[1] + info[3] * 0.65, info[2] + info[4] * 0.45, 0, 400)
    time.sleep(2)
    shot("scrolled")


dark = THEME == "night"
run("osascript", "-e", f'tell application "System Events" to tell appearance preferences to set dark mode to {str(dark).lower()}')
if dark:
    run("defaults", "write", HOME / "Library/Preferences/.GlobalPreferences", "AppleInterfaceStyle", "Dark")
run("swiftc", "-O", ".github/mac-app/input.swift", "-o", INPUT, check=True)
say(run(INPUT, "check").stdout.strip())
shutil.copytree(BUILT, APP, symlinks=True)
shaders(APP / "Contents/Resources")
sign(APP)
env = dict(os.environ, CFFIXED_USER_HOME=str(HOME), TG_ISOLATED_PROFILE=PROFILE, TG_OFFLINE_SEED=str(SEED),
           TG_OFFLINE_SEED_MESSAGES="1", TG_OFFLINE_SEED_ONLINE="1", TG_OFFLINE_SEED_CHATS="40", TG_OFFLINE_SEED_STORIES="1")
log = open(SHOTS / "app.log", "w")
app = subprocess.Popen([str(APP / "Contents/MacOS/Telegram"), "-DevInspectorEnabled", "YES", "-DevInspectorAllowInput", "YES",
                        "-ApplePersistenceIgnoreState", "YES"], env=env, stdin=subprocess.DEVNULL, stdout=log, stderr=subprocess.STDOUT, cwd=TEMP)
ok = False
try:
    for _ in range(180):
        if app.poll() is not None or tgdev("ping")[0] == 0:
            break
        time.sleep(1)
    time.sleep(25)
    if app.poll() is not None:
        say("the app ended with", app.returncode)
        raise SystemExit(1)
    say("windows", tgdev("windows")[1][:1000])
    run("osascript", "-e", f'tell application "System Events" to set frontmost of (first process whose unix id is {app.pid}) to true')
    time.sleep(2)
    run("screencapture", "-x", SHOTS / "00-screen.png")
    shot("01-list")
    (SHOTS / "01-tree.txt").write_text(tgdev("tree", "--limit", "4000", "--tokens", "64000")[1])

    scenario()
    ok = app.poll() is None and not missing
    say("app alive at the end:", ok)
finally:
    if app.poll() is None:
        app.kill()
    for crash in (pathlib.Path.home() / "Library/Logs/DiagnosticReports").glob("Telegram*"):
        shutil.copy(crash, SHOTS)
sys.exit(0 if ok else 1)
