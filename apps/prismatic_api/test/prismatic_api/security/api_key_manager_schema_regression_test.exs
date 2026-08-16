defmodule PrismaticApi.Security.ApiKeyManagerSchemaRegressionTest do
  @moduledoc """
  Regression coverage for the api_keys schema/migration gap and the
  default_rate_limits/1 atom-vs-string-key bug (#1931).

  `ApiKeyManagerSecurityTest` exercises the same GenServer through a much
  larger surface (timing, concurrency, cache races) and pre-dates both bugs
  fixed here, but none of that requires real concurrency or wall-clock
  timing to prove: `PrismaticApi.Security.ApiKeyManager.generate_key/1` and
  `validate_key/2` either round-trip through `Prismatic.Repo` against a
  correctly-shaped `api_keys` table or they don't. This file isolates that
  claim so it doesn't share fate with the larger suite's unrelated
  concurrency-harness flakiness (tracked separately, see commit message).

  Before this fix: every call below raised `Postgrex.Error` — undefined
  column `user_id` / `scopes` / `tier` / ... — because the `api_keys` table
  Ecto actually migrates (`apps/prismatic/priv/repo/migrations/`) had a
  completely different, unrelated shape (`customer_id`/`name`/`active`/
  `rate_limit_per_minute`/...) left over from a dead stub feature
  (`Prismatic.Auth.ApiKey`), while the migration matching this schema sat
  orphaned at the umbrella root where `Prismatic.Repo`'s `otp_app: :prismatic`
  ensures it is never loaded.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Repo
  alias PrismaticApi.Security.ApiKey
  alias PrismaticApi.Security.ApiKeyManager

  setup do
    # {:shared, self()} (not plain checkout) because ApiKeyManager is a
    # long-lived GenServer, not the test process — every Repo call it makes
    # needs to land in this test's transaction. No manual row cleanup is
    # needed: Sandbox.checkout/1 wraps the whole test in a transaction that
    # rolls back automatically on exit. An on_exit-based Repo.delete_all
    # here would run in ExUnit's separate on_exit runner process, which is
    # NOT the shared-mode owner (self() from this callback) and therefore
    # sees the connection as already relinquished — confirmed by making
    # that mistake first: "(EXIT) shutdown: owner ... exited".
    :ok = Ecto.Adapters.SQL.Sandbox.checkout(Repo)
    Ecto.Adapters.SQL.Sandbox.mode(Repo, {:shared, self()})

    :ok
  end

  describe "generate_key/1 against the reconciled api_keys schema" do
    test "persists successfully with the default (unspecified) rate_limits for every tier" do
      for tier <- [:free, :pro, :enterprise] do
        user_id = "schema_regression_#{tier}_#{System.unique_integer([:positive])}"

        assert {:ok, %{id: id, key: key}} =
                 ApiKeyManager.generate_key(%{
                   user_id: user_id,
                   scopes: ["read"],
                   tier: tier,
                   description: "schema regression test"
                 })

        assert is_binary(id)
        assert is_binary(key)

        # Prior to the default_rate_limits/1 fix, this record was never
        # created at all: PrismaticApi.Security.ApiKey.changeset/2's
        # validate_rate_limits/1 checks for the literal string keys
        # "requests_per_minute"/"requests_per_hour", but
        # default_rate_limits/1 built atom-keyed maps, so every default-path
        # call returned {:error, changeset} before ever reaching Repo.insert.
        record = Repo.get_by!(ApiKey, id: id)
        assert %{"requests_per_minute" => rpm, "requests_per_hour" => rph} = record.rate_limits
        assert is_integer(rpm) and rpm > 0
        assert is_integer(rph) and rph > 0
        assert record.user_id == user_id
      end
    end

    test "the persisted row round-trips through validate_key/2" do
      user_id = "schema_regression_roundtrip_#{System.unique_integer([:positive])}"

      assert {:ok, %{key: key}} =
               ApiKeyManager.generate_key(%{
                 user_id: user_id,
                 scopes: ["read", "write"],
                 tier: :pro,
                 description: "schema regression roundtrip"
               })

      assert {:ok, validated} = ApiKeyManager.validate_key(key)
      assert validated.scopes == ["read", "write"]
      assert validated.tier == :pro
    end

    test "explicit rate_limits with the required string keys still validate and persist" do
      user_id = "schema_regression_explicit_rl_#{System.unique_integer([:positive])}"

      assert {:ok, %{id: id}} =
               ApiKeyManager.generate_key(%{
                 user_id: user_id,
                 scopes: ["read"],
                 tier: :free,
                 rate_limits: %{"requests_per_minute" => 5, "requests_per_hour" => 50}
               })

      record = Repo.get_by!(ApiKey, id: id)
      assert record.rate_limits == %{"requests_per_minute" => 5, "requests_per_hour" => 50}
    end
  end

  describe "api_keys table shape (schema/migration reconciliation, #1931)" do
    test "the reconciled table has the columns PrismaticApi.Security.ApiKey.changeset/2 casts, not the dead customer_id shape" do
      {:ok, %{columns: columns}} =
        Repo.query("SELECT * FROM api_keys LIMIT 0")

      # Columns the live schema actually uses.
      for expected <- ~w(id key_hash user_id scopes tier description domain_restrictions
                          rate_limits created_at expires_at last_used_at revoked_at usage_count) do
        assert expected in columns,
               "api_keys is missing #{inspect(expected)} — the reconciliation migration " <>
                 "(20260816080000_reconcile_api_keys_table_schema.exs) did not apply"
      end

      # Columns from the dead customer_id-shaped table this migration replaced.
      # Their presence would mean the drop-and-recreate never ran.
      for stale <-
            ~w(customer_id name active rate_limit_per_minute rate_limit_per_hour request_count) do
        refute stale in columns,
               "api_keys still has the dead #{inspect(stale)} column — the old, incompatible " <>
                 "customer_id-shaped table was not replaced"
      end
    end
  end
end
