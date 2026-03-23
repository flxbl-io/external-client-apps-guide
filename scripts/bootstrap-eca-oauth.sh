#!/bin/bash
###############################################################################
# bootstrap-eca-oauth.sh
#
# Post-deployment script for ECA source packages.
# Runs anonymous Apex to bootstrap OAuth settings via the Metadata API SOAP
# endpoint directly on the target org.
#
# This creates ExtlClntAppOauthSettings, ExtlClntAppGlobalOauthSettings, and
# ExtlClntAppConfigurablePolicies — fully automating OAuth enablement that
# would otherwise require manual Setup UI clicks.
#
# Environment variables (provided by sfp):
#   SFPOWERSCRIPTS_TARGET_ORG  - Target org alias or username
###############################################################################

set -euo pipefail

TARGET_ORG="${SFPOWERSCRIPTS_TARGET_ORG:-$1}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "==> Running ECA OAuth bootstrap on ${TARGET_ORG}..."

sf apex run \
    --file "${SCRIPT_DIR}/bootstrap-eca-oauth.apex" \
    --target-org "${TARGET_ORG}" 2>&1

echo "==> ECA OAuth bootstrap complete"
