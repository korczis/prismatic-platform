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

  describe "env_value MIX_ENV-unset regression (runtime.exs env_value)" do
    # A bare `mix test`/`mix run` (no MIX_ENV OS env var exported — the
    # overwhelmingly common local/CI invocation) used to make this file's
    # `env_value` silently default to :prod via
    # `System.get_env("MIX_ENV", "prod")`, clobbering the correct
    # `config :prismatic, :env, :test` set moments earlier by config/test.exs.
    # That made every `if env != :test` supervision-tree gate (the Prompt
    # Library's cache GenServers, plus the legacy PromptQueue/PromptExecutor
    # workers) start during test runs, producing `{:already_started, pid}`
    # crashes the instant two test files both tried to start_supervised! the
    # same globally-named process.
    test "this test run itself resolved :prismatic, :env to :test, not :prod" do
      # Direct behavioral proof, not just a source-text pattern match: this
      # assertion only passes if runtime.exs's actual boot-time resolution
      # was correct for the exact invocation running this test right now.
      assert Application.get_env(:prismatic, :env) == :test
    end

    test "MIX_ENV-unset case falls back to Config.config_env(), not a hardcoded :prod default" do
      config_path = Path.join([__DIR__, "..", "..", "..", "..", "config", "runtime.exs"])
      content = File.read!(config_path)

      refute content =~ ~r/System\.get_env\("MIX_ENV",\s*"prod"\)/,
             "env_value must not default an unset MIX_ENV OS env var straight to \"prod\" " <>
               "(that silently overrides config/test.exs's :test setting during plain `mix test`)"

      assert content =~
               ~r/nil\s*->\s*\n\s*#.*\n(\s*#.*\n)*\s*try do\s*\n\s*Config\.config_env\(\)/,
             "env_value's case statement must fall back to Config.config_env() when MIX_ENV " <>
               "is unset, so `mix test`/`mix run` resolve correctly instead of defaulting to :prod"
    end

    # Regression test for a P1 finding from an AI code review of the fix
    # above: the neighboring `is_prod` computation wraps Config.config_env()
    # in try/rescue with "Default to prod for releases" (implying it CAN
    # raise in some release/boot contexts), but the first version of the
    # env_value nil-fallback called it unguarded — trading a silent env bug
    # for a hard boot crash in that same untested release context.
    test "the nil-MIX_ENV Config.config_env() call is guarded by try/rescue, not called unguarded" do
      config_path = Path.join([__DIR__, "..", "..", "..", "..", "config", "runtime.exs"])
      content = File.read!(config_path)

      # Isolate the env_value case statement's nil branch specifically (not
      # the separate is_prod computation above it, which already has its own
      # try/rescue and is covered implicitly by every other test in this file
      # still passing).
      [_, env_value_block] = String.split(content, "env_value =", parts: 2)

      assert env_value_block =~
               ~r/nil\s*->\s*\n(\s*#.*\n)*\s*try do\s*\n\s*Config\.config_env\(\)\s*\n\s*rescue\s*\n\s*_\s*->\s*:prod/,
             "the nil branch's Config.config_env() call must be wrapped in try/rescue " <>
               "(defaulting to :prod on rescue, matching is_prod's own pattern above it), " <>
               "not called unguarded where a raise would crash boot instead of degrading safely"
    end
  end
end
