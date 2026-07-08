# Example only. Review before production use. (05-policy-model.md)
# Client: backup job (approle, short TTL, non-renewable)
# Snapshot only. No kv/* access — backup never reads individual secrets.
# Snapshots MUST be encrypted at rest (threat model T9).

path "sys/storage/raft/snapshot" {
  capabilities = ["read"]
}
