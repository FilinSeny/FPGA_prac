#!/usr/bin/env bash
set -e
exec python3 "$(dirname "$0")/demo_network.py" program "$@"
