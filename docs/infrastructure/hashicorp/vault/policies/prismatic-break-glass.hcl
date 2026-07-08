# Example only. Review before production use. (05-policy-model.md)
# Client: temporary token from `vault operator generate-root` ceremony ONLY.
# There is no standing break-glass token. Revoke immediately after use,
# write a post-incident record (09-incident-runbook.md).

path "*" {
  capabilities = ["create", "read", "update", "delete", "list", "sudo"]
}
