#!/bin/zsh
rm -rf "$HOME/Applications/Moodboard.app" "$HOME/Library/Services/Make Moodboard.workflow"
# remove only our shortcut, leave any others alone
defaults export pbs - | python3 -c '
import plistlib, sys
p = plistlib.load(sys.stdin.buffer)
p.get("NSServicesStatus", {}).pop("(null) - Make Moodboard - runWorkflowAsService", None)
sys.stdout.buffer.write(plistlib.dumps(p))' | defaults import pbs -
/System/Library/CoreServices/pbs -flush 2>/dev/null || true
echo "moodboard maker removed. bye ♡"
