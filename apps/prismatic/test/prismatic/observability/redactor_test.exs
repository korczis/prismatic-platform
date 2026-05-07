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

    test "does NOT redact long module names disguised as token-shape strings" do
      # Regression for the field bug 2026-05-07: PhoenixTelemetry was
      # setting `:live_view` metadata to a module name (e.g.
      # "PrismaticWeb.Admin.ObservabilityLogsLive", 39 chars, only
      # alphanumerics + dots). The bearer-token heuristic flagged it
      # as a token and the LiveView UI explorer rendered "[REDACTED]"
      # as the view label. Removed the value-shape heuristic; per-key
      # redaction only.
      module = "PrismaticWeb.Admin.ObservabilityLogsLive"
      out = Redactor.redact(%{live_view: module, view: module})
      assert out[:live_view] == module
      assert out[:view] == module
    end

    test "does NOT redact request_id values that happen to be base64ish" do
      # request_id from Plug.RequestId is base64-shaped, similar
      # length to a token. Must not be redacted.
      rid = "GK0jcfQ7HQGK0jck7shN1234"
      out = Redactor.redact(%{request_id: rid})
      assert out[:request_id] == rid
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
