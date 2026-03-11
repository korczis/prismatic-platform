defmodule Prismatic.RuntimeConfigRegressionTest do
  @moduledoc """
  Regression tests for runtime.exs configuration.

  Validates that environment variable checks use is_nil/1 instead of
  Erlang's `not` operator, which crashes with badarg on binary strings.
  """
  use ExUnit.Case, async: true

  describe "not operator vs is_nil regression (runtime.exs lines 293, 309)" do
    test "Erlang not operator crashes on binary strings" do
      assert_raise ArgumentError, fn ->
        :erlang.not("some_string_value")
      end
    end

    test "Erlang not operator crashes on any non-boolean" do
      assert_raise ArgumentError, fn ->
        :erlang.not(nil)
      end
    end

    test "is_nil/1 correctly handles binary strings" do
      refute is_nil("some_string_value")
    end

    test "is_nil/1 correctly handles nil" do
      assert is_nil(nil)
    end

    test "runtime.exs uses is_nil for JWT_SECRET check" do
      config_path = Path.join([__DIR__, "..", "..", "..", "..", "config", "runtime.exs"])
      content = File.read!(config_path)

      # Must NOT use `not jwt_secret` (crashes on binary)
      refute content =~ ~r/if not jwt_secret do/,
             "runtime.exs must use is_nil(jwt_secret) instead of not jwt_secret"

      # Must use is_nil
      assert content =~ ~r/if is_nil\(jwt_secret\) do/,
             "runtime.exs must use is_nil(jwt_secret) for env var check"
    end

    test "runtime.exs uses is_nil for SECRET_KEY_BASE check" do
      config_path = Path.join([__DIR__, "..", "..", "..", "..", "config", "runtime.exs"])
      content = File.read!(config_path)

      refute content =~ ~r/if not secret_key_base do/,
             "runtime.exs must use is_nil(secret_key_base) instead of not secret_key_base"

      assert content =~ ~r/if is_nil\(secret_key_base\) do/,
             "runtime.exs must use is_nil(secret_key_base) for env var check"
    end
  end
end
