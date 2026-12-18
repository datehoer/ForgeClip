#!/usr/bin/env python3
"""Publish pushed main snapshots on the signing Mac. Never sign a fetched checkout."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import time

REPO = "datehoer/ForgeClip"
TRACKING = "refs/remotes/origin/main"
PATHS = ["Sources", "Packaging", "Package.swift", "Package.resolved",
         "scripts/build-app-bundle.sh", "scripts/sign-local-app.sh", "scripts/bundle-resources.py",
         "scripts/generate-app-icon.swift", "designs/ForgeClip-Design-System/assets"]
POLICY = Path(".local/signing/dev.forgeclip.ForgeClip.requirement")
XCODE = Path("/Applications/Xcode.app/Contents/Developer")


def run(*args, cwd=None, capture=True, env=None):
    result = subprocess.run(args, cwd=cwd, env=env, check=True, text=True,
                            stdout=subprocess.PIPE if capture else None, timeout=1800)
    return result.stdout.strip() if capture else None


def api(endpoint):
    return json.loads(run("gh", "api", f"repos/{REPO}/{endpoint}"))


def version(value):
    if not re.fullmatch(r"(0|[1-9]\d*)\.(0|[1-9]\d*)\.(0|[1-9]\d*)", value):
        raise ValueError("Expected a stable three-component version")
    return tuple(map(int, value.split(".")))


def next_version(floor, previous, changed):
    if previous is None or floor > previous:
        return floor
    if changed:
        return previous[0], previous[1], previous[2] + 1
    return None


def pushed_head():
    if run("git", "remote", "get-url", "origin") not in (
        f"https://github.com/{REPO}.git", f"git@github.com:{REPO}.git"
    ):
        raise RuntimeError("Unexpected origin")
    sha = run("git", "rev-parse", "refs/heads/main")
    if run("git", "reflog", "-1", "--format=%H %gs", TRACKING) != f"{sha} update by push":
        return None
    return sha


def target(sha):
    releases = api("releases?per_page=100")
    versions = [version(r["tag_name"][1:]) for r in releases
                if not r["draft"] and not r["prerelease"]
                and re.fullmatch(r"v\d+\.\d+\.\d+", r["tag_name"])]
    previous = max(versions, default=None)
    floor = version(run("git", "show", sha + ":Packaging/VERSION"))
    changed = False
    if previous:
        tag = "v" + ".".join(map(str, previous))
        run("git", "fetch", "--quiet", "--no-tags", "origin", f"refs/tags/{tag}:refs/tags/{tag}")
        run("git", "merge-base", "--is-ancestor", "refs/tags/" + tag, sha)
        changed = bool(run("git", "diff", "--name-only", "refs/tags/" + tag, sha, "--", *PATHS))
    chosen = next_version(floor, previous, changed)
    if not chosen:
        return None
    return ".".join(map(str, chosen))


def build_environment():
    # /usr/bin/python3 can inject the system SDKROOT even on a manual retry.
    # Resolve it again under the signing Mac's Xcode for every clean build.
    env = dict(os.environ, DEVELOPER_DIR=str(XCODE))
    for key in ("SDKROOT", "TOOLCHAINS", "SWIFT_EXEC"):
        env.pop(key, None)
    sdk = Path(run("/usr/bin/xcrun", "--no-cache", "--sdk", "macosx", "--show-sdk-path", env=env))
    if not sdk.is_dir() or XCODE.resolve() not in sdk.resolve().parents:
        raise RuntimeError(f"Expected a macOS SDK from {XCODE}, got {sdk}")
    env["SDKROOT"] = str(sdk)
    return env


def package(sha, name, folder):
    env = build_environment()
    print("Release SDK:", env["SDKROOT"], flush=True)
    source = folder / "source"
    source.mkdir()
    run("git", "archive", "-o", folder / "source.tar", sha)
    run("/usr/bin/tar", "-xf", folder / "source.tar", "-C", source)
    (source / POLICY.parent).mkdir(parents=True)
    shutil.copyfile(POLICY, source / POLICY)
    # Reuse SwiftPM's bare dependency cache, never its executables or working copies.
    cache = Path(".build/repositories")
    if cache.is_dir():
        shutil.copytree(cache, source / cache)
    build = "8" if name == "0.2.6" else str(8 + int(run("git", "rev-list", "--count", sha)))
    env.update(VERSION=name, BUILD_VERSION=build, CONFIGURATION="release",
               OUTPUT_DIR=str(folder), FORGECLIP_QUEUE_UPDATE="0", SKIP_BUILD="0")
    run("/usr/bin/arch", "-arm64", "/usr/bin/swift", "test", "--no-parallel",
        cwd=source, capture=False, env=env)
    run("scripts/build-app-bundle.sh", cwd=source, capture=False, env=env)
    app = folder / "ForgeClip.app"
    archive = folder / f"ForgeClip-{name}-arm64.zip"
    run("/usr/bin/ditto", "-c", "-k", "--keepParent", app, archive)
    # Verify the round trip with the same extractor used by the in-app updater.
    check = folder / "verify"
    check.mkdir()
    run("/usr/bin/tar", "-xf", archive, "-C", check, "--no-same-owner",
        "--no-same-permissions", "--no-xattrs", "ForgeClip.app")
    unpacked = check / "ForgeClip.app"
    run("/usr/bin/codesign", "--verify", "--deep", "--strict", "-R",
        "=" + POLICY.read_text().strip(), unpacked)
    info = plistlib.loads((unpacked / "Contents/Info.plist").read_bytes())
    if (info["CFBundleIdentifier"] != "dev.forgeclip.ForgeClip" or
        info["CFBundleShortVersionString"] != name or
        run("/usr/bin/lipo", "-archs", unpacked / "Contents/MacOS/ForgeClipApp") != "arm64"):
        raise RuntimeError("Unexpected release identity, version or architecture")
    digest = hashlib.sha256(archive.read_bytes()).hexdigest()
    checksum = folder / (archive.name + ".sha256")
    checksum.write_text(f"{digest}  {archive.name}\n")
    notes = source / "docs/releases" / (name + ".md")
    if not notes.is_file():
        notes = folder / "notes.md"
        notes.write_text(f"ForgeClip {name} · Apple Silicon · macOS 14+\n\n"
                         f"[查看本次提交](https://github.com/{REPO}/commit/{sha})\n\n"
                         "Apple Development 签名的开发构建，未经公证。其他 Mac 可能阻止启动。")
    return archive, checksum, notes, digest


def main():
    state = Path(".local/release-publisher")
    state.mkdir(parents=True, exist_ok=True)
    lock = (state / "lock").open("a")
    fcntl.flock(lock, fcntl.LOCK_EX)
    sha = pushed_head()
    done = state / "processed"
    if not sha or (done.exists() and done.read_text().strip() == sha):
        return
    if api("commits/main")["sha"] != sha:
        raise RuntimeError("GitHub main is not yet at the pushed commit")
    name = target(sha)
    if name:
        tag = "v" + name
        print("Preparing", tag, sha, flush=True)
        with tempfile.TemporaryDirectory(dir=state.resolve()) as tmp:
            archive, checksum, notes, digest = package(sha, name, Path(tmp))
            if sha != pushed_head() or api("commits/main")["sha"] != sha:
                raise RuntimeError("main moved during the build")
            # Never overwrite an existing tag or published release.
            remote = run("git", "ls-remote", "--tags", "origin", "refs/tags/" + tag, "refs/tags/" + tag + "^{}")
            if remote and remote.splitlines()[-1].split()[0] != sha:
                raise RuntimeError("Tag is already assigned to another commit")
            run("gh", "release", "create", tag, archive, checksum, "--repo", REPO, "--latest",
                "--target", sha, "--title", "ForgeClip " + name, "--notes-file", notes, capture=False)
            release = api("releases/tags/" + tag)
            assets = {item["name"]: item for item in release["assets"] if item["state"] == "uploaded"}
            if (release["draft"] or release["prerelease"] or checksum.name not in assets or
                assets[archive.name]["digest"] != "sha256:" + digest):
                raise RuntimeError("Could not verify published assets")
            print("Published", tag, digest, flush=True)
            run("git", "fetch", "--quiet", "--no-tags", "origin", f"refs/tags/{tag}:refs/tags/{tag}")
    done.write_text(sha + "\n")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("Usage: publish.py <ForgeClip repository>")
    os.chdir(sys.argv[1])
    os.environ.update(GH_PROMPT_DISABLED="1", GIT_TERMINAL_PROMPT="0")
    for delay in (0, 30, 120):
        time.sleep(delay)
        try:
            main()
            break
        except (subprocess.CalledProcessError, subprocess.TimeoutExpired, RuntimeError) as exc:
            if delay == 120:
                raise
            print("Release attempt failed, will retry:", exc, flush=True)
