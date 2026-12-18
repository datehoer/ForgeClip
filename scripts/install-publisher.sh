#!/usr/bin/env bash
# Install only in this checkout. Keep the publishing code independent of branch switches.
set -euo pipefail
cd "$(dirname "$0")/.."
test -s .local/signing/dev.forgeclip.ForgeClip.requirement
test -d .git
test "$(gh api repos/datehoer/ForgeClip --jq .permissions.push)" = true
if git config --get core.hooksPath >/dev/null; then
    echo 'Custom hooksPath already configured. Refusing to replace hooks.' >&2
    exit 1
fi
hook=.git/hooks/reference-transaction
if [[ -e "$hook" ]] && ! grep -qx '# ForgeClip local publisher' "$hook"; then
    echo 'Preserving existing reference-transaction hook.' >&2
    exit 1
fi
umask 077
mkdir -p .git/hooks .local/release-publisher
install -m 700 scripts/publish.py .git/hooks/forgeclip-publish.py
cat > "$hook" <<'HOOK'
#!/usr/bin/python3
# ForgeClip local publisher
import os
from pathlib import Path
import subprocess
import sys

if sys.argv[1:] != ["committed"]:
    sys.exit(0)
if not any(line.rstrip().endswith(" refs/remotes/origin/main") for line in sys.stdin):
    sys.exit(0)
root = Path(__file__).resolve().parents[2]
publisher = Path(__file__).with_name("forgeclip-publish.py").resolve()
env = {k: v for k, v in os.environ.items() if not k.startswith(("GIT_", "GH_", "FORGECLIP_"))}
# Git or /usr/bin/python3 may have selected Command Line Tools before this hook.
env.pop("SDKROOT", None)
env.pop("TOOLCHAINS", None)
env.update(PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin",
           DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer")
with (root / ".local/release-publisher/publish.log").open("ab") as log:
    subprocess.Popen(["/usr/bin/python3", "-u", str(publisher), str(root)], cwd=root,
                     stdin=subprocess.DEVNULL, stdout=log, stderr=log, env=env,
                     close_fds=True, start_new_session=True)
HOOK
chmod 700 "$hook"
echo "Automatic publishing enabled for local pushes to origin/main."
