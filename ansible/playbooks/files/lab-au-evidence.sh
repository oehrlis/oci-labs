#!/usr/bin/env bash
# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, CH
# ------------------------------------------------------------------------------
# Name.......: lab-au-evidence.sh
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.17
# Version....: v0.1.0
# Purpose....: Lab only - read-only evidence of the odb_autoupgrade runtime data
#              after a deploy run with real SIDs (odb_autoupgrade issue 20,
#              item 7): files below the log directory, status.json,
#              progress.json, datapatch_summary.log, the rendered config.
# Notes......: Runs as the software owner. Changes nothing: find, ls, head and
#              grep only. Prints to stdout; the playbook fetches the output.
#              No secrets are printed: config files are filtered for
#              password/keystore lines, JSON files are shown from the first
#              lines only. Exit 0 = ok, 2 = usage error.
# License....: Apache License Version 2.0
# ------------------------------------------------------------------------------
# Modified...:
# 2026.12.17 oehrli - initial version
# ------------------------------------------------------------------------------
set -euo pipefail

BASE=""
ORACLE_BASE_DIR="/u00/app/oracle"
MAXFILES=200
HEADLINES=60

usage() {
    cat <<'EOF'
Usage: lab-au-evidence.sh --base DIR [options]

  --base DIR           engine base (oradba_autoupgrade_base), required
  --oracle-base DIR    ORACLE_BASE (default /u00/app/oracle)
  --max-files N        listing limit per tree (default 200)
  --dry-run            print what would be looked at, read nothing
  -h, --help           this text

Read-only. There is nothing to delete or confirm, so no --delete / --yes.
EOF
}

DRY_RUN="false"

section() { printf '\n===== %s =====\n' "$1"; }

# Purpose: list files below $1 (bounded), mark failure instead of stopping
list_tree() {
    local dir="$1"
    section "tree ${dir}"
    if [[ ! -d "${dir}" ]]; then
        echo "MISSING: ${dir}"
        return 0
    fi
    find -P "${dir}" -xdev -maxdepth 8 -printf '%M %u %s %TY-%Tm-%Td %TH:%TM %p\n' 2>&1 | sort -k6 > "${TMPLIST}" || true
    wc -l < "${TMPLIST}" | sed -e 's/^/entries: /'
    sed -n "1,${MAXFILES}p" "${TMPLIST}"
}

# Purpose: locate a file name in the trees, show size and the first lines
show_files() {
    local name="$1" f
    section "find ${name}"
    while IFS= read -r f; do
        [[ -n "${f}" ]] || continue
        echo "--- ${f}"
        ls -l "${f}"
        sed -n "1,${HEADLINES}p" "${f}"
    done < <(find -P "${BASE}" "${ORACLE_BASE_DIR}/cfgtoollogs" -xdev -name "${name}" -type f 2>/dev/null | sort)
    echo "(done: ${name})"
}

main() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --base) BASE="${2:-}"; shift 2 ;;
            --oracle-base) ORACLE_BASE_DIR="${2:-}"; shift 2 ;;
            --max-files) MAXFILES="${2:-}"; shift 2 ;;
            --dry-run) DRY_RUN="true"; shift ;;
            -h | --help) usage; exit 0 ;;
            *) echo "ERROR: unknown option: $1" >&2; usage >&2; exit 2 ;;
        esac
    done
    [[ -n "${BASE}" ]] || { echo "ERROR: --base is required" >&2; exit 2; }
    [[ "${MAXFILES}" =~ ^[0-9]+$ ]] || { echo "ERROR: --max-files needs a number" >&2; exit 2; }

    if [[ "${DRY_RUN}" == "true" ]]; then
        echo "would list: ${BASE}, ${ORACLE_BASE_DIR}/cfgtoollogs"
        echo "would show: status.json progress.json datapatch_summary.log, config files, oratab"
        return 0
    fi

    TMPLIST="$(mktemp)"
    trap 'rm -f "${TMPLIST}"' EXIT

    section "context"
    date -u '+%Y-%m-%dT%H:%M:%SZ'
    echo "host: $(uname -n) user: $(id -un) base: ${BASE}"
    [[ -r "${BASE}/VERSION" ]] && echo "engine VERSION: $(cat "${BASE}/VERSION")"
    echo "oratab:"; grep -vE '^[[:space:]]*(#|$)' /etc/oratab || true

    list_tree "${BASE}/logs"
    list_tree "${ORACLE_BASE_DIR}/cfgtoollogs/autoupgrade"
    show_files status.json
    show_files progress.json
    show_files datapatch_summary.log

    section "rendered configs (password/keystore lines removed)"
    local c
    while IFS= read -r c; do
        echo "--- ${c}"
        grep -viE 'passw|keystore|secret' "${c}" | sed -n "1,${HEADLINES}p" || true
    done < <(find -P "${BASE}/etc" "${BASE}/logs" -xdev -maxdepth 6 -name '*.cfg' -type f 2>/dev/null | sort)

    section "home_switch records"
    local r
    while IFS= read -r r; do
        echo "--- ${r}"
        sed -n "1,${HEADLINES}p" "${r}"
    done < <(find -P "${BASE}/logs" -maxdepth 1 -name 'home_switch_*.json' -type f 2>/dev/null | sort)
    echo "(done)"
}

main "$@"
