# For every Loom revision: build the app, start it, take pictures.
import concurrent.futures, glob, gzip, hashlib, os, pathlib, re, shutil, subprocess, sys, time

ROOT = pathlib.Path.cwd()
DD = os.environ["DD"]
SHOTS = pathlib.Path("/Users/runner/shots")
SHOTS.mkdir(exist_ok=True)
DEADLINE = int(os.environ["STARTED"]) + 325 * 60


def sh(*args, **kw):
    return subprocess.run(list(map(str, args)), check=True, **kw)


def out(*args):
    return sh(*args, capture_output=True, text=True).stdout


def revisions():
    text = os.environ.get("LOOM_INPUT", "").replace(";", "\n").strip()
    text = text or (ROOT / ".github/mac-app/loom.txt").read_text()
    return [line.split() for line in text.splitlines() if line.strip() and not line.startswith("#")]


def date_by_content():
    # Xcode compares dates; a checkout makes every file new. A file's date is its content hash.
    folders = [""] + [f + "/" for f in out("git", "submodule", "foreach", "--quiet", "--recursive", "echo $displaypath").split("\n") if f]
    files = set()
    for folder in folders:
        raw = subprocess.run(["git", "-C", folder or ".", "ls-files", "-z"], check=True, capture_output=True).stdout
        files.update(folder + os.fsdecode(p) for p in raw.split(b"\0") if p)
    files = [p for p in files if os.path.lexists(p) and (os.path.islink(p) or os.path.isfile(p))]

    def date(path, raw):
        when = 1_000_000_000 + int.from_bytes(hashlib.sha256(raw).digest()[:4], "big") % 500_000_000
        os.utime(path, (when, when), follow_symlinks=False)

    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        list(pool.map(lambda p: date(p, os.readlink(p).encode() if os.path.islink(p) else open(p, "rb").read()), files, chunksize=200))
    parents = {}
    for path in files:
        while (folder := os.path.dirname(path)) and os.path.basename(path) not in parents.setdefault(folder, set()):
            parents[folder].add(os.path.basename(path))
            path = folder
    for path, names in parents.items():
        date(path, "\0".join(sorted(names)).encode())


def snapshot(label, name, log):
    """What runs now and where the log stands: the only way to see a build that says nothing."""
    ps = subprocess.run(["ps", "-axww", "-o", "pid,ppid,pcpu,rss,etime,time,command"], capture_output=True, text=True).stdout.splitlines()
    busy = sorted(ps[1:], key=lambda line: -float(line.split()[2]))[:25]
    trimmed = [line[:400] for line in busy + [l for l in ps[1:] if any(w in l for w in ("cargo", "rustc", "swift", "xcodebuild", "Script-", " sh -c", "python", "loom"))][:80]]
    text = log.read_text(errors="replace")
    marks = re.findall(r"(?m)^(PhaseScriptExecution .*|SwiftCompile|SwiftDriver|CompileC|Ld .*)", text)
    body = f"log bytes {log.stat().st_size}; compile steps {len([m for m in marks if m in ('SwiftCompile', 'SwiftDriver', 'CompileC')])}\n"
    body += "\n".join([m[:200] for m in marks if m.startswith("PhaseScriptExecution")][-8:]) + "\n--- processes\n" + "\n".join(trimmed)
    body += "\n--- tail without exports\n" + "\n".join([l[:300] for l in text.splitlines() if not l.startswith("    export ")][-80:])
    (SHOTS / f"{name}-{label}.txt").write_text(body)
    print(f"=== {name} {time.strftime('%T')}\n" + "\n".join(body.splitlines()[:40]), flush=True)


def watch(process, log, label):
    began = grown = time.time()
    size, shots, compilers = 0, 0, set()
    limit = min(DEADLINE, began + int(os.environ.get("BUILD_MINUTES", "300")) * 60)
    while process.poll() is None:
        time.sleep(30)
        now = time.time()
        # Cargo says nothing while it works, so a new compiler process is progress too.
        running = set(subprocess.run(["pgrep", "-f", "rustc --crate-name|swift-frontend|clang "], capture_output=True, text=True).stdout.split())
        if log.stat().st_size != size or running - compilers:
            size, grown, compilers = log.stat().st_size, now, compilers | running
        if now - began > (shots + 1) * 600:
            shots += 1
            snapshot(label, f"progress{shots:02d}", log)
        if now > limit or now - grown > 840:
            snapshot(label, "stopped", log)
            os.killpg(process.pid, 9)
            process.wait()
            # Script phases run in groups of their own and would hold cargo's lock for the next build.
            subprocess.run(["pkill", "-9", "-f", "cargo|rustc|XCBBuildService|SWBBuildService"])
            return "timeout" if now > limit else "stalled"
    return process.returncode


def build(label):
    date_by_content()
    log = SHOTS.parent / f"build-{label}.log"
    began = time.time()
    command = ["xcodebuild", "-workspace", "Telegram-Mac.xcworkspace", "-scheme", "Telegram", "-configuration", "Debug",
               "-destination", "platform=macOS,arch=" + os.uname().machine, "-derivedDataPath", DD, "ONLY_ACTIVE_ARCH=YES", "-skipPackagePluginValidation", "-skipMacroValidation",
               "-IgnoreFileSystemDeviceInodeChanges=YES", "MACOSX_DEPLOYMENT_TARGET=12.0", "CODE_SIGNING_ALLOWED=NO",
               "COMPILER_INDEX_STORE_ENABLE=NO", "-IDEBuildingContinueBuildingAfterErrors=YES", "-jobs", "4", "-showBuildTimingSummary", "build"]
    with open(log, "w") as handle:
        process = subprocess.Popen(command, stdout=handle, stderr=subprocess.STDOUT, start_new_session=True)
        code = watch(process, log, label)
    text = log.read_text(errors="replace")
    steps = len(re.findall(r"(?m)^(SwiftCompile|CompileC|SwiftDriver) ", text))
    line = f"{label}: build {time.time() - began:.0f} s, {steps} compile steps, exit {code}"
    print(line, flush=True)
    with open(SHOTS / "times.txt", "a") as handle:
        handle.write(line + "\n")
    with open(log, "rb") as source, gzip.open(SHOTS / f"build-{label}.log.gz", "wb") as target:
        shutil.copyfileobj(source, target)
    if code != 0:
        errors = list(dict.fromkeys(l[:400] for l in text.splitlines() if re.search(r"(error|fatal error)(\[E\d+\])?: |Undefined symbol|referenced from", l)))
        (SHOTS / f"errors-{label}.txt").write_text("\n".join(errors[:200]) + "\n\n" + "\n".join(l[:400] for l in text.splitlines()[-60:]))
        print("\n".join(errors[:40]) or text[-4000:])
    return code == 0


def main():
    if (ROOT / "scripts/prepare-share-loom.sh").exists():
        sh("bash", "scripts/prepare-share-loom.sh")
    # loom-screens and TelegramUpdateDelta are command-line tools that both make Xcode copy the
    # TelegramRust framework to one place ("Multiple commands produce"). The update helper is not needed here.
    project = ROOT / "Telegram.xcodeproj/project.pbxproj"
    lines = project.read_text().splitlines(keepends=True)
    kept = [l for l in lines if l.strip() not in ("D612DE838B10E4BA857E6AA7 /* TelegramUpdateDelta in Embed Update Helper */,",
                                                  "B06355FE9D31E7CDE8631BC8 /* PBXTargetDependency */,")]
    assert len(lines) - len(kept) == 2, len(lines) - len(kept)
    project.write_text("".join(kept))
    # Xcode 26.6 takes this scale for a Double and will not put it in a (CGFloat, CGSize).
    plan = ROOT / "packages/MediaDecodeXPC/Sources/MediaDecodeValidation/MediaDecodeFramePlan.swift"
    text = plan.read_text()
    plan.write_text(text.replace("return (scale, CGSize(width: max(1, width)", "return (CGFloat(scale), CGSize(width: max(1, width)"))
    assert text != plan.read_text()
    pinned = out("git", "-C", "packages/Loom", "rev-parse", "HEAD").strip()
    failed = False
    for entry in revisions():
        label = entry[0]
        if entry[1] == "pinned":
            sh("git", "-C", "packages/Loom", "checkout", "-q", "-f", pinned)
        else:
            sh("git", "-C", "packages/Loom", "fetch", "-q", f"https://github.com/{entry[1]}.git", entry[2])
            sh("git", "-C", "packages/Loom", "checkout", "-q", "-f", "FETCH_HEAD")
        print(label, out("git", "-C", "packages/Loom", "log", "-1", "--format=%H %cI %s"), flush=True)
        # The app's lock file fits the Loom it pins; another Loom can add or drop crates.
        sh("cargo", "metadata", "--format-version", "1", cwd="rust", stdout=subprocess.DEVNULL)
        print(out("git", "diff", "--stat", "--", "rust/Cargo.lock"), flush=True)
        if not build(label):
            failed = True
            continue
        for theme in (("day",) if "swipe" in label else ("day", "night")):
            if subprocess.run([sys.executable, "-I", ".github/mac-app/run.py", label, theme], timeout=900).returncode:
                failed = True
    sys.exit(1 if failed else 0)


main()
