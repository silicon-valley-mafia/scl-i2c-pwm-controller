#!/bin/bash
# run_local.sh -- run the same CP8D flow on a workstation (W0: RHEL 9 + podman, or any docker host)
# usage (from the repo root):  bash flow/run_local.sh [tag] ["stages"]
#   bash flow/run_local.sh l1
#   bash flow/run_local.sh l2 "route sta gds drc lvs"     # resume (needs runs/l2 from an earlier run)
# Outputs: runs/<tag>/{console.log,logs,reports,results}
# Do NOT source cadence.bash / sclenv in this shell: the scripts set PDK_ROOT to ./pdk themselves.
set -o pipefail
cd "$(dirname "$0")/.."
TAG=${1:-local}
STAGES=${2:-"synth fp pdn place cts route sta gds drc lvs frame"}
IMG=ghcr.io/the-openroad-project/openlane:ff5509f65b17bfa4068d5336495ab1718987ff69-amd64
ENG=$(command -v podman || command -v docker) || { echo "need podman or docker"; exit 1; }
mkdir -p runs/$TAG
VOL="$PWD:/work"; [[ $ENG == *podman ]] && VOL="$PWD:/work:Z"   # :Z = SELinux relabel on RHEL
USR="-u $(id -u):$(id -g)"; [[ $ENG == *podman ]] && USR="--userns=keep-id"
$ENG run --rm $USR -v "$VOL" -w /work -e STAGES="$STAGES" -e RUN_DIR=/work/runs/$TAG \
  ${EXTRA_ENV:+$(for kv in $EXTRA_ENV; do printf -- '-e %s ' "$kv"; done)} \
  $IMG bash flow/run_flow.sh 2>&1 | tee runs/$TAG/console.log
