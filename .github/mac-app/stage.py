# Builds only the named native libraries, so that each group is cached before the next one starts.
# A runner died after 2.5 hours and everything was lost.
import pathlib, re, subprocess, sys
text = pathlib.Path("scripts/configure_frameworks.sh").read_text()
libs, names = (re.search(rf'declare -a {key}=\((.*)\)', text).group(1).replace('"', "").split() for key in ("libs", "libname"))
chosen = [(l, n) for l, n in zip(libs, names) if l in sys.argv[1:]]
assert len(chosen) == len(sys.argv[1:]), (libs, sys.argv[1:])
for key, values in (("libs", [c[0] for c in chosen]), ("libname", [c[1] for c in chosen])):
    text = re.sub(rf'declare -a {key}=\(.*\)', f'declare -a {key}=(' + " ".join(f'"{v}"' for v in values) + ")", text)
text = text[:text.index("framework_timing framework-stamps")]
pathlib.Path("scripts/configure_stage.sh").write_text(text)
log = pathlib.Path("/tmp/stage.log")
with open(log, "w") as handle:
    process = subprocess.Popen(["nice", "-n", "10", "bash", "scripts/configure_stage.sh"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
    for line in process.stdout:
        handle.write(line)
        if line.startswith(("build-timing", "framework-stamp", "** BUILD")):
            print(line.rstrip()[:200], flush=True)
    code = process.wait()
pathlib.Path("scripts/configure_stage.sh").unlink()
if code:
    lines = log.read_text().splitlines()
    print("\n".join(dict.fromkeys(l[:300] for l in lines if re.search(r"(error|fatal)[: ]", l)))[:6000])
    print("\n".join(l[:300] for l in lines[-50:]))
sys.exit(code)
