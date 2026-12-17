# ------------------------------------------------------------------------------
# OraDBA - Oracle Database Infrastructure and Security, 5630 Muri, Switzerland
# ------------------------------------------------------------------------------
# Name.......: Makefile
# Author.....: Stefan Oehrli (oes) stefan.oehrli@oradba.ch
# Editor.....: Stefan Oehrli
# Date.......: 19.08.2026
# Version....: see VERSION (header stays version-free, RA-oci-labs-032)
# Purpose....: Lifecycle automation for the OCI lab stacks - lint, validate, and
#              the cpu-patch-test lab (build, install, patch, verify, destroy).
# Notes......: Config via terraform/envs/<env>/.env (auto-sourced per target).
#              Secrets come from 1Password at run time - never from this file.
#              Use 'make help' for targets.
# Reference..: https://github.com/oehrlis/oci-labs
# License....: Apache License Version 2.0, January 2004 as shown
#              at http://www.apache.org/licenses/
# ------------------------------------------------------------------------------

SHELL := /bin/bash
.SHELLFLAGS := -eu -o pipefail -c
.DEFAULT_GOAL := help
MAKEFLAGS += --no-builtin-rules
.SUFFIXES:

# Ensure Homebrew-installed tools are found regardless of caller's PATH
PATH := /opt/homebrew/bin:/usr/local/bin:$(PATH)
export PATH

# -- Colors --------------------------------------------------------------------
COLOR_RESET  := \033[0m
COLOR_BOLD   := \033[1m
COLOR_GREEN  := \033[32m
COLOR_YELLOW := \033[33m
COLOR_BLUE   := \033[34m
COLOR_RED    := \033[31m

# -- Project -------------------------------------------------------------------
PROJECT_NAME := oci-labs
VERSION      := $(shell cat VERSION 2>/dev/null || echo "0.0.0")

# -- Directories ---------------------------------------------------------------
TF_DIR      := terraform
ANSIBLE_DIR := ansible
DOC_DIR     := docs
TOOLS_DIR   := tools

# -- CPU patch labs ------------------------------------------------------------
# One stack per product/release on the shared CPU network. CPU_ENV picks the
# stack every cpu-lab-* target works on - cpu-patch-test (19c) by default,
# CPU_ENV=cpu-patch-26ai for 26ai. Each stack has its own tunnel port, so two
# labs can be driven at the same time.
CPU_ENV       ?= cpu-patch-test
CPU_ENV_DIR   := $(TF_DIR)/envs/$(CPU_ENV)
CPU_ENV_FILE  := $(CPU_ENV_DIR)/.env
CPU_PLAN_FILE := tfplan
CPU_INVENTORY := inventories/generated/$(CPU_ENV)/hosts.yml
CPU_TUNNEL_PORT_cpu-patch-test := 2222
CPU_TUNNEL_PORT_cpu-patch-26ai := 2224
CPU_TUNNEL_PORT_cpu-patch-wls := 2225
CPU_PLAYBOOK_cpu-patch-wls := playbooks/lab-wls-patch.yml
CPU_PLAYBOOK  := $(or $(CPU_PLAYBOOK_$(CPU_ENV)),playbooks/lab-cpu-patch.yml)

# 1Password references. Read inside recipe bodies only - never at parse time,
# because a $(shell op read ...) would run before any 'op signin'.
OP_MOS_USER := op://secrets/Oracle-MOS/username
OP_MOS_PASS := op://secrets/Oracle-MOS/password

# -- Tool detection ------------------------------------------------------------
TERRAFORM    := $(shell PATH="$(PATH)" command -v terraform 2>/dev/null)
ANSIBLE      := $(shell PATH="$(PATH)" command -v ansible-playbook 2>/dev/null)
ANSIBLE_EXTRA ?=

# BASTION=1 routes every Ansible target through the Bastion tunnel and ensures
# it is up first. Without it the host/port override had to be repeated on every
# single call, and a tunnel that died mid-session produced UNREACHABLE rather
# than a retry. See the Bastion section for why a listening port is not proof.
#
# 'override' is required: without it a command-line ANSIBLE_EXTRA="-e ..."
# replaces this append wholesale, and Ansible silently goes to the public IP
# from the inventory instead of the tunnel.
ifeq ($(BASTION),1)
override ANSIBLE_EXTRA += -e ansible_host=127.0.0.1 -e ansible_port=$(BASTION_LOCAL_PORT)
BASTION_DEP := cpu-lab-bastion-tunnel
else
BASTION_DEP :=
endif
ANSIBLE_LINT := $(shell PATH="$(PATH)" command -v ansible-lint 2>/dev/null)
YAMLLINT     := $(shell PATH="$(PATH)" command -v yamllint 2>/dev/null)
MARKDOWNLINT := $(shell PATH="$(PATH)" command -v markdownlint 2>/dev/null || \
                        PATH="$(PATH)" command -v markdownlint-cli 2>/dev/null)
SHELLCHECK   := $(shell PATH="$(PATH)" command -v shellcheck 2>/dev/null)
GITLEAKS     := $(shell PATH="$(PATH)" command -v gitleaks 2>/dev/null)
OP           := $(shell PATH="$(PATH)" command -v op 2>/dev/null)
OCI          := $(shell PATH="$(PATH)" command -v oci 2>/dev/null)
GIT          := $(shell PATH="$(PATH)" command -v git 2>/dev/null)

# -- Verbosity -----------------------------------------------------------------
V ?=
Q := $(if $(V),,@)

# ==============================================================================
# Help
# ==============================================================================

.PHONY: help
help: ## Show this help message
	@echo -e "$(COLOR_BOLD)$(PROJECT_NAME) Makefile$(COLOR_RESET)"
	@echo "Version: $(VERSION)"
	@echo ""
	@echo "CPU patch lab - quarterly cycle:"
	@echo "  make cpu-lab-plan                    # dry-run, no changes"
	@echo "  make cpu-lab-apply                   # build the infrastructure"
	@echo "  make cpu-lab-install                 # OS + Oracle 19c at the base RU"
	@echo "  make cpu-lab-patch                   # AutoUpgrade to the target RU"
	@echo "  make cpu-lab-verify                  # confirm the patch level"
	@echo "  make cpu-lab-destroy                 # tear everything down"
	@echo ""
	@echo "Release workflow:"
	@echo "  Patch : make release                 # bump patch -> commit -> tag"
	@echo "  Minor : make version-bump-minor && make tag"
	@echo "  Major : make version-bump-major && make tag"
	@echo "  After : git push origin main && git push origin v$(VERSION)"
	@echo ""
	@echo -e "$(COLOR_BOLD)Lint and Format:$(COLOR_RESET)"
	@grep -E '^(lint|fmt)[a-zA-Z_-]*:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  $(COLOR_GREEN)%-24s$(COLOR_RESET) %s\n", $$1, $$2}'
	@echo ""
	@echo -e "$(COLOR_BOLD)CPU Patch Lab:$(COLOR_RESET)"
	@grep -E '^cpu-lab-[a-zA-Z_-]*:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  $(COLOR_GREEN)%-24s$(COLOR_RESET) %s\n", $$1, $$2}'
	@echo ""
	@echo -e "$(COLOR_BOLD)LRN6087 Data Safe Demo:$(COLOR_RESET)"
	@grep -E '^dsdemo-[a-zA-Z_-]*:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  $(COLOR_GREEN)%-24s$(COLOR_RESET) %s\n", $$1, $$2}'
	@echo ""
	@echo -e "$(COLOR_BOLD)ACE Credit Report:$(COLOR_RESET)"
	@grep -E '^cost-report[a-zA-Z_-]*:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  $(COLOR_GREEN)%-24s$(COLOR_RESET) %s\n", $$1, $$2}'
	@echo ""
	@echo -e "$(COLOR_BOLD)Cleanup:$(COLOR_RESET)"
	@grep -E '^clean[a-zA-Z_-]*:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  $(COLOR_GREEN)%-24s$(COLOR_RESET) %s\n", $$1, $$2}'
	@echo ""
	@echo -e "$(COLOR_BOLD)Version Management:$(COLOR_RESET)"
	@grep -E '^(version|check-version)[a-zA-Z_-]*:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  $(COLOR_GREEN)%-24s$(COLOR_RESET) %s\n", $$1, $$2}'
	@echo ""
	@echo -e "$(COLOR_BOLD)Release Management:$(COLOR_RESET)"
	@grep -E '^(tag|release):.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  $(COLOR_GREEN)%-24s$(COLOR_RESET) %s\n", $$1, $$2}'
	@echo ""
	@echo -e "$(COLOR_BOLD)Setup:$(COLOR_RESET)"
	@grep -E '^hooks:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  $(COLOR_GREEN)%-24s$(COLOR_RESET) %s\n", $$1, $$2}'
	@echo ""
	@echo -e "$(COLOR_BOLD)Info:$(COLOR_RESET)"
	@grep -E '^status:.*?## ' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  $(COLOR_GREEN)%-24s$(COLOR_RESET) %s\n", $$1, $$2}'

# ==============================================================================
# Guards
# ==============================================================================

.PHONY: guard-terraform guard-ansible guard-op guard-oci guard-cpu-env

guard-terraform:
	@[[ -n "$(TERRAFORM)" ]] || \
	  { echo "❌ terraform not found. Install: brew install terraform"; exit 1; }

guard-ansible:
	@[[ -n "$(ANSIBLE)" ]] || \
	  { echo "❌ ansible-playbook not found. Install: brew install ansible"; exit 1; }

guard-op:
	@[[ -n "$(OP)" ]] || \
	  { echo "❌ 1Password CLI not found. Install: brew install 1password-cli"; exit 1; }

guard-oci:
	@[[ -n "$(OCI)" ]] || \
	  { echo "❌ OCI CLI not found. Install: brew install oci-cli"; exit 1; }

guard-cpu-env:
	@[[ -f "$(CPU_INVENTORY_ABS)" ]] || \
	  { echo "❌ Inventory $(CPU_INVENTORY_ABS) missing - run 'make cpu-lab-apply' first"; exit 1; }

CPU_INVENTORY_ABS := $(ANSIBLE_DIR)/$(CPU_INVENTORY)

# ==============================================================================
# Lint and Format
# ==============================================================================

.PHONY: lint
lint: lint-terraform lint-ansible lint-ansible-syntax lint-yaml lint-markdown lint-shell lint-secrets check-version ## Run all lint checks

.PHONY: fmt-terraform
fmt-terraform: guard-terraform ## Format Terraform files in-place
	$(Q)"$(TERRAFORM)" fmt -recursive "$(TF_DIR)"
	@echo "✅ Terraform files formatted"

.PHONY: lint-terraform
# terraform/global is validated too (RA-oci-labs-024). A failing directory fails
# the target - the loop used to report only the exit code of the last one.
lint-terraform: guard-terraform ## Check Terraform formatting and validate every env, template and global
	@echo -e "$(COLOR_BOLD)terraform fmt -check$(COLOR_RESET)"
	$(Q)"$(TERRAFORM)" fmt -check -recursive "$(TF_DIR)"
	@echo -e "$(COLOR_BOLD)terraform validate per env, template and global$(COLOR_RESET)"
	@failed=""; \
	for env in $(TF_DIR)/global/ $(TF_DIR)/envs/*/ $(TF_DIR)/templates/*/; do \
	  [[ -f "$$env/provider.tf" ]] || { echo "--- $$env SKIPPED: no provider.tf, nothing to validate"; continue; }; \
	  echo "--- $$env"; \
	  ( cd "$$env" && "$(TERRAFORM)" init -backend=false -input=false >/dev/null && "$(TERRAFORM)" validate ) || failed="$$failed $$env"; \
	done; \
	[[ -z "$$failed" ]] || { echo "❌ terraform validate failed in:$$failed" >&2; exit 1; }
	@echo "✅ Terraform lint complete"

.PHONY: lint-ansible
lint-ansible: ## Lint Ansible roles and playbooks with ansible-lint
	@[[ -n "$(ANSIBLE_LINT)" ]] || \
	  { echo "❌ ansible-lint not found. Install: brew install ansible-lint"; exit 1; }
	$(Q)cd "$(ANSIBLE_DIR)" && "$(ANSIBLE_LINT)" roles/ playbooks/

.PHONY: lint-ansible-syntax
# A syntax check needs no lab: an inline localhost inventory is enough, so it runs
# in `make lint` and in CI (RA-oci-labs-025).
lint-ansible-syntax: guard-ansible ## Syntax-check the cpu-patch playbook (no lab needed)
	$(Q)cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" -i "localhost," "$(CPU_PLAYBOOK)" --syntax-check

.PHONY: lint-yaml
lint-yaml: ## Lint YAML files with yamllint
	@[[ -n "$(YAMLLINT)" ]] || \
	  { echo "❌ yamllint not found. Install: brew install yamllint"; exit 1; }
	$(Q)"$(YAMLLINT)" "$(ANSIBLE_DIR)"

.PHONY: lint-markdown
# markdownlint expands the glob itself so that .markdownlintignore applies.
# A find/xargs pipeline passes explicit paths, which the ignore file cannot
# override - generated reports under ansible/reports/ were linted that way.
lint-markdown: ## Lint markdown files with markdownlint
	@[[ -n "$(MARKDOWNLINT)" ]] || \
	  { echo "❌ markdownlint not found. Install: npm install -g markdownlint-cli"; exit 1; }
	$(Q)"$(MARKDOWNLINT)" "**/*.md"

.PHONY: lint-shell
lint-shell: ## Lint shell scripts with shellcheck
	@[[ -n "$(SHELLCHECK)" ]] || \
	  { echo "❌ shellcheck not found. Install: brew install shellcheck"; exit 1; }
	$(Q)find "$(TOOLS_DIR)" bootstrap demos ansible/playbooks/files -type f -name "*.sh" -print0 2>/dev/null | \
		xargs -0 -r "$(SHELLCHECK)" -x -S warning
	$(Q)"$(SHELLCHECK)" -x -S warning "$(TOOLS_DIR)"/git-hooks/*

# Full history, all refs, with the repo config (default rules + OCI rules). The
# reviewed historical findings are allowlisted in .gitleaks.toml by commit, path
# and rule - anything else fails. Local untracked files (state, .env) are not
# scanned: they are not in the repo.
.PHONY: lint-secrets
lint-secrets: ## Scan the git history for secrets with gitleaks (.gitleaks.toml)
	@[[ -n "$(GITLEAKS)" ]] || \
	  { echo "❌ gitleaks not found. Install: brew install gitleaks"; exit 1; }
	$(Q)"$(GITLEAKS)" git --config .gitleaks.toml --redact --no-banner --log-opts=--all .

.PHONY: preflight
# Read-only check of a layer directory (copy of terraform/templates/core or
# host-on-core with backend.hcl + terraform.tfvars) against its target.
preflight: ## Check that a layer's target has every shared resource (DIR=<layer dir>), read-only
	$(Q)[[ -n "$(DIR)" ]] || { echo "Usage: make preflight DIR=<layer dir>"; exit 2; }
	$(Q)"$(TOOLS_DIR)/lab_preflight.sh" "$(DIR)"

.PHONY: check-version
check-version: ## Validate semantic version format in VERSION file
	@grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$$' VERSION \
		&& echo "Version is valid: $(VERSION)" \
		|| (echo "Invalid version format in VERSION"; exit 1)

# ==============================================================================
# Setup
# ==============================================================================

# Links tools/git-hooks/pre-commit into the hooks dir (gitleaks on staged
# changes). An existing foreign hook is never overwritten silently: the target
# stops and names it; FORCE=1 replaces it.
.PHONY: hooks
hooks: ## Install the gitleaks pre-commit hook (FORCE=1 replaces a foreign hook)
	@hooks_dir="$$(git rev-parse --git-path hooks)"; \
	target="$$hooks_dir/pre-commit"; \
	src="$(CURDIR)/$(TOOLS_DIR)/git-hooks/pre-commit"; \
	mkdir -p "$$hooks_dir"; \
	if [[ -e "$$target" || -L "$$target" ]] && [[ "$$(readlink "$$target" 2>/dev/null)" != "$$src" ]]; then \
	  if [[ "$(FORCE)" != "1" ]]; then \
	    echo "❌ $$target exists and is not ours - not replaced. Re-run with FORCE=1" >&2; exit 1; \
	  fi; \
	  echo "⚠️  FORCE=1: replacing $$target"; \
	fi; \
	ln -sfn "$$src" "$$target"; \
	echo "✅ pre-commit hook -> $$src"
	@[[ -n "$(GITLEAKS)" ]] || echo "⚠️  gitleaks not found - the hook blocks every commit until: brew install gitleaks"

# ==============================================================================
# CPU Patch Lab
# ==============================================================================
# Every target sources $(CPU_ENV_FILE) when present, so TF_VAR_* overrides are
# picked up without the caller having to remember 'source .env'.

# ==============================================================================
# Core stack - shared, long-lived resources
# ==============================================================================
# Optional. A lab env can build its own core when none is found; deploying this
# is what makes the core survive a lab destroy. See terraform/envs/core/README.md
# for the ownership rule.

CORE_ENV_DIR := $(TF_DIR)/envs/core

.PHONY: core-init
core-init: guard-terraform ## Init Terraform for the shared core env
	$(Q)cd "$(CORE_ENV_DIR)" && "$(TERRAFORM)" init -input=false

.PHONY: core-plan
core-plan: guard-terraform ## Plan the shared core env (dry-run)
	$(Q)cd "$(CORE_ENV_DIR)" && "$(TERRAFORM)" plan -input=false

.PHONY: core-apply
core-apply: guard-terraform ## Build the shared core (network, bucket, Bastion)
	$(Q)cd "$(CORE_ENV_DIR)" && "$(TERRAFORM)" apply -input=false

.PHONY: core-output
core-output: guard-terraform ## Show the core outputs a lab stack consumes
	$(Q)cd "$(CORE_ENV_DIR)" && "$(TERRAFORM)" output

.PHONY: core-destroy
core-destroy: guard-terraform ## Tear the shared core down (asks, YES=1 to skip)
	@echo "⚠️  This removes the network every lab stack depends on."
	@if [[ "$(YES)" != "1" ]]; then \
	  read -r -p "    Continue? [y/N] " a; [[ "$$a" == "y" ]] || { echo "aborted"; exit 1; }; \
	fi
	$(Q)cd "$(CORE_ENV_DIR)" && "$(TERRAFORM)" destroy -input=false $(if $(YES),-auto-approve,)

.PHONY: cpu-lab-init
cpu-lab-init: guard-terraform ## Init Terraform for the CPU_ENV stack (default cpu-patch-test)
	$(Q)cd "$(CPU_ENV_DIR)" && "$(TERRAFORM)" init -input=false
	@echo "✅ $(CPU_ENV) initialised"

.PHONY: cpu-lab-plan
cpu-lab-plan: guard-terraform ## Plan the CPU_ENV stack (dry-run, writes tfplan)
	$(Q)cd "$(CPU_ENV_DIR)" && \
	  set -a; [[ -f .env ]] && . ./.env; set +a; \
	  "$(TERRAFORM)" plan -input=false -out="$(CPU_PLAN_FILE)"

.PHONY: cpu-lab-apply
cpu-lab-apply: guard-terraform ## Build the lab infra - applies a saved tfplan, or plans fresh (REPLAN=1 forces fresh)
	$(Q)cd "$(CPU_ENV_DIR)" && \
	  set -a; [[ -f .env ]] && . ./.env; set +a; \
	  if [[ "$(REPLAN)" == "1" ]] && [[ -f "$(CPU_PLAN_FILE)" ]]; then \
	    echo "REPLAN=1 - discarding the saved plan"; \
	    rm -f "$(CPU_PLAN_FILE)"; \
	  fi; \
	  if [[ -f "$(CPU_PLAN_FILE)" ]]; then \
	    age=$$(( ( $$(date +%s) - $$(stat -f %m "$(CPU_PLAN_FILE)") ) / 60 )); \
	    echo -e "$(COLOR_YELLOW)Applying the saved plan $(CPU_PLAN_FILE) (created $$age min ago).$(COLOR_RESET)"; \
	    echo "A saved plan applies WITHOUT a confirmation prompt."; \
	    echo "Review it first with : make cpu-lab-show"; \
	    echo "Plan again instead   : make cpu-lab-apply REPLAN=1"; \
	    rc=0; "$(TERRAFORM)" apply -input=false "$(CPU_PLAN_FILE)" || rc=$$?; \
	    rm -f "$(CPU_PLAN_FILE)"; \
	    if [[ $$rc -ne 0 ]]; then echo "❌ terraform apply failed (rc=$$rc) - the saved plan is spent, run: make cpu-lab-apply CPU_ENV=$(CPU_ENV) REPLAN=1"; exit $$rc; fi; \
	  else \
	    echo "No saved plan - Terraform will plan now and ask for confirmation."; \
	    "$(TERRAFORM)" apply -input=false || { rc=$$?; echo "❌ terraform apply failed (rc=$$rc)"; exit $$rc; }; \
	  fi
	@echo "✅ Infrastructure ready - inventory: $(CPU_INVENTORY_ABS)"

.PHONY: cpu-lab-show
cpu-lab-show: guard-terraform ## Show the saved tfplan in human-readable form
	@[[ -f "$(CPU_ENV_DIR)/$(CPU_PLAN_FILE)" ]] || \
	  { echo "❌ No saved plan at $(CPU_ENV_DIR)/$(CPU_PLAN_FILE) - run 'make cpu-lab-plan'"; exit 1; }
	$(Q)cd "$(CPU_ENV_DIR)" && "$(TERRAFORM)" show "$(CPU_PLAN_FILE)"

# ------------------------------------------------------------------------------
# Ansible secrets
# ------------------------------------------------------------------------------
# Secrets go to Ansible in a 0600 JSON file, never on the command line. An argv
# is world-readable through ps, so "-e mos_password=..." exposed the MOS account
# and the database SYS password to every local user for the whole run - and an
# AutoUpgrade run lasts an hour.
#
# The values reach python3 through the environment rather than argv for the same
# reason; /proc/<pid>/environ and "ps -E" are owner-restricted, argv is not.
# The trap removes the file on success, error and Ctrl-C alike.
# LAB_MOS_USER / LAB_MOS_PASS in the environment skip the op read: cpu-patch-tests'
# lab-run reads 1Password once at its start, so a long run needs nobody at the
# keyboard later (an unanswered prompt times out and fails the step).
define cpu_lab_ansible_secrets
umask 077; \
if [[ -n "$${LAB_MOS_USER:-}" && -n "$${LAB_MOS_PASS:-}" ]]; then \
  mos_user="$$LAB_MOS_USER"; mos_pass="$$LAB_MOS_PASS"; \
else \
  echo "🔐 1Password: confirm the prompt now (MOS credentials)"; \
  mos_user="$$("$(OP)" read '$(OP_MOS_USER)')" || { echo "❌ op read failed - run: eval \$$(op signin)"; exit 1; }; \
  mos_pass="$$("$(OP)" read '$(OP_MOS_PASS)')" || { echo "❌ op read failed - run: eval \$$(op signin)"; exit 1; }; \
fi; \
sys_pass="$$(cd "$(CPU_ENV_DIR)" && "$(TERRAFORM)" output -raw db_sys_password 2>/dev/null || echo '')"; \
ks_pass="$$(cd "$(CPU_ENV_DIR)" && "$(TERRAFORM)" output -raw autoupgrade_keystore_password 2>/dev/null || echo '')"; \
patch_url="$$(cat "$(PATCH_PAR_FILE)" 2>/dev/null || true)"; \
repo_url="$$(cat "$(REPO_PAR_FILE)" 2>/dev/null || true)"; \
if [[ -n "$$patch_url" ]]; then echo "ℹ️  Target RU from the bucket PAR in $(PATCH_PAR_FILE) - not from MOS (make cpu-lab-par-revoke to undo)"; fi; \
vars_file="$$(mktemp "$${TMPDIR:-/tmp}/cpu-lab-vars.XXXXXX")"; \
trap 'rm -f "$$vars_file"' EXIT INT TERM; \
MOS_USER="$$mos_user" MOS_PASS="$$mos_pass" SYS_PASS="$$sys_pass" KS_PASS="$$ks_pass" PATCH_URL="$$patch_url" REPO_URL="$$repo_url" \
  python3 -c 'import json, os, sys; json.dump({"mos_username": os.environ["MOS_USER"], "mos_password": os.environ["MOS_PASS"], "db19_sys_password": os.environ["SYS_PASS"], "db19_autoupgrade_keystore_password": os.environ["KS_PASS"], "db19_patch_url": os.environ["PATCH_URL"], "lab_repo_url": os.environ["REPO_URL"]}, open(sys.argv[1], "w"))' "$$vars_file"
endef

.PHONY: cpu-lab-install
cpu-lab-install: $(BASTION_DEP) guard-ansible guard-op guard-cpu-env ## Install OS prereqs + Oracle 19c at the base RU
	$(Q)$(cpu_lab_ansible_secrets); \
	  cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" -i "$(CPU_INVENTORY)" "$(CPU_PLAYBOOK)" \
	    --tags install -e @"$$vars_file" $(ANSIBLE_EXTRA)

.PHONY: cpu-lab-patch
cpu-lab-patch: $(BASTION_DEP) guard-ansible guard-op guard-cpu-env ## Run the AutoUpgrade out-of-place patch to the target RU
	$(Q)$(cpu_lab_ansible_secrets); \
	  cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" -i "$(CPU_INVENTORY)" "$(CPU_PLAYBOOK)" \
	    --tags patch -e @"$$vars_file" $(ANSIBLE_EXTRA)

.PHONY: cpu-lab-verify
# WebLogic needs the admin password and the repository PAR in every step (the role
# asserts both first) - verify and rollback included. The database steps do not, so
# they keep running without a 1Password prompt (2026-11-03: WLS verify failed on it).
CPU_LAB_WLS_SECRETS = $(if $(filter cpu-patch-wls,$(CPU_ENV)),$(cpu_lab_ansible_secrets);,vars_file="";)

cpu-lab-verify: $(BASTION_DEP) guard-ansible guard-cpu-env ## Verify the post-patch state (read-only)
	$(Q)$(CPU_LAB_WLS_SECRETS) \
	  cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" -i "$(CPU_INVENTORY)" "$(CPU_PLAYBOOK)" --tags verify \
	    $${vars_file:+-e @"$$vars_file"} $(ANSIBLE_EXTRA)

.PHONY: cpu-lab-step
cpu-lab-step: $(BASTION_DEP) guard-ansible guard-op guard-cpu-env ## Run a single tag: make cpu-lab-step TAG=create_home
	@[[ -n "$(TAG)" ]] || { echo "❌ TAG is required, e.g. make cpu-lab-step TAG=prereq"; exit 1; }
	$(Q)$(cpu_lab_ansible_secrets); \
	  cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" -i "$(CPU_INVENTORY)" "$(CPU_PLAYBOOK)" \
	    --tags "$(TAG)" -e @"$$vars_file" $(ANSIBLE_EXTRA)

.PHONY: cpu-lab-output
cpu-lab-output: guard-terraform ## Show Terraform outputs for the lab
	$(Q)cd "$(CPU_ENV_DIR)" && "$(TERRAFORM)" output

.PHONY: cpu-lab-ssh
cpu-lab-ssh: guard-terraform ## Print the SSH command(s) for the lab host(s)
	$(Q)cd "$(CPU_ENV_DIR)" && "$(TERRAFORM)" output -json ssh_commands | \
	  python3 -c 'import json,sys; [print(f"{k}: {v}") for k,v in json.load(sys.stdin).items()]'

# ------------------------------------------------------------------------------
# Stopping is not destroying. A stopped instance keeps its boot volume, its
# ORACLE_HOMEs, the database and the guaranteed restore point, and costs only
# block storage instead of 8 OCPUs. Use it to park a lab overnight; use
# cpu-lab-destroy when the work is finished and the evidence has been fetched.
# Public IP and private IP survive a stop, but a Bastion session does not.
.PHONY: cpu-lab-stop
cpu-lab-stop: guard-oci guard-terraform ## Stop the lab instance(s) without deleting anything
	$(Q)profile="$$(grep -oE '^export TF_VAR_oci_config_profile="[^"]+"' "$(CPU_ENV_FILE)" 2>/dev/null | cut -d'"' -f2)"; \
	  profile="$${profile:-DEFAULT}"; \
	  ids="$$(cd "$(CPU_ENV_DIR)" && "$(TERRAFORM)" output -json db_instance_ids 2>/dev/null \
	    | python3 -c 'import json,sys; print(" ".join(json.load(sys.stdin).values()))' 2>/dev/null || true)"; \
	  if [[ -z "$$ids" && -f "$(CPU_ENV_DIR)/terraform.tfstate" ]]; then \
	    ids="$$(python3 -c "import json; d=json.load(open('$(CPU_ENV_DIR)/terraform.tfstate')); print(' '.join(i['attributes']['id'] for r in d['resources'] if r['type']=='oci_core_instance' for i in r['instances']))")"; \
	  fi; \
	  [[ -n "$$ids" ]] || { echo "❌ No instance found in the state"; exit 1; }; \
	  for id in $$ids; do \
	    echo "Stopping $$id"; \
	    "$(OCI)" --profile "$$profile" compute instance action --action SOFTSTOP \
	      --instance-id "$$id" --wait-for-state STOPPED \
	      --query 'data."lifecycle-state"' --raw-output; \
	  done
	@echo "✅ Lab stopped - nothing deleted. Start again with: make cpu-lab-start"

.PHONY: cpu-lab-start
cpu-lab-start: guard-oci guard-terraform ## Start the stopped lab instance(s)
	$(Q)profile="$$(grep -oE '^export TF_VAR_oci_config_profile="[^"]+"' "$(CPU_ENV_FILE)" 2>/dev/null | cut -d'"' -f2)"; \
	  profile="$${profile:-DEFAULT}"; \
	  ids="$$(cd "$(CPU_ENV_DIR)" && "$(TERRAFORM)" output -json db_instance_ids 2>/dev/null \
	    | python3 -c 'import json,sys; print(" ".join(json.load(sys.stdin).values()))' 2>/dev/null || true)"; \
	  if [[ -z "$$ids" && -f "$(CPU_ENV_DIR)/terraform.tfstate" ]]; then \
	    ids="$$(python3 -c "import json; d=json.load(open('$(CPU_ENV_DIR)/terraform.tfstate')); print(' '.join(i['attributes']['id'] for r in d['resources'] if r['type']=='oci_core_instance' for i in r['instances']))")"; \
	  fi; \
	  [[ -n "$$ids" ]] || { echo "❌ No instance found in the state"; exit 1; }; \
	  for id in $$ids; do \
	    echo "Starting $$id"; \
	    "$(OCI)" --profile "$$profile" compute instance action --action START \
	      --instance-id "$$id" --wait-for-state RUNNING \
	      --query 'data."lifecycle-state"' --raw-output; \
	  done
	@echo "✅ Lab started - a Bastion session does not survive a stop:"
	@echo "   make cpu-lab-bastion-session && make cpu-lab-bastion-tunnel"

.PHONY: cpu-lab-destroy
cpu-lab-destroy: guard-terraform ## Tear down the lab (asks for confirmation, YES=1 to skip)
	@if [[ "$(YES)" != "1" ]]; then \
	  echo -e "$(COLOR_YELLOW)This destroys the whole $(CPU_ENV) stack.$(COLOR_RESET)"; \
	  read -r -p "Type 'destroy' to confirm: " answer; \
	  [[ "$$answer" == "destroy" ]] || { echo "Aborted."; exit 1; }; \
	fi
	$(Q)cd "$(CPU_ENV_DIR)" && \
	  set -a; [[ -f .env ]] && . ./.env; set +a; \
	  "$(TERRAFORM)" destroy -input=false -auto-approve
	@echo "✅ $(CPU_ENV) destroyed"

.PHONY: cpu-lab-cycle
cpu-lab-cycle: ## Full cycle: apply -> install -> patch -> verify (leaves the lab running)
	@echo "🚀 Starting the full CPU patch cycle..."
	@$(MAKE) --no-print-directory cpu-lab-apply
	@$(MAKE) --no-print-directory cpu-lab-install
	@$(MAKE) --no-print-directory cpu-lab-patch
	@$(MAKE) --no-print-directory cpu-lab-verify
	@echo "🎉 Cycle complete. Tear down with: make cpu-lab-destroy"

# ==============================================================================
# Base image pre-authenticated request
# ==============================================================================
# AutoUpgrade cannot download the Oracle 19c base image, so it is staged from OCI
# Object Storage. These targets mint, list, and revoke the pre-authenticated
# request that serves it.
#
# A PAR URL is a bearer credential - anyone holding it can read the object. The
# default lifetime is deliberately short so it stays inside tenancy monitoring
# thresholds; override with PAR_DAYS=<n>.

define drop_base_image_url
grep -v '^export TF_VAR_db_base_image_url=' "$(CPU_ENV_FILE)" > "$(CPU_ENV_FILE).new" 2>/dev/null || true; \
mv -f "$(CPU_ENV_FILE).new" "$(CPU_ENV_FILE)"
endef

PAR_BUCKET := orarepo
PAR_OBJECT := LINUX.X64_193000_db_home.zip
PAR_NAME   := cpu-lab-base-image-19c
PAR_DAYS   ?= 7

# Upper bounds for every PAR this Makefile mints (RA-oci-labs-019): a typo such
# as PAR_DAYS=70 must fail, not mint a bearer credential for ten weeks. A PAR URL
# never goes into an argv either - curl reads it as config from stdin (-K -).
PAR_DAYS_MAX       := 7
GOLD_PAR_HOURS_MAX := 6

.PHONY: guard-par-lifetime
guard-par-lifetime:
	@[[ "$(PAR_DAYS)" =~ ^[0-9]+$$ ]] && (( $(PAR_DAYS) >= 1 && $(PAR_DAYS) <= $(PAR_DAYS_MAX) )) || \
	  { echo "❌ PAR_DAYS=$(PAR_DAYS) - must be a whole number from 1 to $(PAR_DAYS_MAX)" >&2; exit 1; }
	@[[ "$(GOLD_PAR_HOURS)" =~ ^[0-9]+$$ ]] && (( $(GOLD_PAR_HOURS) >= 1 && $(GOLD_PAR_HOURS) <= $(GOLD_PAR_HOURS_MAX) )) || \
	  { echo "❌ GOLD_PAR_HOURS=$(GOLD_PAR_HOURS) - must be a whole number from 1 to $(GOLD_PAR_HOURS_MAX)" >&2; exit 1; }

.PHONY: cpu-lab-par
cpu-lab-par: guard-oci guard-terraform guard-par-lifetime ## Mint a short-lived PAR for the 19c base image and write it to .env (PAR_DAYS=7)
	$(Q)profile="$$(grep -oE '^export TF_VAR_oci_config_profile="[^"]+"' "$(CPU_ENV_FILE)" 2>/dev/null | cut -d'"' -f2)"; \
	  profile="$${profile:-DEFAULT}"; \
	  expires="$$(python3 -c 'import datetime,sys; print((datetime.datetime.now(datetime.timezone.utc)+datetime.timedelta(days=int(sys.argv[1]))).strftime("%Y-%m-%dT%H:%M:%S.000Z"))' "$(PAR_DAYS)")"; \
	  echo -e "$(COLOR_BOLD)Minting a pre-authenticated request$(COLOR_RESET)"; \
	  echo "  profile : $$profile"; \
	  echo "  bucket  : $(PAR_BUCKET)"; \
	  echo "  object  : $(PAR_OBJECT)"; \
	  echo "  access  : ObjectRead (single object, no bucket listing)"; \
	  echo "  expires : $$expires  ($(PAR_DAYS) days)"; \
	  uri="$$("$(OCI)" --profile "$$profile" os preauth-request create \
	      --bucket-name "$(PAR_BUCKET)" \
	      --name "$(PAR_NAME)" \
	      --object-name "$(PAR_OBJECT)" \
	      --access-type ObjectRead \
	      --time-expires "$$expires" \
	      --query 'data."full-path"' --raw-output)"; \
	  [[ -n "$$uri" ]] || { echo "❌ PAR creation returned no URI"; exit 1; }; \
	  head="$$(printf 'url = "%s"\n' "$$uri" | curl -K - -sI --max-time 30 -w 'http_code=%{http_code}\n' | tr -d '\r')"; \
	  code="$$(awk -F= '/^http_code=/{print $$2}' <<<"$$head")"; \
	  size="$$(awk 'tolower($$1)=="content-length:"{print $$2}' <<<"$$head")"; \
	  if [[ "$$code" != "200" ]]; then echo "❌ PAR does not serve the object (HTTP $$code)"; exit 1; fi; \
	  echo "  verified: HTTP $$code, content-length $$size"; \
	  touch "$(CPU_ENV_FILE)"; \
	  $(drop_base_image_url); \
	  printf 'export TF_VAR_db_base_image_url="%s"\n' "$$uri" >> "$(CPU_ENV_FILE)"; \
	  echo "  written : $(CPU_ENV_FILE) (git-ignored; token not echoed)"; \
	  echo "$$uri" | sed 's#/p/[^/]*/#/p/<token>/#'
	@echo "✅ PAR ready - next: make cpu-lab-step TAG=download"

.PHONY: cpu-lab-par-list
cpu-lab-par-list: guard-oci ## List existing PARs on the base image bucket
	$(Q)profile="$$(grep -oE '^export TF_VAR_oci_config_profile="[^"]+"' "$(CPU_ENV_FILE)" 2>/dev/null | cut -d'"' -f2)"; \
	  profile="$${profile:-DEFAULT}"; \
	  "$(OCI)" --profile "$$profile" os preauth-request list --bucket-name "$(PAR_BUCKET)" \
	    --query 'data[].{name:name,object:"object-name",access:"access-type",expires:"time-expires"}' \
	    --output table

.PHONY: cpu-lab-par-revoke
cpu-lab-par-revoke: guard-oci ## Revoke the base-image and patch PARs on the bucket and clear their local copies
	$(Q)profile="$$(grep -oE '^export TF_VAR_oci_config_profile="[^"]+"' "$(CPU_ENV_FILE)" 2>/dev/null | cut -d'"' -f2)"; \
	  profile="$${profile:-DEFAULT}"; \
	  for name in $(PAR_NAME) $(PATCH_PAR_NAME) $(REPO_PAR_NAME); do \
	    ids="$$("$(OCI)" --profile "$$profile" os preauth-request list --bucket-name "$(PAR_BUCKET)" \
	        --query "data[?name=='$$name'].id" --raw-output | tr -d '[]", ' | grep . || true)"; \
	    if [[ -z "$$ids" ]]; then echo "No PAR named $$name found."; continue; fi; \
	    for id in $$ids; do \
	      echo "Revoking $$name $$id"; \
	      "$(OCI)" --profile "$$profile" os preauth-request delete --bucket-name "$(PAR_BUCKET)" --par-id "$$id" --force; \
	    done; \
	  done; \
	  $(drop_base_image_url); \
	  rm -f "$(PATCH_PAR_FILE)" "$(REPO_PAR_FILE)"
	@echo "✅ PAR(s) revoked; $(CPU_ENV_FILE) entry, $(PATCH_PAR_FILE) and $(REPO_PAR_FILE) removed"

# Fallback patch source for the target RU (MOS on the host stays the default).
# cpu-patch-tests downloads the patch set and uploads it below PATCH_PREFIX in
# the same bucket (make upload OCI_OBJECT_PREFIX=...). This read PAR covers that
# prefix only; the host lists and pulls the objects itself. The URL lands in a
# 0600 file the make targets pass on in their vars file - no Terraform apply.
PATCH_PAR_NAME := cpu-lab-patches
PATCH_PAR_FILE := $(CPU_ENV_DIR)/.patch-par
PATCH_PREFIX   ?=

.PHONY: cpu-lab-patch-par
cpu-lab-patch-par: guard-oci guard-par-lifetime ## Mint a read PAR on PATCH_PREFIX in the orarepo bucket for the target RU (PAR_DAYS=7)
	@[[ -n "$(PATCH_PREFIX)" ]] || { echo "❌ PATCH_PREFIX is required, e.g. PATCH_PREFIX=patches/2026-10/"; exit 1; }
	@[[ "$(PATCH_PREFIX)" == */ ]] || echo "⚠️  PATCH_PREFIX does not end with / - it matches every object name starting with '$(PATCH_PREFIX)'"
	$(Q)profile="$$(grep -oE '^export TF_VAR_oci_config_profile="[^"]+"' "$(CPU_ENV_FILE)" 2>/dev/null | cut -d'"' -f2)"; \
	  profile="$${profile:-DEFAULT}"; \
	  expires="$$(python3 -c 'import datetime,sys; print((datetime.datetime.now(datetime.timezone.utc)+datetime.timedelta(days=int(sys.argv[1]))).strftime("%Y-%m-%dT%H:%M:%S.000Z"))' "$(PAR_DAYS)")"; \
	  echo -e "$(COLOR_BOLD)Minting a pre-authenticated request for the patch set$(COLOR_RESET)"; \
	  echo "  profile : $$profile"; \
	  echo "  bucket  : $(PAR_BUCKET)"; \
	  echo "  prefix  : $(PATCH_PREFIX)"; \
	  echo "  access  : AnyObjectRead + ListObjects, this prefix only"; \
	  echo "  expires : $$expires  ($(PAR_DAYS) days)"; \
	  uri="$$("$(OCI)" --profile "$$profile" os preauth-request create \
	      --bucket-name "$(PAR_BUCKET)" \
	      --name "$(PATCH_PAR_NAME)" \
	      --object-name "$(PATCH_PREFIX)" \
	      --access-type AnyObjectRead \
	      --bucket-listing-action ListObjects \
	      --time-expires "$$expires" \
	      --query 'data."full-path"' --raw-output)"; \
	  [[ -n "$$uri" ]] || { echo "❌ PAR creation returned no URI"; exit 1; }; \
	  list="$$(printf 'url = "%s?fields=name,size"\n' "$$uri" | curl -K - -fsS --max-time 30)" || { echo "❌ PAR does not list the prefix"; exit 1; }; \
	  echo "$$list" | python3 -c 'import json,sys; o=[x for x in json.load(sys.stdin).get("objects",[]) if not x["name"].endswith("/")]; print("  objects : %d, %.1f GB" % (len(o), sum(x.get("size",0) for x in o)/1e9)); [print("    " + x["name"]) for x in o]'; \
	  ( umask 077; printf '%s\n' "$$uri" > "$(PATCH_PAR_FILE)" ); \
	  echo "  written : $(PATCH_PAR_FILE) (git-ignored, 0600; token not echoed)"
	@echo "✅ Patch PAR ready - cpu-lab-patch now stages the target RU from it (zero objects fails the run)"

# ------------------------------------------------------------------------------
# Software repository PAR - installers and patches by name from the flat bucket
# ------------------------------------------------------------------------------
# orarepo has no folders, so a prefix PAR does not fit. This one reads any object
# of the bucket by name but cannot LIST it: whoever holds the URL still has to
# know the file names, and the 590-odd objects stay out of sight. The roles name
# every file they fetch (wls_versions in the WLS inventory group_vars).
REPO_PAR_NAME := cpu-lab-repo
REPO_PAR_FILE := $(CPU_ENV_DIR)/.repo-par

.PHONY: cpu-lab-repo-par
cpu-lab-repo-par: guard-oci guard-par-lifetime ## Mint a read-by-name PAR on the whole orarepo bucket, no listing (PAR_DAYS=7, REPO_CHECK=<file> to probe)
	$(Q)profile="$$(grep -oE '^export TF_VAR_oci_config_profile="[^"]+"' "$(CPU_ENV_FILE)" 2>/dev/null | cut -d'"' -f2)"; \
	  [[ -n "$$profile" ]] || { echo "❌ No TF_VAR_oci_config_profile in $(CPU_ENV_FILE) - refusing to fall back to DEFAULT (wrong tenancy)"; exit 1; }; \
	  expires="$$(python3 -c 'import datetime,sys; print((datetime.datetime.now(datetime.timezone.utc)+datetime.timedelta(days=int(sys.argv[1]))).strftime("%Y-%m-%dT%H:%M:%S.000Z"))' "$(PAR_DAYS)")"; \
	  echo -e "$(COLOR_BOLD)Minting a read-by-name PAR on the software repository$(COLOR_RESET)"; \
	  echo "  profile : $$profile"; \
	  echo "  bucket  : $(PAR_BUCKET)"; \
	  echo "  access  : AnyObjectRead, no listing"; \
	  echo "  expires : $$expires  ($(PAR_DAYS) days)"; \
	  uri="$$("$(OCI)" --profile "$$profile" os preauth-request create \
	      --bucket-name "$(PAR_BUCKET)" \
	      --name "$(REPO_PAR_NAME)" \
	      --access-type AnyObjectRead \
	      --time-expires "$$expires" \
	      --query 'data."full-path"' --raw-output)"; \
	  [[ -n "$$uri" ]] || { echo "❌ PAR creation returned no URI"; exit 1; }; \
	  if [[ -n "$(REPO_CHECK)" ]]; then \
	    printf 'url = "%s%s"\n' "$$uri" "$(REPO_CHECK)" | curl -K - -fsSI --max-time 30 >/dev/null \
	      && echo "  probe   : $(REPO_CHECK) readable" \
	      || { echo "❌ $(REPO_CHECK) not readable through the PAR"; exit 1; }; \
	  fi; \
	  ( umask 077; printf '%s\n' "$$uri" > "$(REPO_PAR_FILE)" ); \
	  echo "  written : $(REPO_PAR_FILE) (git-ignored, 0600; token not echoed)"
	@echo "✅ Repository PAR ready - the WLS role fetches every file it names through it"

# ==============================================================================
# Gold images
# ==============================================================================
# A self-made gold image is the only gold-image route that works for 19c - the
# Oracle Update Advisor answers HTTP 500 for target_version=19 (see the runbook).
# The artifact is built during a create_home run on the lab host and pushed from
# there: it is several GB and the host is in the same region as the bucket.
#
# Naming scheme, decided 2026-08-21:
#   goldimage-db-<version>-<platform>-<edition>-<date>.zip
#   goldimage-db-<version>-<platform>-<edition>-<date>.patchset.json
# Underscores inside the version because AutoUpgrade rejects dots in
# CREATE_GOLD_IMAGE. The manifest carries the resolved patch set and the
# artifact checksum, so the image describes itself a quarter later.

GOLD_PAR_NAME  := cpu-lab-goldimage-write
GOLD_PAR_HOURS ?= 2

.PHONY: cpu-lab-goldimage-push
# The write PAR reaches ansible through a 0600 vars file, not the argv, and a
# trap revokes it on every exit - Ctrl-C and a failed playbook included
# (RA-oci-labs-015/019).
cpu-lab-goldimage-push: guard-oci guard-ansible guard-cpu-env guard-par-lifetime ## Push the gold image built on the lab host into the orarepo bucket
	$(Q)profile="$$(grep -oE '^export TF_VAR_oci_config_profile="[^"]+"' "$(CPU_ENV_FILE)" 2>/dev/null | cut -d'"' -f2)"; \
	  profile="$${profile:-DEFAULT}"; \
	  revoke() { \
	    rm -f "$${vars_file:-}"; \
	    echo "Revoking the write PAR"; \
	    ids="$$("$(OCI)" --profile "$$profile" os preauth-request list --bucket-name "$(PAR_BUCKET)" \
	        --query 'data[?name==`$(GOLD_PAR_NAME)`].id' --raw-output | tr -d '[]", ' | grep . || true)"; \
	    for id in $$ids; do \
	      "$(OCI)" --profile "$$profile" os preauth-request delete --bucket-name "$(PAR_BUCKET)" --par-id "$$id" --force; \
	    done; \
	  }; \
	  trap revoke EXIT; trap 'exit 130' INT TERM; \
	  expires="$$(python3 -c 'import datetime; print((datetime.datetime.now(datetime.UTC) + datetime.timedelta(hours=$(GOLD_PAR_HOURS))).strftime("%Y-%m-%dT%H:%M:%S.000Z"))')"; \
	  echo "Minting a write PAR on $(PAR_BUCKET), valid $(GOLD_PAR_HOURS)h (expires $$expires)"; \
	  uri="$$("$(OCI)" --profile "$$profile" os preauth-request create \
	      --bucket-name "$(PAR_BUCKET)" --name "$(GOLD_PAR_NAME)" \
	      --access-type AnyObjectWrite --time-expires "$$expires" \
	      --query 'data."full-path"' --raw-output)"; \
	  [[ -n "$$uri" ]] || { echo "❌ PAR creation returned no URI"; exit 1; }; \
	  echo "  PAR     : $$(echo "$$uri" | sed 's#/p/[^/]*/#/p/<token>/#')"; \
	  vars_file="$$(umask 077; mktemp "$${TMPDIR:-/tmp}/goldimage-par.XXXXXX")"; \
	  printf 'db19_gold_image_par: "%s"\n' "$$uri" > "$$vars_file"; \
	  cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" -i "$(CPU_INVENTORY)" "$(CPU_PLAYBOOK)" \
	    --tags goldimage_push -e @"$$vars_file" $(ANSIBLE_EXTRA)
	@echo "✅ Gold image and manifest pushed - list with: make cpu-lab-goldimage-list"

.PHONY: cpu-lab-goldimage-list
cpu-lab-goldimage-list: guard-oci ## List the gold images in the orarepo bucket
	$(Q)profile="$$(grep -oE '^export TF_VAR_oci_config_profile="[^"]+"' "$(CPU_ENV_FILE)" 2>/dev/null | cut -d'"' -f2)"; \
	  profile="$${profile:-DEFAULT}"; \
	  "$(OCI)" --profile "$$profile" os object list --bucket-name "$(PAR_BUCKET)" \
	    --prefix goldimage-db- \
	    --query 'data[].{name:name,size:size,modified:"time-modified"}' --output table

.PHONY: cpu-lab-rollback
cpu-lab-rollback: $(BASTION_DEP) guard-ansible guard-cpu-env ## Roll the database back to the pre-patch restore point and the old home
	@echo "⚠️  Rollback flashes the database back to the Guaranteed Restore Point"
	@echo "    taken before the patch and restarts it from the base home."
	@if [[ "$(YES)" != "1" ]]; then \
	  read -r -p "    Continue? [y/N] " a; [[ "$$a" == "y" ]] || { echo "aborted"; exit 1; }; \
	fi
	$(Q)$(CPU_LAB_WLS_SECRETS) \
	  cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" -i "$(CPU_INVENTORY)" "$(CPU_PLAYBOOK)" \
	  --tags rollback $${vars_file:+-e @"$$vars_file"} $(ANSIBLE_EXTRA)
	@echo "✅ Rollback done - the lab runs from the base home again"

# ==============================================================================
# oradba.automation collection lab test
# ==============================================================================
# Runs the oradba-ansible collection against the real CPUDB database of the
# cpu-patch-test lab - the switch and rollback roles of v0.2.0 have only seen
# molecule stubs so far. Same host, same tunnel, same secrets as the lab role;
# the collection installs into its own tree (odb_autoupgrade engine under
# ORACLE_BASE/local, homes as product/<RU>.0.0), so it does not disturb the
# lab role's /opt/autoupgrade and product/<RU>/dbhome_1 homes.
# Runbook: docs/runbook-oradba-automation-lab.md

COLL_VERSION  ?= 0.2.1
COLL_SHA256   ?= b179012dd53ac2c5dec09a60cde6cf0d7af2e664d3c03c85f8742ee52ed0bd81
COLL_TARBALL  := oradba-automation-$(COLL_VERSION).tar.gz
COLL_URL      := https://github.com/oehrlis/oradba-ansible/releases/download/v$(COLL_VERSION)/$(COLL_TARBALL)
COLL_DIST_DIR := $(ANSIBLE_DIR)/collections/.dist
COLL_PLAYBOOK := playbooks/lab-oradba-automation.yml
# Second inventory source: only the collection variables, see its header.
COLL_INVENTORY_VARS := inventories/cpu-patch-test
COLL_INVENTORY_ARGS := -i "$(CPU_INVENTORY)" -i "$(COLL_INVENTORY_VARS)"
# dg = lab standby of CPUDB on the same host (files/lab-dg-standby.sh), only on request
# evidence = read-only runtime data of the engine after a deploy (odb_autoupgrade issue 20, item 7)
COLL_STEPS    := setup download home apply verify dg evidence
# Profiles come from the sibling cpu-patch-tests checkout (read-only). Exported
# so the group_vars lookup resolves the same path for playbook and ad-hoc runs.
CPU_PATCH_TESTS_DIR ?= $(abspath $(CURDIR)/../cpu-patch-tests)
export CPU_PATCH_TESTS_DIR

.PHONY: cpu-lab-coll-install
cpu-lab-coll-install: guard-ansible ## Install oradba.automation COLL_VERSION into ansible/collections (sha256-pinned)
	$(Q)mkdir -p "$(COLL_DIST_DIR)" && cd "$(COLL_DIST_DIR)" && \
	  { curl -fsSLo "$(COLL_TARBALL)" "$(COLL_URL)" || { echo "❌ download failed: $(COLL_URL)"; exit 1; }; } && \
	  { echo "$(COLL_SHA256)  $(COLL_TARBALL)" | shasum -a 256 -c - || \
	    { echo "❌ $(COLL_TARBALL) does not match COLL_SHA256 - not installed"; rm -f "$(COLL_TARBALL)"; exit 1; }; }
	$(Q)cd "$(ANSIBLE_DIR)" && ansible-galaxy collection install --force \
	  -p collections "collections/.dist/$(COLL_TARBALL)"
	@echo "✅ oradba.automation $(COLL_VERSION) in $(ANSIBLE_DIR)/collections"

.PHONY: cpu-lab-coll-check
cpu-lab-coll-check: guard-ansible guard-cpu-env ## Offline check of the collection test: syntax and resolved variables, no host contact
	$(Q)cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" $(COLL_INVENTORY_ARGS) \
	  "$(COLL_PLAYBOOK)" --syntax-check
	$(Q)cd "$(ANSIBLE_DIR)" && ansible $(COLL_INVENTORY_ARGS) cpu_patch_hosts \
	  -c local -m ansible.builtin.debug -e ansible_python_interpreter=python3 -a "msg={{ { \
	    'engine': odb_autoupgrade_install_version | default((lookup('ansible.builtin.file', \
	      'collections/ansible_collections/oradba/automation/roles/odb_autoupgrade_install/defaults/main.yml') \
	      | from_yaml).odb_autoupgrade_install_version), \
	    'profile': oradba_patch_profile, \
	    'profile_file': patch_download_profiles[0], \
	    'profile_file_exists': patch_download_profiles[0] is file, \
	    'databases': oradba_patch_databases, \
	    'dg': lab_coll_dg, \
	    'listeners': oracle_home_switch_listeners } }}"

.PHONY: cpu-lab-coll
cpu-lab-coll: $(BASTION_DEP) guard-ansible guard-cpu-env ## Run one collection step: make cpu-lab-coll STEP=setup|download|home|apply|verify|dg|evidence
	@[[ " $(COLL_STEPS) " == *" $(STEP) "* ]] || \
	  { echo "❌ STEP must be one of: $(COLL_STEPS)"; exit 1; }
	$(Q)if [[ "$(STEP)" == "setup" || "$(STEP)" == "download" || "$(STEP)" == "dg" ]]; then \
	    [[ -n "$(OP)" ]] || { echo "❌ STEP=$(STEP) needs the lab secrets (MOS keystore, SYS password) - 1Password CLI not found"; exit 1; }; \
	    $(cpu_lab_ansible_secrets); \
	    vars_arg=(-e @"$$vars_file"); \
	  else \
	    vars_arg=(); \
	  fi; \
	  cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" $(COLL_INVENTORY_ARGS) \
	    "$(COLL_PLAYBOOK)" --tags "$(STEP)" "$${vars_arg[@]}" $(ANSIBLE_EXTRA)

.PHONY: cpu-lab-coll-rollback
cpu-lab-coll-rollback: $(BASTION_DEP) guard-ansible guard-cpu-env ## Collection rollback: make cpu-lab-coll-rollback MODE=restore|home
	@[[ "$(MODE)" == "restore" || "$(MODE)" == "home" ]] || \
	  { echo "❌ MODE is required and has no default: MODE=restore (flashback) or MODE=home (keep data)"; exit 1; }
	@echo "⚠️  oradba.automation rollback, mode $(MODE), against CPUDB."
	@if [[ "$(YES)" != "1" ]]; then \
	  read -r -p "    Continue? [y/N] " a; [[ "$$a" == "y" ]] || { echo "aborted"; exit 1; }; \
	fi
	$(Q)cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" $(COLL_INVENTORY_ARGS) \
	  "$(COLL_PLAYBOOK)" --tags rollback -e oracle_home_rollback_mode="$(MODE)" $(ANSIBLE_EXTRA)

# ==============================================================================
# OCI Bastion sessions
# ==============================================================================
# Alternative to cpu-lab-allow-ip. A Bastion port-forwarding session is
# authorised by IAM, not by source IP, so switching from office WiFi to mobile
# stops mattering. Needs enable_bastion = true in the stack.
#
# Ansible then talks to a local forwarded port instead of the public IP:
#   make cpu-lab-bastion-tunnel
#   make cpu-lab-install ANSIBLE_EXTRA="-e ansible_host=127.0.0.1 -e ansible_port=$(BASTION_LOCAL_PORT)"

# IdentitiesOnly=yes is not optional. A Bastion session accepts exactly the key
# it was created with, and closes the connection after the first key that does
# not match. Without it ssh offers every identity in the agent first, the
# Bastion drops the connection, and the tunnel fails with "Permission denied
# (publickey)" even though -i names the correct key.

BASTION_LOCAL_PORT ?= $(or $(CPU_TUNNEL_PORT_$(CPU_ENV)),2222)
BASTION_SESSION_TTL ?= 10800
# A step starts on a session with at least this much life left. The tunnel probe
# alone passed on 2026-11-03 seconds before the session expired - the WLS step
# then died with "Connection refused" (and an earlier one hung with the servers
# stopped). Longest step: AutoUpgrade patch, ~40 min.
BASTION_RENEW_MARGIN ?= 3600

.PHONY: cpu-lab-bastion-session
cpu-lab-bastion-session: guard-oci guard-terraform ## Create a Bastion port-forwarding session and print the tunnel command
	$(Q)cd "$(CPU_ENV_DIR)" && \
	  set -a; [[ -f .env ]] && . ./.env; set +a; \
	  bid="$$("$(TERRAFORM)" output -raw bastion_id 2>/dev/null || true)"; \
	  if [[ -z "$$bid" || "$$bid" == "null" ]]; then \
	    echo "❌ No Bastion in this stack. Enable it first:"; \
	    echo "   echo 'enable_bastion = true' >> terraform.tfvars && make cpu-lab-apply"; \
	    exit 1; \
	  fi; \
	  ip="$$("$(TERRAFORM)" output -json db_private_ips | python3 -c 'import json,sys;print(list(json.load(sys.stdin).values())[0])')"; \
	  key="$$("$(TERRAFORM)" output -raw lab_private_key_path)"; \
	  profile="$${TF_VAR_oci_config_profile:-DEFAULT}"; \
	  echo "Bastion : $$bid"; \
	  echo "Target  : $$ip:22"; \
	  sid="$$("$(OCI)" --profile "$$profile" bastion session create-port-forwarding \
	      --bastion-id "$$bid" --target-private-ip "$$ip" --target-port 22 \
	      --ssh-public-key-file "$$key.pub" \
	      --session-ttl "$(BASTION_SESSION_TTL)" \
	      --display-name "cpu-lab-$$(date +%H%M%S)" \
	      --wait-for-state SUCCEEDED --query 'data.resources[0].identifier' --raw-output 2>/dev/null)"; \
	  [[ -n "$$sid" ]] || { echo "❌ Session creation failed"; exit 1; }; \
	  cmd="$$("$(OCI)" --profile "$$profile" bastion session get --session-id "$$sid" \
	      --query 'data."ssh-metadata".command' --raw-output)"; \
	  echo "Session : $$sid"; \
	  echo ""; \
	  echo "Tunnel command (localPort is substituted):"; \
	  echo "$$cmd" | sed -e "s#<privateKey>#$$key#g" -e "s#<localPort>#$(BASTION_LOCAL_PORT)#g"; \
	  echo "$$cmd" | sed -e "s#<privateKey>#$$key#g" -e "s#<localPort>#$(BASTION_LOCAL_PORT)#g" > .bastion-tunnel.cmd; \
	  echo ""; \
	  echo "Then: make cpu-lab-bastion-tunnel   (opens it in the background)"

# A listening local port is not proof of a usable tunnel. The Bastion drops a
# session without warning - one was DELETED three minutes into a three hour TTL
# on 2026-08-22 - and ssh keeps the local listener while the far end is gone, so
# nc succeeds and the next Ansible run dies with UNREACHABLE. Every check here
# therefore runs a real command on the host.
# A fresh session can be ACTIVE and still refuse the key for a few seconds
# ("Permission denied (publickey)", 2026-10-22), and ssh then exits at once. The
# tunnel loop therefore restarts a dead ssh within the same session instead of
# probing a tunnel that is already gone.
# The tunnel ssh runs under tools/bastion-tunnel-supervisor.sh for the whole run,
# not once. On 2026-11-19 the Bastion stopped answering mid-step on two hosts,
# the ssh exited as it should, and with nothing to start it again both runs hung
# for over two hours on a finished task. The supervisor restarts the ssh after
# 5 s, renews the session BASTION_SUPERVISOR_RENEW seconds before its TTL ends (a
# WLS install step ran past the three hours on 2026-11-19), and stops when
# BASTION_OWNER_PID is gone. Ansible bridges each gap with ssh retries
# (ansible.cfg [ssh_connection]). BASTION_TUNNEL_STOP ends the supervisor through
# its pid file, then any ssh left on the port.
BASTION_SUPERVISOR_RENEW ?= 900
BASTION_TUNNEL_STOP = if [[ -f .bastion-tunnel.pid ]]; then kill "$$(cat .bastion-tunnel.pid)" 2>/dev/null || true; \
  sleep 1; rm -f .bastion-tunnel.pid; fi; pkill -f "L $(BASTION_LOCAL_PORT):" 2>/dev/null || true;
BASTION_SSH_OPTS := -o StrictHostKeyChecking=no -o IdentitiesOnly=yes \
  -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ExitOnForwardFailure=yes

.PHONY: cpu-lab-tunnel-check
cpu-lab-tunnel-check: ## Probe the tunnel with a real command on the host (exit 1 if unusable)
	$(Q)cd "$(CPU_ENV_DIR)" && \
	  key="$$("$(TERRAFORM)" output -raw lab_private_key_path 2>/dev/null)"; \
	  ssh -i "$$key" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=8 \
	      -o StrictHostKeyChecking=no -p $(BASTION_LOCAL_PORT) opc@127.0.0.1 true 2>/dev/null

.PHONY: cpu-lab-bastion-tunnel
cpu-lab-bastion-tunnel: ## Open the Bastion tunnel, retrying and re-creating the session as needed
	$(Q)cd "$(CPU_ENV_DIR)" && \
	  key="$$("$(TERRAFORM)" output -raw lab_private_key_path 2>/dev/null)"; \
	  probe() { ssh -i "$$key" -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=8 \
	            -o StrictHostKeyChecking=no -p $(BASTION_LOCAL_PORT) opc@127.0.0.1 true 2>/dev/null; }; \
	  renew=0; \
	  if [[ -f .bastion-tunnel.cmd ]]; then \
	    age=$$(( $$(date +%s) - $$(stat -f %m .bastion-tunnel.cmd 2>/dev/null || stat -c %Y .bastion-tunnel.cmd) )); \
	    if [[ $$age -gt $$(( $(BASTION_SESSION_TTL) - $(BASTION_RENEW_MARGIN) )) ]]; then \
	      echo "Bastion session is $$((age / 60)) min old (TTL $$(( $(BASTION_SESSION_TTL) / 60 )) min) - renewing before the step"; \
	      renew=1; rm -f .bastion-tunnel.cmd; \
	    fi; \
	  fi; \
	  if [[ $$renew -eq 0 ]] && probe; then echo "✅ Tunnel already usable on 127.0.0.1:$(BASTION_LOCAL_PORT)"; exit 0; fi; \
	  $(BASTION_TUNNEL_STOP) \
	  for attempt in 1 2 3; do \
	    if [[ ! -f .bastion-tunnel.cmd ]] || [[ $$attempt -gt 1 ]]; then \
	      echo "Creating a Bastion session (attempt $$attempt)..."; \
	      $(MAKE) --no-print-directory -C "$(CURDIR)" cpu-lab-bastion-session >/dev/null 2>&1 || true; \
	    fi; \
	    pid=""; \
	    for i in $$(seq 1 15); do \
	      if [[ -z "$$pid" ]] || ! kill -0 "$$pid" 2>/dev/null; then \
	        nohup "$(CURDIR)/$(TOOLS_DIR)/bastion-tunnel-supervisor.sh" "$(CPU_ENV_DIR)" \
	          $(BASTION_SESSION_TTL) $(BASTION_SUPERVISOR_RENEW) -- \
	          $(MAKE) --no-print-directory -C "$(CURDIR)" cpu-lab-bastion-session CPU_ENV="$(CPU_ENV)" \
	          CPU_ENV_DIR="$(CPU_ENV_DIR)" BASTION_LOCAL_PORT=$(BASTION_LOCAL_PORT) \
	          BASTION_SESSION_TTL=$(BASTION_SESSION_TTL) >.bastion-tunnel.log 2>&1 & \
	        pid=$$!; \
	      fi; \
	      sleep 4; probe && break; \
	    done; \
	    if probe; then echo "✅ Tunnel up on 127.0.0.1:$(BASTION_LOCAL_PORT)"; exit 0; fi; \
	    echo "   attempt $$attempt failed: $$(tail -1 .bastion-tunnel.log 2>/dev/null)"; \
	    $(BASTION_TUNNEL_STOP) \
	  done; \
	  echo "❌ Tunnel did not come up - see $(CPU_ENV_DIR)/.bastion-tunnel.log"; exit 1
	@echo ""
	@echo "Use it with Ansible:"
	@echo "  make cpu-lab-install ANSIBLE_EXTRA=\"-e ansible_host=127.0.0.1 -e ansible_port=$(BASTION_LOCAL_PORT)\""

.PHONY: cpu-lab-bastion-tunnel-stop
cpu-lab-bastion-tunnel-stop: ## Stop the tunnel supervisor and its ssh for this CPU_ENV
	$(Q)cd "$(CPU_ENV_DIR)" && $(BASTION_TUNNEL_STOP) echo "Tunnel on 127.0.0.1:$(BASTION_LOCAL_PORT) stopped"

.PHONY: cpu-lab-bastion-list
cpu-lab-bastion-list: guard-oci guard-terraform ## List active Bastion sessions
	$(Q)cd "$(CPU_ENV_DIR)" && \
	  set -a; [[ -f .env ]] && . ./.env; set +a; \
	  bid="$$("$(TERRAFORM)" output -raw bastion_id 2>/dev/null || true)"; \
	  [[ -n "$$bid" && "$$bid" != "null" ]] || { echo "No Bastion in this stack."; exit 0; }; \
	  "$(OCI)" --profile "$${TF_VAR_oci_config_profile:-DEFAULT}" bastion session list \
	    --bastion-id "$$bid" --all \
	    --query 'data[?"lifecycle-state"==`ACTIVE`].{name:"display-name",state:"lifecycle-state",ttl:"session-ttl-in-seconds",created:"time-created"}' \
	    --output table

# ==============================================================================
# Progress and monitoring
# ==============================================================================
# create_home, create_db and patch each run for 30-60 minutes. These targets
# read progress straight off the host via tools/cpu-lab-progress.sh.
#
# The script runs with --become on purpose: the Oracle directories are not
# readable by opc, and without privileges du/find silently return nothing, which
# looks exactly like "nothing is happening" even while dbca sits at 36%.

INTERVAL ?= 30
PROGRESS_SCRIPT := $(TOOLS_DIR)/cpu-lab-progress.sh

# The two resources that carry the external SSH allow-list of the CPU lab.
SSH_ALLOW_TARGETS := \
  -target=module.oracle_db_host.module.host.oci_core_network_security_group_security_rule.ingress_ssh \
  -target=module.network.oci_core_security_list.public

.PHONY: cpu-lab-allow-ip
cpu-lab-allow-ip: guard-terraform ## Re-point the SSH allow-list at your current egress IP (NSG only)
	$(Q)ip="$$(curl -s -4 --max-time 15 https://ifconfig.me)"; \
	  [[ "$$ip" =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$$ ]] || { echo "❌ Could not determine an IPv4 egress address (got '$$ip')"; exit 1; }; \
	  echo "Current egress IPv4: $$ip"; \
	  cd "$(CPU_ENV_DIR)" && \
	  set -a; [[ -f .env ]] && . ./.env; set +a; \
	  current="$$(grep -oE '^allowed_ssh_cidrs = \[[^]]*\]' terraform.tfvars 2>/dev/null || true)"; \
	  if [[ "$$current" == *"$$ip/32"* ]]; then echo "Already allowed - nothing to do."; exit 0; fi; \
	  grep -v '^allowed_ssh_cidrs' terraform.tfvars > terraform.tfvars.new; \
	  printf 'allowed_ssh_cidrs = ["%s/32"]\n' "$$ip" >> terraform.tfvars.new; \
	  mv -f terraform.tfvars.new terraform.tfvars; \
	  echo "terraform.tfvars updated - applying the NSG rules only"; \
	  "$(TERRAFORM)" apply -input=false -auto-approve $(SSH_ALLOW_TARGETS) 2>&1 | tail -5
	@echo "✅ SSH allow-list updated - the instance was not touched"
	@echo "⚠️  The rule has no expiry - remove it when done: make cpu-lab-revoke-ip"

# Counterpart to cpu-lab-allow-ip (RA-oci-labs-019): an NSG rule cannot expire,
# so closing it is an explicit step. Empty list = Bastion only.
.PHONY: cpu-lab-revoke-ip
cpu-lab-revoke-ip: guard-terraform ## Remove every external SSH allow-list entry (NSG only, Bastion keeps working)
	$(Q)cd "$(CPU_ENV_DIR)" && \
	  set -a; [[ -f .env ]] && . ./.env; set +a; \
	  current="$$(grep -oE '^allowed_ssh_cidrs = \[[^]]*\]' terraform.tfvars 2>/dev/null || true)"; \
	  if [[ -z "$$current" || "$$current" == "allowed_ssh_cidrs = []" ]]; then echo "No external SSH entry - nothing to do."; exit 0; fi; \
	  echo "Removing: $$current"; \
	  grep -v '^allowed_ssh_cidrs' terraform.tfvars > terraform.tfvars.new; \
	  printf 'allowed_ssh_cidrs = []\n' >> terraform.tfvars.new; \
	  mv -f terraform.tfvars.new terraform.tfvars; \
	  "$(TERRAFORM)" apply -input=false -auto-approve $(SSH_ALLOW_TARGETS) 2>&1 | tail -5
	@echo "✅ External SSH closed - use make cpu-lab-bastion-tunnel"

.PHONY: cpu-lab-progress
# When the host is reached through a Bastion tunnel instead of its public IP,
# pass the override through, e.g.
#   make cpu-lab-progress ANSIBLE_EXTRA="-e ansible_host=127.0.0.1 -e ansible_port=2222"
cpu-lab-progress: $(BASTION_DEP) guard-ansible guard-cpu-env ## Snapshot of the running step on the lab host
	$(Q)cd "$(ANSIBLE_DIR)" && ANSIBLE_HOST_KEY_CHECKING=False ansible \
	  -i "$(CPU_INVENTORY)" cpu_patch_hosts \
	  -m script -a "../$(PROGRESS_SCRIPT)" --become $(ANSIBLE_EXTRA) 2>&1 \
	  | python3 -c 'import sys,re,json;t=sys.stdin.read();m=re.search(r"\"stdout_lines\": (\[.*?\n    \])",t,re.S);print("\n".join(json.loads(m.group(1))) if m else t.strip())'

.PHONY: cpu-lab-watch
cpu-lab-watch: ## Poll cpu-lab-progress every INTERVAL seconds (default 30, Ctrl-C to stop)
	@echo "Polling every $(INTERVAL)s - Ctrl-C to stop"
	$(Q)while true; do \
	  $(MAKE) --no-print-directory cpu-lab-progress ANSIBLE_EXTRA="$(ANSIBLE_EXTRA)" || true; \
	  sleep $(INTERVAL); \
	done

.PHONY: cpu-lab-logs
cpu-lab-logs: guard-terraform ## Print the log locations on the lab host
	@echo "AutoUpgrade global_log_dir : /u00/app/oracle/cfgtoollogs/autoupgrade"
	@echo "  Oracle Updater service   : .../cfgtoollogs/patch/auto/aru/ous.log"
	@echo "  generated configs        : /u00/app/oracle/etc/autoupgrade"
	@echo "  MOS keystore             : /u00/app/oracle/etc/autoupgrade/keystore"
	@echo "dbca                       : /u00/app/oracle/cfgtoollogs/dbca/<SID>"
	@echo "staged media               : /opt/stage"
	@$(MAKE) --no-print-directory cpu-lab-ssh

# ==============================================================================
# LRN6087 Data Safe demo (terraform/envs/datasafe-demo)
# ==============================================================================
# One OL8 host: Oracle Database 19c EE (CDB19) and Oracle AI Database 26ai EE
# (CDB26) installed natively, Data Safe connector managed with OraDBA,
# odb_datasafe. The host has no public IP - every Ansible run and every demo
# script goes through the Bastion tunnel opened by dsdemo-tunnel. Runbook:
# docs/datasafe-demo.md. Secrets: SYS and keystore password from terraform
# output, MOS credentials via op read of $(OP_MOS_USER) / $(OP_MOS_PASS), Data
# Safe secret via op read of $DSDEMO_OP_DS_SECRET, media PARs from the env .env.

DSDEMO_ENV_DIR := $(TF_DIR)/envs/datasafe-demo
DSDEMO_ENV_FILE := $(DSDEMO_ENV_DIR)/.env
DSDEMO_PLAN_FILE := tfplan
DSDEMO_INVENTORY := inventories/generated/datasafe-demo/hosts.yml
DSDEMO_PLAYBOOK := playbooks/lab-datasafe-demo.yml
DSDEMO_DEMO_DIR := demos/datasafe-lrn6087
DSDEMO_LOCAL_PORT ?= 2222
DSDEMO_ANSIBLE_TUNNEL := -e ansible_host=127.0.0.1 -e ansible_port=$(DSDEMO_LOCAL_PORT)

.PHONY: guard-dsdemo-env
guard-dsdemo-env:
	@[[ -f "$(DSDEMO_ENV_FILE)" ]] || \
	  { echo "❌ $(DSDEMO_ENV_FILE) missing - copy it from .env.example"; exit 1; }

# Same pattern as cpu_lab_ansible_secrets: 0600 JSON file, values via the
# environment, never on an argv. The PAR URLs are bearer credentials as well.
define dsdemo_ansible_secrets
umask 077; \
set -a; . "$(DSDEMO_ENV_FILE)"; set +a; \
[[ -n "$${DSDEMO_OP_DS_SECRET:-}" ]] || { echo "❌ DSDEMO_OP_DS_SECRET not set in $(DSDEMO_ENV_FILE)"; exit 1; }; \
ds_secret="$$("$(OP)" read "$$DSDEMO_OP_DS_SECRET")" || { echo "❌ op read failed - run: eval \$$(op signin)"; exit 1; }; \
mos_user="$$("$(OP)" read '$(OP_MOS_USER)')" || { echo "❌ op read failed - run: eval \$$(op signin)"; exit 1; }; \
mos_pass="$$("$(OP)" read '$(OP_MOS_PASS)')" || { echo "❌ op read failed - run: eval \$$(op signin)"; exit 1; }; \
sys_pass="$$(cd "$(DSDEMO_ENV_DIR)" && "$(TERRAFORM)" output -raw db_sys_password)" || { echo "❌ no db_sys_password - run make dsdemo-apply"; exit 1; }; \
ks_pass="$$(cd "$(DSDEMO_ENV_DIR)" && "$(TERRAFORM)" output -raw autoupgrade_keystore_password)" || { echo "❌ no autoupgrade_keystore_password - run make dsdemo-apply"; exit 1; }; \
[[ -n "$${DSDEMO_DB19_BASE_IMAGE_URL:-}" ]] || echo "⚠️  DSDEMO_DB19_BASE_IMAGE_URL not set - the 19c base image must already be in /opt/stage (make dsdemo-par)"; \
vars_file="$$(mktemp "$${TMPDIR:-/tmp}/dsdemo-vars.XXXXXX")"; \
trap 'rm -f "$$vars_file"' EXIT INT TERM; \
DS_SECRET="$$ds_secret" SYS_PASS="$$sys_pass" MOS_USER="$$mos_user" MOS_PASS="$$mos_pass" KS_PASS="$$ks_pass" \
  DB19_URL="$${DSDEMO_DB19_BASE_IMAGE_URL:-}" DB26_URL="$${DSDEMO_DB26_HOME_ZIP_URL:-}" \
  python3 -c 'import json, os, sys; json.dump({"oradb_ds_secret": os.environ["DS_SECRET"], "oradb_sys_password": os.environ["SYS_PASS"], "mos_username": os.environ["MOS_USER"], "mos_password": os.environ["MOS_PASS"], "db19_autoupgrade_keystore_password": os.environ["KS_PASS"], "oradb19_base_image_url": os.environ["DB19_URL"], "oradb26_home_zip_url": os.environ["DB26_URL"]}, open(sys.argv[1], "w"))' "$$vars_file"
endef

.PHONY: dsdemo-plan
dsdemo-plan: guard-terraform guard-dsdemo-env ## Plan the Data Safe demo stack (no changes)
	$(Q)cd "$(DSDEMO_ENV_DIR)" && set -a && . ./.env && set +a && \
	  "$(TERRAFORM)" init -input=false >/dev/null && \
	  "$(TERRAFORM)" plan -input=false -out="$(DSDEMO_PLAN_FILE)"

.PHONY: dsdemo-apply
dsdemo-apply: guard-terraform guard-dsdemo-env ## Apply the saved Data Safe demo plan
	@[[ -f "$(DSDEMO_ENV_DIR)/$(DSDEMO_PLAN_FILE)" ]] || \
	  { echo "❌ No saved plan - run 'make dsdemo-plan' first"; exit 1; }
	$(Q)cd "$(DSDEMO_ENV_DIR)" && set -a && . ./.env && set +a && \
	  "$(TERRAFORM)" apply -input=false "$(DSDEMO_PLAN_FILE)" && rm -f "$(DSDEMO_PLAN_FILE)"

.PHONY: dsdemo-tunnel
dsdemo-tunnel: guard-oci guard-terraform guard-dsdemo-env ## Open the Bastion tunnel to the demo host (127.0.0.1:2222)
	$(Q)"$(DSDEMO_DEMO_DIR)/tunnel.sh" --port "$(DSDEMO_LOCAL_PORT)"

.PHONY: dsdemo-install
dsdemo-install: guard-ansible guard-op guard-terraform guard-dsdemo-env ## Install 19c + 26ai EE, CDBs/PDBs, OraDBA, DS accounts, connector
	$(Q)$(dsdemo_ansible_secrets); \
	  cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" -i "$(DSDEMO_INVENTORY)" "$(DSDEMO_PLAYBOOK)" \
	    --tags install -e @"$$vars_file" $(DSDEMO_ANSIBLE_TUNNEL) $(ANSIBLE_EXTRA)

.PHONY: dsdemo-step
dsdemo-step: guard-ansible guard-op guard-terraform guard-dsdemo-env ## Run one tag: make dsdemo-step TAG=home26
	@[[ -n "$(TAG)" ]] || { echo "❌ TAG is required, e.g. make dsdemo-step TAG=verify (storage prereq oradba homes home19 home26 databases odb_datasafe ds_prereqs connector verify)"; exit 1; }
	$(Q)$(dsdemo_ansible_secrets); \
	  cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" -i "$(DSDEMO_INVENTORY)" "$(DSDEMO_PLAYBOOK)" \
	    --tags "$(TAG)" -e @"$$vars_file" $(DSDEMO_ANSIBLE_TUNNEL) $(ANSIBLE_EXTRA)

.PHONY: dsdemo-verify
dsdemo-verify: guard-ansible guard-dsdemo-env ## Read-only check of the demo host
	$(Q)cd "$(ANSIBLE_DIR)" && "$(ANSIBLE)" -i "$(DSDEMO_INVENTORY)" "$(DSDEMO_PLAYBOOK)" \
	  --tags verify $(DSDEMO_ANSIBLE_TUNNEL) $(ANSIBLE_EXTRA)

# ------------------------------------------------------------------------------
# Start/stop schedule profile
# ------------------------------------------------------------------------------
# Rewrites schedule_profile in terraform.tfvars and plans; dsdemo-apply then
# switches the two Resource Scheduler schedules. cest until 2026-10-24, cet from
# 2026-10-25, pdt for the Las Vegas week (see docs/datasafe-demo.md).
.PHONY: dsdemo-schedule
dsdemo-schedule: guard-terraform guard-dsdemo-env ## Set the start/stop profile and plan: make dsdemo-schedule PROFILE=pdt
	@[[ "$(PROFILE)" =~ ^(cest|cet|pdt|off)$$ ]] || { echo "❌ PROFILE must be cest, cet, pdt or off"; exit 1; }
	$(Q)cd "$(DSDEMO_ENV_DIR)" && touch terraform.tfvars && \
	  grep -v '^schedule_profile' terraform.tfvars > terraform.tfvars.new; \
	  printf 'schedule_profile = "%s"\n' "$(PROFILE)" >> terraform.tfvars.new; \
	  mv -f terraform.tfvars.new terraform.tfvars; \
	  echo "schedule_profile = $(PROFILE) written to terraform.tfvars"
	@$(MAKE) --no-print-directory dsdemo-plan
	@echo "Review the plan, then: make dsdemo-apply"

# ------------------------------------------------------------------------------
# Media pre-authenticated requests
# ------------------------------------------------------------------------------
# The 19c base image cannot come from MOS (see the cpu-lab PAR section). The
# demo reads it from the same kind of bucket through a short-lived ObjectRead
# PAR on one object. DB26_ZIP=1 adds a PAR for the 26ai image zip, needed only
# for db26_install_method = "zip". The profile is DSDEMO_PAR_PROFILE - the
# tenancy that owns the bucket, not necessarily the demo tenancy. The URL lands
# in the git-ignored .env and from there in the 0600 Ansible vars file.
DSDEMO_PAR_NAME := dsdemo-media
DSDEMO_PAR_DAYS ?= 3

define dsdemo_mint_par
obj="$(1)"; var="$(2)"; \
expires="$$(python3 -c 'import datetime,sys; print((datetime.datetime.now(datetime.timezone.utc)+datetime.timedelta(days=int(sys.argv[1]))).strftime("%Y-%m-%dT%H:%M:%S.000Z"))' "$(DSDEMO_PAR_DAYS)")"; \
echo "Minting ObjectRead PAR for $$obj in $$bucket (profile $$profile, expires $$expires)"; \
uri="$$("$(OCI)" --profile "$$profile" os preauth-request create --bucket-name "$$bucket" --name "$(DSDEMO_PAR_NAME)" --object-name "$$obj" --access-type ObjectRead --time-expires "$$expires" --query 'data."full-path"' --raw-output)"; \
[[ -n "$$uri" ]] || { echo "❌ PAR creation returned no URI"; exit 1; }; \
code="$$(curl -sI -o /dev/null -w '%{http_code}' --max-time 30 "$$uri")"; \
[[ "$$code" == "200" ]] || { echo "❌ PAR does not serve $$obj (HTTP $$code)"; exit 1; }; \
grep -v "^export $$var=" "$(DSDEMO_ENV_FILE)" > "$(DSDEMO_ENV_FILE).new" || true; \
printf 'export %s="%s"\n' "$$var" "$$uri" >> "$(DSDEMO_ENV_FILE).new"; \
mv -f "$(DSDEMO_ENV_FILE).new" "$(DSDEMO_ENV_FILE)"; chmod 600 "$(DSDEMO_ENV_FILE)"; \
echo "  verified HTTP $$code, written $$var to $(DSDEMO_ENV_FILE) (token not echoed)"
endef

.PHONY: dsdemo-par
dsdemo-par: guard-oci guard-dsdemo-env ## Mint media PARs into .env (19c base image; DB26_ZIP=1 adds the 26ai zip)
	$(Q)set -a; . "$(DSDEMO_ENV_FILE)"; set +a; \
	  profile="$${DSDEMO_PAR_PROFILE:-DEFAULT}"; bucket="$${DSDEMO_PAR_BUCKET:-$(PAR_BUCKET)}"; \
	  $(call dsdemo_mint_par,$(PAR_OBJECT),DSDEMO_DB19_BASE_IMAGE_URL); \
	  if [[ "$(DB26_ZIP)" == "1" ]]; then \
	    $(call dsdemo_mint_par,$${DSDEMO_DB26_ZIP_OBJECT:-LINUX.X64_2326100_db_home.zip},DSDEMO_DB26_HOME_ZIP_URL); \
	  fi
	@echo "✅ PAR(s) ready - revoke after the install with: make dsdemo-par-revoke"

.PHONY: dsdemo-par-revoke
dsdemo-par-revoke: guard-oci guard-dsdemo-env ## Revoke the media PARs and remove them from .env
	$(Q)set -a; . "$(DSDEMO_ENV_FILE)"; set +a; \
	  profile="$${DSDEMO_PAR_PROFILE:-DEFAULT}"; bucket="$${DSDEMO_PAR_BUCKET:-$(PAR_BUCKET)}"; \
	  ids="$$("$(OCI)" --profile "$$profile" os preauth-request list --bucket-name "$$bucket" \
	      --query 'data[?name==`$(DSDEMO_PAR_NAME)`].id' --raw-output | tr -d '[]", ' | grep . || true)"; \
	  [[ -n "$$ids" ]] || echo "No PAR named $(DSDEMO_PAR_NAME) in $$bucket."; \
	  for id in $$ids; do \
	    echo "Revoking $$id"; \
	    "$(OCI)" --profile "$$profile" os preauth-request delete --bucket-name "$$bucket" --par-id "$$id" --force; \
	  done; \
	  grep -vE '^export DSDEMO_DB(19_BASE_IMAGE|26_HOME_ZIP)_URL=' "$(DSDEMO_ENV_FILE)" > "$(DSDEMO_ENV_FILE).new" || true; \
	  mv -f "$(DSDEMO_ENV_FILE).new" "$(DSDEMO_ENV_FILE)"; chmod 600 "$(DSDEMO_ENV_FILE)"
	@echo "✅ Media PARs revoked and removed from $(DSDEMO_ENV_FILE)"

# Stop is not destroy: boot volume, data volume, homes, CDBs and connector
# survive and only block storage is billed. oradba-services and the connector
# unit start everything again on boot. The Bastion session does not survive.
.PHONY: dsdemo-stop
dsdemo-stop: guard-oci guard-terraform guard-dsdemo-env ## Stop the demo host (cost), nothing is deleted
	$(Q)set -a; . "$(DSDEMO_ENV_FILE)"; set +a; \
	  id="$$(cd "$(DSDEMO_ENV_DIR)" && "$(TERRAFORM)" output -raw db_instance_id)"; \
	  "$(OCI)" --profile "$${TF_VAR_oci_config_profile:-DEFAULT}" compute instance action --action SOFTSTOP \
	    --instance-id "$$id" --wait-for-state STOPPED --query 'data."lifecycle-state"' --raw-output
	@echo "✅ Demo host stopped - start again with: make dsdemo-start"

.PHONY: dsdemo-start
dsdemo-start: guard-oci guard-terraform guard-dsdemo-env ## Start the demo host (CDBs via oradba-services, connector via systemd)
	$(Q)set -a; . "$(DSDEMO_ENV_FILE)"; set +a; \
	  id="$$(cd "$(DSDEMO_ENV_DIR)" && "$(TERRAFORM)" output -raw db_instance_id)"; \
	  "$(OCI)" --profile "$${TF_VAR_oci_config_profile:-DEFAULT}" compute instance action --action START \
	    --instance-id "$$id" --wait-for-state RUNNING --query 'data."lifecycle-state"' --raw-output
	@echo "✅ Demo host started - open the tunnel again: make dsdemo-tunnel"

.PHONY: dsdemo-destroy
dsdemo-destroy: guard-terraform guard-dsdemo-env ## Tear down the demo stack (asks for confirmation, YES=1 to skip)
	@if [[ "$(YES)" != "1" ]]; then \
	  echo -e "$(COLOR_YELLOW)This destroys the whole datasafe-demo stack. Deregister the Data Safe targets and the connector first (docs/datasafe-demo.md).$(COLOR_RESET)"; \
	  read -r -p "Type 'destroy' to confirm: " answer; \
	  [[ "$$answer" == "destroy" ]] || { echo "Aborted."; exit 1; }; \
	fi
	$(Q)cd "$(DSDEMO_ENV_DIR)" && set -a && . ./.env && set +a && \
	  "$(TERRAFORM)" destroy -input=false -auto-approve
	@echo "✅ datasafe-demo destroyed"

# ==============================================================================
# Cleanup
# ==============================================================================

.PHONY: clean
clean: ## Remove Terraform plan files and local caches (keeps state)
	@find "$(TF_DIR)" -type f -name "tfplan" -delete 2>/dev/null || true
	@find . -type f -name "*.tmp" -not -path "./.git/*" -delete 2>/dev/null || true
	@find . -type d -name "__pycache__" -not -path "./.git/*" -exec rm -rf {} + 2>/dev/null || true
	@echo "✅ Clean complete"

.PHONY: clean-terraform
clean-terraform: ## Remove .terraform dirs and lock files (state untouched)
	@find "$(TF_DIR)" -type d -name ".terraform" -exec rm -rf {} + 2>/dev/null || true
	@find "$(TF_DIR)" -type f -name ".terraform.lock.hcl" -delete 2>/dev/null || true
	@echo "✅ Terraform caches removed - re-run 'make cpu-lab-init'"

# ==============================================================================
# Version Management
# ==============================================================================

.PHONY: version
version: ## Show current version from VERSION file
	@echo "$(VERSION)"

.PHONY: version-bump-patch
version-bump-patch: ## Bump patch (0.0.X) -> commit
	@current="$$(cat VERSION)"; \
	major="$${current%%.*}"; rest="$${current#*.}"; \
	minor="$${rest%%.*}"; patch="$${rest#*.}"; \
	new_version="$$major.$$minor.$$((patch + 1))"; \
	echo "$$new_version" > VERSION; \
	$(GIT) add VERSION; \
	$(GIT) commit -m "chore: bump version to v$$new_version"; \
	echo "✅ Bumped and committed: $$current -> v$$new_version"; \
	echo "   Next: make tag"

.PHONY: version-bump-minor
version-bump-minor: ## Bump minor (0.X.0) -> commit
	@current="$$(cat VERSION)"; \
	major="$${current%%.*}"; rest="$${current#*.}"; \
	minor="$${rest%%.*}"; \
	new_version="$$major.$$((minor + 1)).0"; \
	echo "$$new_version" > VERSION; \
	$(GIT) add VERSION; \
	$(GIT) commit -m "chore: bump version to v$$new_version"; \
	echo "✅ Bumped and committed: $$current -> v$$new_version"; \
	echo "   Next: make tag"

.PHONY: version-bump-major
version-bump-major: ## Bump major (X.0.0) -> commit
	@current="$$(cat VERSION)"; \
	major="$${current%%.*}"; \
	new_version="$$((major + 1)).0.0"; \
	echo "$$new_version" > VERSION; \
	$(GIT) add VERSION; \
	$(GIT) commit -m "chore: bump version to v$$new_version"; \
	echo "✅ Bumped and committed: $$current -> v$$new_version"; \
	echo "   Next: make tag"

# ==============================================================================
# Release Management
# ==============================================================================

.PHONY: tag
tag: ## Create git tag from VERSION (guards: clean tree + VERSION committed)
	@if [[ -z "$(GIT)" ]]; then echo "Error: git not found in PATH"; exit 1; fi; \
	version="$$(cat VERSION)"; \
	tag="v$$version"; \
	if ! $(GIT) diff --quiet HEAD 2>/dev/null; then \
		echo "❌ Working tree is dirty - commit all changes before tagging:"; \
		$(GIT) status -sb; \
		exit 1; \
	fi; \
	committed="$$($(GIT) show HEAD:VERSION 2>/dev/null | tr -d '[:space:]')"; \
	if [[ "$$committed" != "$$version" ]]; then \
		echo "❌ VERSION ($$version) not yet committed (HEAD has: $$committed)"; \
		echo "   Run: git add VERSION CHANGELOG.md && git commit -m 'chore: bump version to v$$version'"; \
		exit 1; \
	fi; \
	if $(GIT) rev-parse "$$tag" >/dev/null 2>&1; then \
		echo "❌ Tag $$tag already exists"; \
		exit 1; \
	fi; \
	$(GIT) tag -a "$$tag" -m "Release $$tag"; \
	echo "✅ Created tag $$tag"; \
	echo ""; \
	echo "   Push manually:"; \
	echo "     git push origin main"; \
	echo "     git push origin $$tag"

.PHONY: release
release: ## Full patch release: bump patch -> commit -> tag
	@echo "🚀 Starting patch release..."
	@$(MAKE) --no-print-directory version-bump-patch
	@$(MAKE) --no-print-directory tag
	@version="$$(cat VERSION)"; \
	echo "🎉 Release v$$version complete!"; \
	echo ""; \
	echo "   Push manually:"; \
	echo "     git push origin main"; \
	echo "     git push origin v$$version"

# ==============================================================================
# Cost report
# ==============================================================================
# Read-only report on the credit-funded ACE tenancy: credits used in the ACE
# year, forecast, cost per month, top resources, compute and databases with
# their state. Output goes to stdout or ~/notes/costs/YYYY-MM.md, never into
# the repo - it carries tenancy data. Runbook: docs/runbook-cost-report.md
COST_REPORT := $(TOOLS_DIR)/oci_cost_report.sh

.PHONY: cost-report cost-report-notes
cost-report: guard-oci ## ACE credit report on stdout, read-only (COST_ARGS="--credits N --year-start MM-DD")
	$(Q)"$(COST_REPORT)" $(COST_ARGS)

cost-report-notes: guard-oci ## Write the ACE credit report to ~/notes/costs/YYYY-MM.md (COST_ARGS=--yes overwrites)
	$(Q)"$(COST_REPORT)" --notes $(COST_ARGS)

# ==============================================================================
# Info
# ==============================================================================

.PHONY: status
status: ## Show git status, version, and lab state
	@echo -e "$(COLOR_BOLD)Project status$(COLOR_RESET)"
	@echo "Version: $(VERSION)"
	@echo ""
	@echo -e "$(COLOR_BOLD)cpu-patch-test$(COLOR_RESET)"
	@if [[ -f "$(CPU_ENV_DIR)/terraform.tfstate" ]]; then \
	  echo "  state     : present"; \
	else \
	  echo "  state     : not deployed"; \
	fi
	@if [[ -f "$(CPU_INVENTORY_ABS)" ]]; then \
	  echo "  inventory : $(CPU_INVENTORY_ABS)"; \
	else \
	  echo "  inventory : not generated"; \
	fi
	@if [[ -f "$(CPU_ENV_FILE)" ]]; then \
	  echo "  .env      : present"; \
	else \
	  echo "  .env      : missing (copy from .env.example)"; \
	fi
	@if [[ -n "$(GIT)" ]]; then \
	  echo ""; \
	  $(GIT) status -sb; \
	fi

# --- EOF ----------------------------------------------------------------------
