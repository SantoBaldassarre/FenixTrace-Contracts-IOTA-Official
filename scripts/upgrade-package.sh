#!/bin/bash
# Upgrade the trace_shack Move package to the latest sources in
# OfficialContracts/IotaMove. The UpgradeCap below controls the
# original package ID 0x3f76...ec9b — keep it and .iota/ keystore in
# the local environment of the deployer.
#
# Prerequisites:
#   - iota CLI in PATH (or the local ./bin/iota via ./iota.sh wrapper)
#   - active keypair controlling the UpgradeCap
#
# After a successful upgrade, the original package ID stays the same and
# every new exported entry function (e.g. notarization::record,
# did_registry::register) becomes callable.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$REPO_ROOT"

UPGRADE_CAP="0xb93186146b12d66eaa2337b7a81979b70368417e0635d4568e04f7c3df4920c8"
GAS_BUDGET="${GAS_BUDGET:-1000000000}"
MOVE_PACKAGE="OfficialContracts/IotaMove"

# Prefer the local ./bin/iota wrapper if present, otherwise fall back to PATH.
if [ -x "./iota.sh" ]; then
  IOTA_CMD="./iota.sh"
else
  IOTA_CMD="iota"
fi

echo "--- FenixTrace package upgrade ---"
echo "UpgradeCap : $UPGRADE_CAP"
echo "Package dir: $MOVE_PACKAGE"
echo "Gas budget : $GAS_BUDGET"
echo "iota       : $IOTA_CMD"
echo

$IOTA_CMD client active-address
$IOTA_CMD client active-env

echo
read -rp "Proceed with upgrade on the active address/env? [y/N] " answer
case "$answer" in
  y|Y|yes|YES) ;;
  *) echo "Aborted."; exit 1 ;;
esac

$IOTA_CMD client upgrade \
  --upgrade-capability "$UPGRADE_CAP" \
  --gas-budget "$GAS_BUDGET" \
  "$MOVE_PACKAGE"

echo
echo "Upgrade submitted. Update DEPLOYMENT_REPORT.md / DEPLOY_INFO_TESTNET.md"
echo "and FenixTrace-IOTA/.env.* if any module target or object ID changed."
