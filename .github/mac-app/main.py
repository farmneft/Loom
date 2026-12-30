# For every Loom revision: build the app, start it, take pictures.
import concurrent.futures, glob, hashlib, os, pathlib, re, subprocess, sys, time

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


def build(label):
    date_by_content()
    log = SHOTS.parent / f"build-{label}.log"
    began = time.time()
    command = ["xcodebuild", "-workspace", "Telegram-Mac.xcworkspace", "-scheme", "Telegram", "-configuration", "Debug",
               "-destination", "platform=macOS,arch=" + os.uname().machine, "-derivedDataPath", DD, "ONLY_ACTIVE_ARCH=YES", "-skipPackagePluginValidation", "-skipMacroValidation",
               "-IgnoreFileSystemDeviceInodeChanges=YES", "MACOSX_DEPLOYMENT_TARGET=12.0", "CODE_SIGNING_ALLOWED=NO",
               "COMPILER_INDEX_STORE_ENABLE=NO", "-jobs", "4", "-showBuildTimingSummary", "build"]
    with open(log, "w") as handle:
        try:
            code = subprocess.run(command, stdout=handle, stderr=subprocess.STDOUT, timeout=max(60, DEADLINE - time.time())).returncode
        except subprocess.TimeoutExpired:
            code = "timeout"
    text = log.read_text(errors="replace")
    steps = len(re.findall(r"(?m)^(SwiftCompile|CompileC|SwiftDriver) ", text))
    line = f"{label}: build {time.time() - began:.0f} s, {steps} compile steps, exit {code}"
    print(line, flush=True)
    with open(SHOTS / "times.txt", "a") as handle:
        handle.write(line + "\n")
    if code != 0:
        errors = list(dict.fromkeys(l[:400] for l in text.splitlines() if re.search(r"(error|fatal error)(\[E\d+\])?: |Undefined symbol|referenced from", l)))
        (SHOTS / f"errors-{label}.txt").write_text("\n".join(errors[:200]) + "\n\n" + "\n".join(l[:400] for l in text.splitlines()[-60:]))
        print("\n".join(errors[:40]) or text[-4000:])
    return code == 0


def main():
    if (ROOT / "scripts/prepare-share-loom.sh").exists():
        sh("bash", "scripts/prepare-share-loom.sh")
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
        if subprocess.run([sys.executable, "-I", ".github/mac-app/run.py", label], timeout=900).returncode:
            failed = True
    sys.exit(1 if failed else 0)


main()
