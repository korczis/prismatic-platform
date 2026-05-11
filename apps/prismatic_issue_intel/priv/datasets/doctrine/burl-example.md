# Doctrine: BURL — Base URL Hygiene violation + remediation

> 🇨🇿 **Manažerské shrnutí**: Hardcoded localhost URL v produkčním kódu představuje porušení BURL pilíře. Remediation: load z `Application.get_env/3` + sentinel test.

**Pillar**: BURL (Base URL Hygiene)
**Severity**: medium
**Status**: violation + remediation
**Policy**: `.aiad/policies/burl-base-url-hygiene.policy.md`

---

## Violation

```elixir
# apps/prismatic_osint/lib/prismatic_osint/api_client.ex:12
def fetch_data do
  HTTPoison.get!("http://localhost:4000/api/v1/data")
end
```

## Evidence

* Pre-commit hook `38-burl-base-url-check` flags `http://localhost`
* Production deploys would 404 (no localhost:4000 in prod)
* No env-var fallback

## Remediation

```elixir
def fetch_data do
  base_url = Application.fetch_env!(:prismatic_osint, :api_base_url)
  HTTPoison.get!(base_url <> "/api/v1/data")
end
```

```elixir
# config/runtime.exs
config :prismatic_osint,
  api_base_url: System.fetch_env!("PRISMATIC_API_BASE_URL")
```

## Validation

```bash
bash .githooks/pre-commit.d/38-burl-base-url-check apps/prismatic_osint/lib/prismatic_osint/api_client.ex
mix test apps/prismatic_osint --only burl_sentinel
```

## Why this matters

Hardcoded `localhost`, `127.0.0.1`, `prismatic.dev`, or staging URLs in
production code paths cause silent production failures. BURL pillar
catches these at pre-commit.

## Severity rationale

* **medium**: not security-critical, but production-impacting
* **escalates to high** if found in: payment flows, authn callbacks, webhook receivers
