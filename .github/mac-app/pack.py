# Packs what configure_frameworks.sh generated (the same rules as the repository's loom-pr.yml).
import os, re, subprocess, sys, tarfile
skip = re.compile(r"\.(?:o|d|obj|rlib|rmeta|dia|log|swiftdeps)$|/target/(?:[^/]+/)*(?:deps|build|incremental|\.fingerprint)/|\.git(?:/|$)")
def untracked(folder):
    raw = subprocess.run(["git", "-C", folder, "ls-files", "-o", "-z"], check=True, capture_output=True).stdout
    return [os.path.normpath(os.path.join(folder, p)) for p in raw.decode().split("\0") if p]
folders = ["."] + subprocess.run(["git", "submodule", "foreach", "--quiet", "--recursive", "echo $displaypath"], check=True, capture_output=True, text=True).stdout.split("\n")
paths = sorted({p for f in folders if f for p in untracked(f)})
paths = [p for p in paths if not p.startswith(".github/") and not skip.search("/" + p) and (not p.startswith(".build/") or "-generation/" in p)]
with tarfile.open(sys.argv[1], "w") as tar:
    for path in paths:
        if os.path.lexists(path) and not (os.path.isdir(path) and not os.path.islink(path)):
            tar.add(path, recursive=False)
print(len(paths), "files", os.path.getsize(sys.argv[1]) >> 20, "MB")
