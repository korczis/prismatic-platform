defmodule Prismatic.MCP.Tools.PlatformIntrospectionTestRunGuardTest do
  @moduledoc """
  Regression (#2111): PlatformIntrospection's `test_run` (also reached as Foundation's
  `test.run`) spawned `mix test` with no nested guard. A suite that called it again from
  inside the child forked another BEAM per level, the same fan-out #1994 stopped for
  `claude.test_check`. It now goes through `PrismaticCore.MCP.NestedMixTestGuard`.

  Every child excludes `:integration`, and ExUnit exits 0 when every selected test was
  excluded, so `passed` needs at least one executed test. Those cases run against a fake
  `mix` first on PATH, never a real `mix test`.

  `async: false` because the tests mutate the OS environment.
  """
  use ExUnit.Case, async: false

  alias Prismatic.MCP.Foundation
  alias Prismatic.MCP.Tools.PlatformIntrospection
  alias PrismaticCore.MCP.NestedMixTestGuard

  setup do
    env = NestedMixTestGuard.env_var()
    previous = System.get_env(env)

    on_exit(fn ->
      if previous, do: System.put_env(env, previous), else: System.delete_env(env)
    end)

    :ok
  end

  describe "inside a guarded child" do
    setup do
      System.put_env(NestedMixTestGuard.env_var(), "1")
      :ok
    end

    test "test_run refuses to spawn mix test inside a guarded child" do
      params = %{"path" => "test/prismatic/mcp/tools/platform_introspection_test.exs"}

      {elapsed_us, result} =
        :timer.tc(fn -> PlatformIntrospection.execute_tool("test_run", params) end)

      assert {:error, message} = result
      assert message =~ "test_run refused"
      assert message =~ NestedMixTestGuard.env_var()
      # A refusal is immediate; spawning `mix test` takes seconds at minimum.
      assert elapsed_us < 1_000_000
    end

    test "Foundation test.run delegates to the guarded path and refuses too" do
      assert {:error, message} = Foundation.test_run(%{"path" => "test/"})
      assert message =~ "test_run refused"
    end
  end

  describe "outside a guarded child" do
    setup do
      System.delete_env(NestedMixTestGuard.env_var())
      :ok
    end

    test "a run whose selected tests were all excluded is not a pass" do
      install_mix_shim("0 tests, 0 failures (2 excluded)")

      assert {:ok, result} =
               PlatformIntrospection.execute_tool("test_run", %{"path" => "test/x_test.exs"})

      assert result.exit_code == 0
      assert result.passed == false
      assert result.outcome == :no_tests_executed
      # The child was marked and excluded :integration.
      assert result.output =~ "SHIM_GUARD=1"
      assert result.output =~ "SHIM_ARGS=test test/x_test.exs --exclude integration"
    end

    test "positive control: a run that executed tests and exited 0 is a pass" do
      install_mix_shim("3 tests, 0 failures")

      assert {:ok, result} = Foundation.test_run(%{"path" => "test/x_test.exs"})
      assert result.passed == true
      assert result.outcome == :passed
    end
  end

  # Puts a fake `mix` first on PATH that echoes its argv and the guard variable, prints
  # `summary` and exits 0. Fails the test unless `mix` now resolves to the fake, so these
  # tests can never spawn a real `mix test`.
  defp install_mix_shim(summary) do
    dir = Path.join(System.tmp_dir!(), "mix-shim-#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)
    shim = Path.join(dir, "mix")

    File.write!(shim, """
    #!/bin/sh
    echo "SHIM_ARGS=$*"
    echo "SHIM_GUARD=${#{NestedMixTestGuard.env_var()}:-unset}"
    echo "#{summary}"
    exit 0
    """)

    File.chmod!(shim, 0o755)
    path = System.get_env("PATH")
    System.put_env("PATH", dir <> ":" <> path)

    on_exit(fn ->
      System.put_env("PATH", path)
      File.rm_rf!(dir)
    end)

    assert System.find_executable("mix") == shim, "the fake mix is not first on PATH"
    shim
  end
end
