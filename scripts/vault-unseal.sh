#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# Quick Vault unseal script

echo "Unsealing Vault..."

fly ssh console --app prismatic-vault --command "sh -c 'export VAULT_ADDR=http://127.0.0.1:8200 && vault operator unseal VNpCm4IsJT7QEfnLtprBH0s6DuOs2CVUZju/WG+mBdSi'" 2>&1 | grep -E "(Unseal Progress|Sealed)"

fly ssh console --app prismatic-vault --command "sh -c 'export VAULT_ADDR=http://127.0.0.1:8200 && vault operator unseal 22sVFl90rL04gz2Kf4+fHG9DiyBNUWag/TL3JjVCLJR/'" 2>&1 | grep -E "(Unseal Progress|Sealed)"

fly ssh console --app prismatic-vault --command "sh -c 'export VAULT_ADDR=http://127.0.0.1:8200 && vault operator unseal NHnnjTFos7QSc1/aBhWGywW8lB15pLaCr7XPsICOgJTl'" 2>&1 | grep -E "(Unseal Progress|Sealed)"

echo "Vault unsealed!"