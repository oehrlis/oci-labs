#!/usr/bin/env bash
# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, CH
# ------------------------------------------------------------------------------
# Name.......: lab-dg-standby.sh
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 2026.12.11
# Version....: v0.1.0
# Purpose....: Lab only - build a physical standby of a 19c database on the
#              same host (RMAN DUPLICATE FOR STANDBY FROM ACTIVE DATABASE) and
#              put both under the Data Guard broker. Prepares the Data Guard
#              part of the oradba.automation lab test.
# Notes......: Runs as the software owner on the lab host, from the home the
#              primary runs in. Expects the lab layout of db19_engineering:
#              OMF (db_create_file_dest), a fast recovery area, ARCHIVELOG and
#              listener LISTENER in <home>/network/admin. The SYS password comes
#              from the environment (DG_SYS_PASSWORD), never from the command
#              line, and reaches rman/dgmgrl on stdin.
#              Idempotent: an existing standby is reported, not rebuilt.
#              Exit 0 = ok, 1 = failed, 2 = usage error.
#              Not for production: no RMAN catalog, no fast-start failover,
#              network files edited by appending marked blocks.
# License....: Apache License Version 2.0
# ------------------------------------------------------------------------------
# Modified...:
# 2026.12.11 oehrli - initial version
# ------------------------------------------------------------------------------
set -euo pipefail

PRIMARY_SID="CPUDB"
STANDBY_SID=""
STANDBY_UNQ=""
LISTENER_NAME="LISTENER"
LISTENER_PORT="1521"
BROKER_CONFIG="lab_dg"
MODE="build"
DRY_RUN="false"
MARKER="# lab-dg-standby (oci-labs) - remove with the lab"

usage() {
    cat <<'EOF'
Usage: lab-dg-standby.sh [options]

  --primary SID        primary instance (default CPUDB), must be in /etc/oratab
  --standby SID        standby instance (default <primary>S)
  --standby-unique U   standby DB_UNIQUE_NAME (default <primary>_S)
  --listener NAME      listener name (default LISTENER)
  --port PORT          listener port (default 1521)
  --check              read-only: roles, broker configuration, apply lag
  --dry-run            print the steps, change nothing
  -h, --help           this text

Environment: DG_SYS_PASSWORD (required for build) - SYS password of the
primary; the standby password file is a copy of the primary's.
EOF
}

log() { printf '%s [%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2"; }
info() { log INFO "$*"; }
warn() { log WARN "$*" >&2; }
die() {
    log ERROR "$*" >&2
    exit 1
}

# ------------------------------------------------------------------------------
# Function...: run_sql
# Purpose....: Run SQL as SYSDBA against a local instance, print the result
# Args.......: $1 - ORACLE_SID, stdin - SQL
# ------------------------------------------------------------------------------
run_sql() {
    local sid="$1"
    {
        echo "whenever sqlerror exit failure"
        echo "set heading off feedback off pagesize 0 linesize 300 trimspool on"
        cat
        echo "exit"
    } | ORACLE_SID="${sid}" "${ORACLE_HOME}/bin/sqlplus" -s -L / as sysdba
}

# ------------------------------------------------------------------------------
# Function...: step
# Purpose....: Print a step; in dry-run mode report it and skip the action
# Args.......: $1 - description; returns 1 in dry-run mode (caller skips)
# ------------------------------------------------------------------------------
step() {
    if [[ "${DRY_RUN}" == "true" ]]; then
        info "DRY-RUN would: $1"
        return 1
    fi
    info "$1"
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --primary) PRIMARY_SID="${2:?--primary needs a value}"; shift 2 ;;
            --standby) STANDBY_SID="${2:?--standby needs a value}"; shift 2 ;;
            --standby-unique) STANDBY_UNQ="${2:?--standby-unique needs a value}"; shift 2 ;;
            --listener) LISTENER_NAME="${2:?--listener needs a value}"; shift 2 ;;
            --port) LISTENER_PORT="${2:?--port needs a value}"; shift 2 ;;
            --check) MODE="check"; shift ;;
            --dry-run) DRY_RUN="true"; shift ;;
            -h | --help) usage; exit 0 ;;
            *) usage >&2; exit 2 ;;
        esac
    done
    STANDBY_SID="${STANDBY_SID:-${PRIMARY_SID}S}"
    STANDBY_UNQ="${STANDBY_UNQ:-${PRIMARY_SID}_S}"
    [[ "${LISTENER_PORT}" =~ ^[0-9]+$ ]] || { echo "--port must be numeric" >&2; exit 2; }
}

# Home, base and paths from the running primary
discover() {
    ORACLE_HOME="$(awk -F: -v s="${PRIMARY_SID}" '$1 == s { print $2 }' /etc/oratab)"
    [[ -n "${ORACLE_HOME}" && -x "${ORACLE_HOME}/bin/sqlplus" ]] ||
        die "no oratab entry with a usable home for ${PRIMARY_SID}"
    export ORACLE_HOME
    ORACLE_BASE="$("${ORACLE_HOME}/bin/orabase")"
    export ORACLE_BASE
    TNS_DIR="${ORACLE_HOME}/network/admin"
    HOST_NAME="$(hostname)"
    PRIMARY_UNQ="$(run_sql "${PRIMARY_SID}" <<<"select value from v\$parameter where name = 'db_unique_name';")"
    DB_NAME="$(run_sql "${PRIMARY_SID}" <<<"select name from v\$database;")"
    DATA_DEST="$(run_sql "${PRIMARY_SID}" <<<"select value from v\$parameter where name = 'db_create_file_dest';")"
    FRA_DEST="$(run_sql "${PRIMARY_SID}" <<<"select value from v\$parameter where name = 'db_recovery_file_dest';")"
    PRIMARY_UNQ="$(echo "${PRIMARY_UNQ}" | xargs)"
    DB_NAME="$(echo "${DB_NAME}" | xargs)"
    DATA_DEST="$(echo "${DATA_DEST}" | xargs)"
    FRA_DEST="$(echo "${FRA_DEST}" | xargs)"
    PRIMARY_ALIAS="DG_${PRIMARY_UNQ^^}"
    STANDBY_ALIAS="DG_${STANDBY_UNQ^^}"
    info "home ${ORACLE_HOME}, primary ${PRIMARY_SID} (${PRIMARY_UNQ}), standby ${STANDBY_SID} (${STANDBY_UNQ})"
}

preflight() {
    local state
    state="$(run_sql "${PRIMARY_SID}" <<<"select database_role || ':' || open_mode || ':' || log_mode from v\$database;")"
    state="$(echo "${state}" | xargs)"
    [[ "${state}" == "PRIMARY:READ WRITE:ARCHIVELOG" ]] ||
        die "primary ${PRIMARY_SID} must be PRIMARY, READ WRITE, ARCHIVELOG - found ${state}"
    [[ -n "${DATA_DEST}" ]] || die "db_create_file_dest is empty - this script expects OMF (lab layout)"
    [[ -n "${FRA_DEST}" ]] || die "db_recovery_file_dest is empty - a fast recovery area is required"
    [[ "${STANDBY_UNQ^^}" != "${PRIMARY_UNQ^^}" ]] || die "standby DB_UNIQUE_NAME equals the primary's"
    if grep -qE "^SID_LIST_${LISTENER_NAME}[[:space:]=]" "${TNS_DIR}/listener.ora" 2>/dev/null &&
        ! grep -qF "${MARKER}" "${TNS_DIR}/listener.ora"; then
        die "listener.ora already has SID_LIST_${LISTENER_NAME} - add the static entries by hand, not edited here"
    fi
    grep -q "^${STANDBY_SID}:${ORACLE_HOME}:" /etc/oratab ||
        die "no oratab entry ${STANDBY_SID}:${ORACLE_HOME}:N - the playbook adds it as root before this script"
}

standby_exists() {
    grep -q "^${STANDBY_SID}:" /etc/oratab || return 1
    local role
    role="$(run_sql "${STANDBY_SID}" <<<"select database_role from v\$database;" 2>/dev/null || true)"
    [[ "$(echo "${role}" | xargs)" == "PHYSICAL STANDBY" ]]
}

prepare_primary() {
    local need_srl
    step "primary: force logging, standby_file_management, broker files, standby redo logs" || return 0
    run_sql "${PRIMARY_SID}" <<EOF
declare
  l_force varchar2(3);
begin
  select force_logging into l_force from v\$database;
  if l_force = 'NO' then
    execute immediate 'alter database force logging';
  end if;
end;
/
alter system set standby_file_management = AUTO scope = both;
alter system set dg_broker_start = false scope = both;
alter system set dg_broker_config_file1 = '${DATA_DEST}/${PRIMARY_UNQ^^}/dr1${PRIMARY_UNQ}.dat' scope = both;
alter system set dg_broker_config_file2 = '${FRA_DEST}/${PRIMARY_UNQ^^}/dr2${PRIMARY_UNQ}.dat' scope = both;
EOF
    # One standby group more than online groups per thread, same size
    need_srl="$(run_sql "${PRIMARY_SID}" <<<"select (select count(*) + 1 from v\$log where thread# = 1) - (select count(*) from v\$standby_log) from dual;")"
    need_srl="$(echo "${need_srl}" | xargs)"
    if [[ "${need_srl}" -gt 0 ]]; then
        info "primary: adding ${need_srl} standby redo log group(s)"
        run_sql "${PRIMARY_SID}" <<EOF
declare
  l_bytes number;
begin
  select max(bytes) into l_bytes from v\$log;
  for i in 1 .. ${need_srl} loop
    execute immediate 'alter database add standby logfile thread 1 size ' || l_bytes;
  end loop;
end;
/
EOF
    fi
}

# Append a marked block once; never edit existing content
append_block() {
    local file="$1" block="$2"
    if grep -qF "${MARKER}" "${file}" 2>/dev/null; then
        info "${file}: lab block present, unchanged"
        return 0
    fi
    cp -p "${file}" "${file}.pre-dg" 2>/dev/null || true
    printf '\n%s\n%s\n' "${MARKER}" "${block}" >>"${file}"
    info "${file}: lab block appended (backup ${file}.pre-dg)"
}

prepare_network() {
    step "network: tnsnames aliases ${PRIMARY_ALIAS}/${STANDBY_ALIAS}, static listener entries" || return 0
    append_block "${TNS_DIR}/tnsnames.ora" "${PRIMARY_ALIAS} =
  (DESCRIPTION = (ADDRESS = (PROTOCOL = TCP)(HOST = ${HOST_NAME})(PORT = ${LISTENER_PORT}))
    (CONNECT_DATA = (SERVER = DEDICATED)(SERVICE_NAME = ${PRIMARY_UNQ})))
${STANDBY_ALIAS} =
  (DESCRIPTION = (ADDRESS = (PROTOCOL = TCP)(HOST = ${HOST_NAME})(PORT = ${LISTENER_PORT}))
    (CONNECT_DATA = (SERVER = DEDICATED)(SERVICE_NAME = ${STANDBY_UNQ}_DGMGRL)(UR = A)))"
    # Static entries: RMAN restarts the auxiliary instance during the
    # duplicate, the broker restarts instances through <unique>_DGMGRL.
    # ORACLE_HOME is the base home - after a home switch this entry still
    # points there (lab test point, see the runbook).
    append_block "${TNS_DIR}/listener.ora" "SID_LIST_${LISTENER_NAME} =
  (SID_LIST =
    (SID_DESC = (GLOBAL_DBNAME = ${PRIMARY_UNQ}_DGMGRL)(ORACLE_HOME = ${ORACLE_HOME})(SID_NAME = ${PRIMARY_SID}))
    (SID_DESC = (GLOBAL_DBNAME = ${STANDBY_UNQ}_DGMGRL)(ORACLE_HOME = ${ORACLE_HOME})(SID_NAME = ${STANDBY_SID}))
  )"
    "${ORACLE_HOME}/bin/lsnrctl" reload "${LISTENER_NAME}" >/dev/null
}

prepare_standby_instance() {
    local unq_dir="${STANDBY_UNQ^^}"
    step "standby: directories, password file, oratab, instance ${STANDBY_SID} in NOMOUNT" || return 0
    mkdir -p "${DATA_DEST}/${unq_dir}/controlfile" "${FRA_DEST}/${unq_dir}/controlfile" \
        "${ORACLE_BASE}/admin/${STANDBY_UNQ}/adump"
    cp -p "${ORACLE_HOME}/dbs/orapw${PRIMARY_SID}" "${ORACLE_HOME}/dbs/orapw${STANDBY_SID}"
    printf 'db_name=%s\ndb_unique_name=%s\n' "${DB_NAME}" "${STANDBY_UNQ}" \
        >"${ORACLE_HOME}/dbs/init${STANDBY_SID}.ora"
    run_sql "${STANDBY_SID}" <<<"startup nomount pfile='${ORACLE_HOME}/dbs/init${STANDBY_SID}.ora'"
}

duplicate_standby() {
    local unq_dir="${STANDBY_UNQ^^}"
    step "rman: duplicate ${PRIMARY_UNQ} for standby ${STANDBY_UNQ} from active database" || return 0
    # Password on stdin only - never in argv
    "${ORACLE_HOME}/bin/rman" <<EOF
connect target "sys/${DG_SYS_PASSWORD}@${PRIMARY_ALIAS}"
connect auxiliary "sys/${DG_SYS_PASSWORD}@${STANDBY_ALIAS}"
duplicate target database for standby from active database dorecover
  spfile
    set db_unique_name = '${STANDBY_UNQ}'
    set control_files = '${DATA_DEST}/${unq_dir}/controlfile/control01.ctl',
                        '${FRA_DEST}/${unq_dir}/controlfile/control02.ctl'
    set audit_file_dest = '${ORACLE_BASE}/admin/${STANDBY_UNQ}/adump'
    set dispatchers = '(PROTOCOL=TCP) (SERVICE=${STANDBY_SID}XDB)'
    set log_archive_dest_1 = 'LOCATION=USE_DB_RECOVERY_FILE_DEST VALID_FOR=(ALL_LOGFILES,ALL_ROLES)'
    set log_archive_dest_2 = ''
    set log_archive_config = ''
    set fal_server = '${PRIMARY_ALIAS}'
    set standby_file_management = 'AUTO'
    set dg_broker_start = 'FALSE'
    set dg_broker_config_file1 = '${DATA_DEST}/${unq_dir}/dr1${STANDBY_UNQ}.dat'
    set dg_broker_config_file2 = '${FRA_DEST}/${unq_dir}/dr2${STANDBY_UNQ}.dat';
exit
EOF
    rm -f "${ORACLE_HOME}/dbs/init${STANDBY_SID}.ora"
}

configure_broker() {
    local i out
    step "broker: start on both, configuration ${BROKER_CONFIG}, enable" || return 0
    run_sql "${PRIMARY_SID}" <<<"alter system set dg_broker_start = true scope = both;"
    run_sql "${STANDBY_SID}" <<<"alter system set dg_broker_start = true scope = both;"
    sleep 20
    "${ORACLE_HOME}/bin/dgmgrl" -silent /nolog <<EOF
connect "sys/${DG_SYS_PASSWORD}@${PRIMARY_ALIAS}"
create configuration ${BROKER_CONFIG} as primary database is ${PRIMARY_UNQ} connect identifier is ${PRIMARY_ALIAS};
add database ${STANDBY_UNQ} as connect identifier is ${STANDBY_ALIAS} maintained as physical;
enable configuration;
EOF
    for i in $(seq 1 30); do
        out="$(broker_status)"
        # dgmgrl prints the status on the line after "Configuration Status:"
        if [[ "$(awk '/Configuration Status:/ { getline; print $1 }' <<<"${out}")" == "SUCCESS" ]]; then
            info "broker: configuration SUCCESS after $((i * 20)) s"
            return 0
        fi
        sleep 20
    done
    echo "${out}"
    die "broker configuration not SUCCESS after 10 minutes"
}

broker_status() {
    "${ORACLE_HOME}/bin/dgmgrl" -silent /nolog <<EOF
connect "sys/${DG_SYS_PASSWORD}@${PRIMARY_ALIAS}"
show configuration;
EOF
}

report() {
    info "state:"
    run_sql "${PRIMARY_SID}" <<<"select '  ${PRIMARY_SID}: ' || database_role || ', ' || open_mode || ', force_logging=' || force_logging from v\$database;"
    if grep -q "^${STANDBY_SID}:" /etc/oratab; then
        run_sql "${STANDBY_SID}" <<EOF || warn "standby ${STANDBY_SID} not reachable"
select '  ${STANDBY_SID}: ' || database_role || ', ' || open_mode from v\$database;
select '  ' || name || ': ' || nvl(value, '-') from v\$dataguard_stats where name in ('transport lag', 'apply lag');
select '  MRP: ' || count(*) from v\$managed_standby where process like 'MRP%';
EOF
    else
        info "  ${STANDBY_SID}: no oratab entry"
    fi
    if [[ -n "${DG_SYS_PASSWORD:-}" ]]; then
        broker_status || warn "dgmgrl show configuration failed"
    fi
}

main() {
    parse_args "$@"
    discover
    if [[ "${MODE}" == "check" ]]; then
        report
        return 0
    fi
    [[ "${DRY_RUN}" == "true" || -n "${DG_SYS_PASSWORD:-}" ]] || die "DG_SYS_PASSWORD is not set"
    preflight
    if standby_exists; then
        info "standby ${STANDBY_SID} exists and is a physical standby - nothing to build"
        report
        return 0
    fi
    prepare_primary
    prepare_network
    prepare_standby_instance
    duplicate_standby
    configure_broker
    report
}

main "$@"
