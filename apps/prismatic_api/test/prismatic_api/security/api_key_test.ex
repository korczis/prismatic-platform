defmodule PrismaticApi.Security.ApiKeyTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias PrismaticApi.Security.ApiKey

  @moduledoc """
  Comprehensive test suite for PrismaticApi.Security.ApiKey.

  Generated automatically to ensure 100% test coverage following NMND doctrine:
  - NO MERCY: Every function and edge case covered
  - NO DOUBTS: Clear test intentions and assertions
  - NO WAY BACK: Prevents regressions permanently
  """

  describe "changeset validation" do
    test "changeset with valid data succeeds" do
      valid_attrs = %{
        id: Ecto.UUID.generate(),
        key_hash: :crypto.hash(:sha256, "test_key") |> Base.encode64(),
        user_id: "user123",
        scopes: ["read", "write"],
        tier: "pro",
        description: "Test API key",
        domain_restrictions: ["api.example.com"],
        rate_limits: %{"requests_per_minute" => 100, "requests_per_hour" => 1000},
        created_at: DateTime.utc_now(),
        usage_count: 0
      }

      changeset = ApiKey.changeset(%ApiKey{}, valid_attrs)
      assert changeset.valid?, "Valid changeset should be valid: #{inspect(changeset.errors)}"
    end

    test "changeset requires id field" do
      attrs = %{
        key_hash: :crypto.hash(:sha256, "test_key") |> Base.encode64(),
        user_id: "user123",
        created_at: DateTime.utc_now()
      }

      changeset = ApiKey.changeset(%ApiKey{}, attrs)
      refute changeset.valid?
      assert {"can't be blank", [validation: :required]} in errors_on(changeset)[:id]
    end

    test "changeset requires key_hash field" do
      attrs = %{
        id: Ecto.UUID.generate(),
        user_id: "user123",
        created_at: DateTime.utc_now()
      }

      changeset = ApiKey.changeset(%ApiKey{}, attrs)
      refute changeset.valid?
      assert {"can't be blank", [validation: :required]} in errors_on(changeset)[:key_hash]
    end

    test "changeset requires user_id field" do
      attrs = %{
        id: Ecto.UUID.generate(),
        key_hash: :crypto.hash(:sha256, "test_key") |> Base.encode64(),
        created_at: DateTime.utc_now()
      }

      changeset = ApiKey.changeset(%ApiKey{}, attrs)
      refute changeset.valid?
      assert {"can't be blank", [validation: :required]} in errors_on(changeset)[:user_id]
    end

    test "changeset requires created_at field" do
      attrs = %{
        id: Ecto.UUID.generate(),
        key_hash: :crypto.hash(:sha256, "test_key") |> Base.encode64(),
        user_id: "user123"
      }

      changeset = ApiKey.changeset(%ApiKey{}, attrs)
      refute changeset.valid?
      assert {"can't be blank", [validation: :required]} in errors_on(changeset)[:created_at]
    end

    test "changeset validates key_hash minimum length" do
      attrs = %{
        id: Ecto.UUID.generate(),
        # Too short
        key_hash: "short",
        user_id: "user123",
        created_at: DateTime.utc_now()
      }

      changeset = ApiKey.changeset(%ApiKey{}, attrs)
      refute changeset.valid?
      assert {"should be at least %{count} character(s)", _} in errors_on(changeset)[:key_hash]
    end

    test "changeset validates key_hash maximum length" do
      attrs = %{
        id: Ecto.UUID.generate(),
        # Too long
        key_hash: String.duplicate("a", 101),
        user_id: "user123",
        created_at: DateTime.utc_now()
      }

      changeset = ApiKey.changeset(%ApiKey{}, attrs)
      refute changeset.valid?
      assert {"should be at most %{count} character(s)", _} in errors_on(changeset)[:key_hash]
    end

    test "changeset validates user_id length" do
      attrs = %{
        id: Ecto.UUID.generate(),
        key_hash: :crypto.hash(:sha256, "test_key") |> Base.encode64(),
        # Empty user_id
        user_id: "",
        created_at: DateTime.utc_now()
      }

      changeset = ApiKey.changeset(%ApiKey{}, attrs)
      refute changeset.valid?
    end

    test "changeset validates description length" do
      attrs = %{
        id: Ecto.UUID.generate(),
        key_hash: :crypto.hash(:sha256, "test_key") |> Base.encode64(),
        user_id: "user123",
        # Too long
        description: String.duplicate("a", 501),
        created_at: DateTime.utc_now()
      }

      changeset = ApiKey.changeset(%ApiKey{}, attrs)
      refute changeset.valid?
      assert {"should be at most %{count} character(s)", _} in errors_on(changeset)[:description]
    end

    test "changeset validates scopes contain only valid values" do
      attrs = %{
        id: Ecto.UUID.generate(),
        key_hash: :crypto.hash(:sha256, "test_key") |> Base.encode64(),
        user_id: "user123",
        scopes: ["read", "invalid_scope"],
        created_at: DateTime.utc_now()
      }

      changeset = ApiKey.changeset(%ApiKey{}, attrs)
      refute changeset.valid?

      assert {"contains invalid scopes. Valid: [\"read\", \"write\", \"admin\"]", _} in errors_on(
               changeset
             )[:scopes]
    end

    test "changeset validates tier is valid value" do
      attrs = %{
        id: Ecto.UUID.generate(),
        key_hash: :crypto.hash(:sha256, "test_key") |> Base.encode64(),
        user_id: "user123",
        tier: "invalid_tier",
        created_at: DateTime.utc_now()
      }

      changeset = ApiKey.changeset(%ApiKey{}, attrs)
      refute changeset.valid?

      assert {"must be one of: [\"free\", \"pro\", \"enterprise\"]", _} in errors_on(changeset)[
               :tier
             ]
    end

    test "changeset validates rate_limits structure" do
      attrs = %{
        id: Ecto.UUID.generate(),
        key_hash: :crypto.hash(:sha256, "test_key") |> Base.encode64(),
        user_id: "user123",
        # Missing required keys
        rate_limits: %{"invalid" => "structure"},
        created_at: DateTime.utc_now()
      }

      changeset = ApiKey.changeset(%ApiKey{}, attrs)
      refute changeset.valid?

      assert {"must contain requests_per_minute and requests_per_hour", _} in errors_on(changeset)[
               :rate_limits
             ]
    end

    test "changeset validates expires_at is in the future" do
      past_time = DateTime.add(DateTime.utc_now(), -3600, :second)

      attrs = %{
        id: Ecto.UUID.generate(),
        key_hash: :crypto.hash(:sha256, "test_key") |> Base.encode64(),
        user_id: "user123",
        created_at: DateTime.utc_now(),
        expires_at: past_time
      }

      changeset = ApiKey.changeset(%ApiKey{}, attrs)
      refute changeset.valid?
      assert {"must be in the future", _} in errors_on(changeset)[:expires_at]
    end
  end

  describe "usage_changeset" do
    test "usage_changeset with valid data succeeds" do
      api_key = %ApiKey{usage_count: 5}

      attrs = %{
        last_used_at: DateTime.utc_now(),
        usage_count: 6
      }

      changeset = ApiKey.usage_changeset(api_key, attrs)
      assert changeset.valid?
    end

    test "usage_changeset validates usage_count is non-negative" do
      api_key = %ApiKey{usage_count: 5}
      attrs = %{usage_count: -1}

      changeset = ApiKey.usage_changeset(api_key, attrs)
      refute changeset.valid?

      assert {"must be greater than or equal to %{number}", _} in errors_on(changeset)[
               :usage_count
             ]
    end

    test "usage_changeset allows zero usage_count" do
      api_key = %ApiKey{usage_count: 5}
      attrs = %{usage_count: 0}

      changeset = ApiKey.usage_changeset(api_key, attrs)
      assert changeset.valid?
    end
  end

  describe "revoke_changeset" do
    test "revoke_changeset sets revoked_at to current time" do
      api_key = %ApiKey{}
      changeset = ApiKey.revoke_changeset(api_key)

      assert changeset.valid?
      revoked_at = Ecto.Changeset.get_change(changeset, :revoked_at)
      assert %DateTime{} = revoked_at

      # Should be within last few seconds
      now = DateTime.utc_now()
      diff = DateTime.diff(now, revoked_at, :second)
      assert diff >= 0 and diff <= 2
    end

    test "revoke_changeset accepts custom revoked_at time" do
      api_key = %ApiKey{}
      custom_time = DateTime.utc_now() |> DateTime.add(-3600, :second)
      changeset = ApiKey.revoke_changeset(api_key, custom_time)

      assert changeset.valid?
      revoked_at = Ecto.Changeset.get_change(changeset, :revoked_at)
      assert revoked_at == custom_time
    end
  end

  describe "schema defaults" do
    test "schema sets default values correctly" do
      api_key = %ApiKey{}
      assert api_key.scopes == ["read"]
      assert api_key.tier == "free"
      assert api_key.usage_count == 0
    end
  end

  # Helper function to extract errors
  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end

  describe "module structure" do
    test "module is properly defined" do
      assert function_exported?(PrismaticApi.Security.ApiKey, :__info__, 1)
    end
  end
end
