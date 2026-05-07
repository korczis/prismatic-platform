defmodule Prismatic.Observability.RedactorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Observability.Redactor

  describe "redact/1 — keyword list" do
    test "redacts canonical password key" do
      out = Redactor.redact(password: "mypass", user_id: 42)
      assert Keyword.get(out, :password) == "[REDACTED]"
      assert Keyword.get(out, :user_id) == 42
    end

    test "redacts pattern-matching keys" do
      out = Redactor.redact(my_secret: "x", user_token: "y", normal_field: "z")
      assert Keyword.get(out, :my_secret) == "[REDACTED]"
      assert Keyword.get(out, :user_token) == "[REDACTED]"
      assert Keyword.get(out, :normal_field) == "z"
    end
  end

  describe "redact/1 — map" do
    test "redacts nested maps" do
      out = Redactor.redact(%{user: %{password: "x", name: "Alice"}})
      assert get_in(out, [:user, :password]) == "[REDACTED]"
      assert get_in(out, [:user, :name]) == "Alice"
    end

    test "redacts bearer-token-shaped values" do
      token = String.duplicate("a", 64)
      out = Redactor.redact(%{some_field: token, name: "Alice"})
      assert out[:some_field] == "[REDACTED]"
      assert out[:name] == "Alice"
    end
  end

  describe "Defaults / Redactor parity" do
    test "every Defaults.redacted_keys/0 entry is also redacted by Redactor" do
      defaults = apply(Prismatic.Observability.Defaults, :redacted_keys, [])

      Enum.each(defaults, fn key ->
        assert Redactor.redacted_key?(key),
               "key #{inspect(key)} should be redacted by Redactor"
      end)
    end
  end
end
