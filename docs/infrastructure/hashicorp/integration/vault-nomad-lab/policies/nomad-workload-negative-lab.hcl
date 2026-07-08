# LAB ONLY. Negative-test policy: may read ONLY the benign test path.
# A job holding this policy MUST fail when its template asks for
# kv/data/prismatic/lab/prismatic_worker/* — that failure is the pass.

path "kv/data/prismatic/lab/negative_test/*" {
  capabilities = ["read"]
}

path "kv/metadata/prismatic/lab/negative_test/*" {
  capabilities = ["list", "read"]
}
