#!/bin/bash
# Double-click in the Finder: builds then installs PrintShare.
cd "$(dirname "$0")"
mkdir -p build
{ scripts/build.sh && scripts/install.sh; echo "EXIT=$?"; } 2>&1 | tee install.log
echo
echo "Vous pouvez fermer cette fenêtre. / You can close this window."
