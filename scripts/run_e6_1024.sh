#!/usr/bin/env bash
# Barrido de sensibilidad de E6 con N=1024.
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
E6_SENSITIVITY_RUN=1 exec bash "$script_dir/run_e6.sh" "$@"
