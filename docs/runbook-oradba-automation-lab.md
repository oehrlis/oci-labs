# Runbook: oradba.automation Lab Test

Lab test of the Ansible collection
[`oradba.automation`](https://github.com/oehrlis/oradba-ansible) against the real
database `CPUDB` of the `cpu-patch-test` lab - first alone, then as the primary
of a physical standby on the same host. Collection v0.2.0 shipped the roles
`oracle_home_switch` and `oracle_home_rollback`, which so far have only run
against molecule stubs with the engine in dry-run mode. This test runs them
against real databases before the production patch window.

The lab provides the host, the database, the tunnel and the secrets. The
collection brings its own tree on the host, so the two do not touch each other:

<!-- markdownlint-disable MD013 MD060 -->
| | Lab role `db19_engineering` | Collection `oradba.automation` |
| --- | --- | --- |
| AutoUpgrade | `/opt/autoupgrade/autoupgrade.jar`, plain `java -jar` | engine `odb_autoupgrade` 0.6.5 under `/u00/app/oracle/local/odb_autoupgrade` |
| Log directory | `/u00/app/oracle/cfgtoollogs/autoupgrade` | below the engine base |
| Homes | `product/<RU>/dbhome_1` | `product/<RU>.0.0` |
| Patch list | `db19_patch_list_*` in the role | profile from `cpu-patch-tests/profiles/` |
| Entry point | `make cpu-lab-*` | `make cpu-lab-coll*` |
<!-- markdownlint-restore -->

Separate log directories matter: a deploy that keeps its restore point leaves an
open AutoUpgrade job behind, and that job blocks every later job that uses the
same log directory (see the lab runbook, "A pending deploy job blocks every later
AutoUpgrade job").

## What is under test

- `site_setup`: groups and GIDs, user, layout, engine 0.6.5 pinned by sha256, MOS
  keystore
- `patch_download`: profile `2026-10_db19_linux` (RU 19.33 + OJVM + OPatch +
  DPBP, gold image), pin file, verification
- `home_create`: `create_home` from the profile folder, root scripts,
  `au_home_verify.sh`
- `patch_apply`: preflight, then `oracle_home_switch` - phase `standalone` with
  `CPUDB` alone, phases `standby` and `primary` with the standby. This is the
  part that has never run on a real database
- `patch_rollback`, both modes: `restore` (flashback to the deploy restore point)
  and `home` (previous home plus datapatch). Also never run on a real database

The lab builds `CPUDB` at RU 19.32 (`db_base_ru`), the switch goes to 19.33 - the
path of the October CPU cycle, so a failure points at the collection rather than
at a new Release Update. AutoUpgrade serves only the current and the previous RU:
19.33 stays downloadable until the CPU of 2027-01-19.

The test runs collection 0.2.1 as released (`COLL_VERSION`), with its own
engine pin 0.6.5 and package list - no engine override in the group_vars. The
switch and rollback roles are unchanged since v0.2.0; 0.2.1 adds the engine pin,
the package `zip` (needed by `create_home`) and `oradba_patch_restoration` (left
empty here: Enterprise Edition keeps the AutoUpgrade default).

## Prerequisites

- The lab exists with `CPUDB` at the base RU. After a destroy:
  `make cpu-lab-apply` (asks), `make cpu-lab-repo-par` (gold image from orarepo),
  `make cpu-lab-install BASTION=1`
- `eval $(op signin)` for the steps `setup`, `download` and `dg` - the MOS
  credentials come from `op://secrets/Oracle-MOS`, the SYS password from the
  Terraform output
- `cpu-patch-tests` checked out next to `oci-labs`, or `CPU_PATCH_TESTS_DIR`
  pointing at it. Read only - nothing is written there
- The Mac stays awake for the whole run: lid open, on power, online
- The collection on the controller, once:

```bash
make cpu-lab-coll-install    # downloads v0.2.1, checks sha256, installs to ansible/collections
make cpu-lab-coll-check      # offline: syntax, resolved variables, profile file present
```

## Sequence - standalone

Every step takes `BASTION=1`, which builds and probes the tunnel first. Run the
read-only state report after every step that changes something - it prints the
oratab entry, `version_full`, open mode, restore points, the last SQL patch and
the number of invalid objects.

```bash
make cpu-lab-start
make cpu-lab-coll STEP=verify BASTION=1               # baseline: 19.32, no restore point
make cpu-lab-coll STEP=setup BASTION=1
make cpu-lab-coll STEP=download BASTION=1
make cpu-lab-coll STEP=home BASTION=1
make cpu-lab-coll STEP=apply BASTION=1                # switch 19.32 -> 19.33.0.0
make cpu-lab-coll-rollback MODE=restore BASTION=1     # flashback, back to 19.32
make cpu-lab-coll STEP=apply BASTION=1                # second switch
make cpu-lab-coll-rollback MODE=home BASTION=1        # old home plus datapatch, data kept
```

Before the first step, look at the baseline. If it reports a restore point, or if
`df -h /u00` shows less than about 40 GB free, sort that out first: the profile
download includes a gold image, and the new home needs about 10 GB.

The second `apply` is deliberate. After a `restore` rollback the deploy job of
the first switch is still open in the engine's log directory. Whether the
collection starts a new deploy or AutoUpgrade resumes the old one is exactly the
behaviour molecule cannot show.

## Sequence - Data Guard

Starts where the standalone part ends: `CPUDB` on the base home after
`rollback home`, the 19.33 home in place. Drop the restore points of the
standalone part first (Clean up) - the standby is a copy of the primary, and a
leftover restore point is reused by `rollback restore`.

```bash
make cpu-lab-coll STEP=dg BASTION=1                   # standby CPUDBS (CPUDB_S) + broker
make cpu-lab-coll STEP=verify BASTION=1               # both roles, lag, MRP
make cpu-lab-coll STEP=apply BASTION=1 ANSIBLE_EXTRA="-e lab_coll_dg=true"
make cpu-lab-coll-rollback MODE=home BASTION=1 ANSIBLE_EXTRA="-e lab_coll_dg=true"
make cpu-lab-coll-rollback MODE=restore BASTION=1 ANSIBLE_EXTRA="-e lab_coll_dg=true"   # must be refused
```

`STEP=dg` runs `ansible/playbooks/files/lab-dg-standby.sh` as `oracle`: force
logging, standby redo logs and broker file locations on the primary, aliases
`DG_CPUDB` / `DG_CPUDB_S` and static `_DGMGRL` entries appended as a marked
block to `tnsnames.ora` and `listener.ora` of the base home, `RMAN DUPLICATE ...
FOR STANDBY FROM ACTIVE DATABASE`, then broker configuration `lab_dg` until
`SUCCESS`. A second run reports the existing standby and builds nothing. This is
lab preparation, not a collection feature.

Both databases run on one host from one home and share listener `LISTENER`.
That is cheaper than two hosts and covers what molecule cannot: the phase
classification of a real standby, the AutoUpgrade deploy on a mounted standby
and datapatch redo reaching the standby. Not covered: the play order across
hosts - a second run with two hosts (`lab_count = 2`) follows separately.

Watch in particular (not in the pass table, write down what happens):

- The static `_DGMGRL` entries in `listener.ora` name the base home. After the
  switch they still do, unless the collection or AutoUpgrade rewrites them
- The listener runs from the new home after the standby switch; the primary
  switch then stops "the listener in the source home" - what does it do with a
  listener that already moved
- What deploy copies into the target home: `ls -l <home>/dbs <home>/network/admin`
  before and after (spfile, password file, `dr*.dat` stay outside the home)

## Pass criteria

<!-- markdownlint-disable MD013 MD060 -->
| Step | Expected |
| --- | --- |
| `setup` | no GID mismatch reported, engine `VERSION` 0.6.5, `au_keystore.sh --check` ok; a second run changes nothing |
| `download` | pin file `au_patch.env` in `.../patches/2026-10_db19_linux`, `au_patch_verify.sh` ok |
| `home` | `/u00/app/oracle/product/19.33.0.0` registered in `/u00/app/oraInventory`, `au_home_verify.sh` ok |
| `apply` | oratab -> `19.33.0.0`, `version_full` 19.33, listener `LISTENER` up from the new home, `tnsnames.ora` copied, 0 new invalid objects, switch record `logs/home_switch_CPUDB.json` |
| `rollback restore` | oratab -> `19.32/dbhome_1`, `version_full` 19.32, PDBs open, autostart back on |
| second `apply` | same as the first, or a clear message why not |
| `rollback home` | oratab -> `19.32/dbhome_1`, `version_full` 19.32, last SQL patch is the 19.32 RU, utlrp done |
| `dg` | `CPUDBS` PHYSICAL STANDBY, MOUNTED, MRP running, broker `SUCCESS`, apply lag near 0 |
| DG `apply`, phase `standby` | `CPUDBS` mounted from `19.33.0.0`, redo apply running again (broker), no datapatch on the standby; `CPUDB` reported for phase primary |
| DG `apply`, phase `standalone` | no database switched, both reported with their phase |
| DG `apply`, phase `primary` | `CPUDB` open from `19.33.0.0`, datapatch `SUCCESS`, broker `SUCCESS`, standby lag back to near 0 |
| DG second `apply` | both databases skipped and reported (already on the target home) |
| DG `rollback home` | `CPUDB` first, then `CPUDBS`, both on `19.32/dbhome_1`, apply running, broker `SUCCESS` |
| DG `rollback restore` | refused for both Data Guard members, clear message, nothing changed |
<!-- markdownlint-restore -->

Every deviation is a collection finding, not a lab finding. File it as an issue
in `oehrlis/oradba-ansible` (rule 7) - do not patch the installed collection.

## Evidence for odb_autoupgrade runtime data (issue 20, item 7)

The same run carries the deploy check of the engine `odb_autoupgrade`: which
files a deploy with real SIDs leaves below the log directory (`status.json`,
`progress.json`, `datapatch_summary.log`, rendered config). No second apply is
needed - `STEP=evidence` is read-only and reads what `apply` just wrote.

Run it right after an `apply`, **before** the next rollback (a rollback can move
or remove job directories). The label keeps the files apart:

```bash
make cpu-lab-coll STEP=evidence BASTION=1 ANSIBLE_EXTRA="-e lab_coll_evidence_label=standalone-apply1"
make cpu-lab-coll STEP=evidence BASTION=1 ANSIBLE_EXTRA="-e lab_coll_evidence_label=dg-apply -e lab_coll_dg=true"
```

Place them in the sequences above: first after the first standalone `apply`,
second after the Data Guard `apply` (phases standby and primary done). Output:
`ansible/reports/au-runtime-<host>-<label>.txt` (git-ignored, 0600). Hand both
files to the session that works on odb_autoupgrade issue 20; do not edit them.
The script (`files/lab-au-evidence.sh`) uses find, ls and head only and filters
password and keystore lines out of config files.

## Clean up

The collection does not drop the restore point of a deploy (`patch-apply.md`,
"The restore point stays until it is dropped"). After the last rollback, drop it
so the fast recovery area does not fill and the next lab deploy starts clean:

```sql
-- as SYSDBA from the base home; names from the state report
select name from v$restore_point where guarantee_flashback_database = 'YES';
drop restore point <name>;
```

On the standby, the restore point of its deploy is dropped the same way (redo
apply stopped first: `edit database CPUDB_S set state = 'APPLY-OFF'` in dgmgrl,
afterwards `APPLY-ON`).

The collection homes, the engine tree and the standby may stay on the host until
the lab is destroyed - the env is destroyed after the run (`make cpu-lab-destroy`).
To reclaim space earlier, detach `product/19.33.0.0` from the inventory and
delete it. Never delete it while oratab still points at it.

## Troubleshooting

- `Unable to parse .../inventories/cpu-patch-test`: the group declaration
  `inventories/cpu-patch-test/hosts.yml` is missing
- `profile_file_exists: false` in `cpu-lab-coll-check`: `CPU_PATCH_TESTS_DIR`
  does not point at a `cpu-patch-tests` checkout
- `couldn't resolve module/action` or `unable to find playbook
  oradba.automation.*`: run `make cpu-lab-coll-install`; `ansible/ansible.cfg`
  lists `./collections` first in `collections_path`
- `UNREACHABLE` mid-run: the Bastion session was dropped - rerun with
  `BASTION=1`, which re-creates it
- `STEP=dg` stops with `listener.ora already has SID_LIST_LISTENER`: the script
  only appends a marked block and never edits an existing one - add the two
  `_DGMGRL` entries by hand and rerun
- `ORA-12528` or `ORA-12514` during the duplicate: the static entry for
  `CPUDB_S_DGMGRL` is not registered - `lsnrctl status LISTENER` must list it
  with status UNKNOWN
- `'zip' not found` in `home`: the package list of the group_vars was not
  applied - rerun `STEP=setup`
