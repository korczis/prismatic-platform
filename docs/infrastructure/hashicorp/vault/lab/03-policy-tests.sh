#!/usr/bin/env bash
# Positive/negative capability matrix for the LAB policies.
# Exits non-zero if ANY expectation fails (a negative test that unexpectedly
# succeeds is a policy bug, not a success).
source "$(dirname "$0")/lib.sh"
lab_guard; lab_login

fail=0
expect() { # expect <ALLOW|DENY> <policy> <cmd...>
  local want="$1" policy="$2"; shift 2
  local t; t=$(vault token create -policy="$policy" -ttl=10m -field=token)
  if VAULT_TOKEN="$t" "$@" >/dev/null 2>&1; then got=ALLOW; else got=DENY; fi
  if [[ "$got" == "$want" ]]; then echo "PASS [$policy] $want: $*";
  else echo "FAIL [$policy] want=$want got=$got: $*"; fail=1; fi
}

# prismatic-web-lab: reads its tree + shared docs, nothing else, never writes
expect ALLOW prismatic-web-lab vault kv get kv/prismatic/lab/shared/phoenix
expect ALLOW prismatic-web-lab vault kv get kv/prismatic/lab/shared/search
expect ALLOW prismatic-web-lab vault kv get kv/prismatic/lab/prismatic_web/app
expect DENY  prismatic-web-lab vault kv put kv/prismatic/lab/shared/phoenix x=y
expect DENY  prismatic-web-lab vault kv get kv/prismatic/lab/osint/isds
expect DENY  prismatic-web-lab vault kv get kv/infra/lab/postgresql/url

# prismatic-crawler-lab: osint only
expect ALLOW prismatic-crawler-lab vault kv get kv/prismatic/lab/osint/isds
expect DENY  prismatic-crawler-lab vault kv get kv/prismatic/lab/shared/phoenix
expect DENY  prismatic-crawler-lab vault kv put kv/prismatic/lab/osint/isds x=y

# prismatic-worker-lab: llm + osint, not phoenix
expect ALLOW prismatic-worker-lab vault kv get kv/prismatic/lab/shared/llm
expect ALLOW prismatic-worker-lab vault kv get kv/prismatic/lab/osint/isds
expect DENY  prismatic-worker-lab vault kv get kv/prismatic/lab/shared/phoenix

# prismatic-api-lab: shared phoenix+llm, not osint
expect ALLOW prismatic-api-lab vault kv get kv/prismatic/lab/shared/phoenix
expect DENY  prismatic-api-lab vault kv get kv/prismatic/lab/osint/isds

# ci-deploy: only its own subtree (empty now -> metadata list denied elsewhere)
expect DENY  prismatic-ci-deploy vault kv get kv/prismatic/lab/shared/phoenix

# backup: no kv access at all (raft snapshot path not testable on inmem dev server)
expect DENY  prismatic-backup vault kv get kv/prismatic/lab/shared/phoenix

# break-glass: full access (lab check only)
# NB: write test uses a dedicated scratch path — `kv put` REPLACES the whole
# document (KV v2), so never point a write test at a seeded document.
expect ALLOW prismatic-break-glass vault kv get kv/prismatic/lab/osint/isds
expect ALLOW prismatic-break-glass vault kv put kv/prismatic/lab/scratch/write-test tmp=FAKE_tmp

exit $fail
