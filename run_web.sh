#!/usr/bin/env bash
# Garbigo web runner. Kept so the old command still works: it opens the app in the browser on port 3000
# with config/env/development.json and no menus. For choices, use ./run.sh.
#
#   ./run_web.sh                                       run on port 3000
#   ./run_web.sh --dart-define=WALLET_URL=http://...   anything extra goes to flutter run
set -e
cd "$(dirname "${BASH_SOURCE[0]}")"
exec ./run.sh --platform web --env development --mode debug --yes -- "$@"
