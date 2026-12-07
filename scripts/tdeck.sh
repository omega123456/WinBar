#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
pnpm install --frozen-lockfile --silent
exec pnpm exec tdeck "$@"
