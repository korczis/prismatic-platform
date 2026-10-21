defmodule Prismatic.MCP.ClaudeClientTestCheckGuardTest do
  @moduledoc """
  Regression (2026-08-20): `claude.test_check` spawned `mix test`, whose suite
  contained tests that called `claude.test_check` again. Each level forked
  another BEAM; the pre-push gate reached 132 BEAMs and load 87 and never
  converged. The child now runs with `PRISMATIC_MCP_TEST_CHECK_NESTED=1`, and a
  nested call refuses instead of spawning.

  #2111: `claude.coverage_report` spawned `mix test --cover` with no guard at all.
  Both tools now go through `PrismaticCore.MCP.NestedMixTestGuard`.

  `async: false` because the tests mutate the OS environment.
  """
  use ExUnit.Case, async: false

  alias Prismatic.MCP.ClaudeClient

  setup do
    case GenServer.whereis(ClaudeClient) do
      nil -> {:ok, _pid} = start_supervised({ClaudeClient, name: ClaudeClient})
      _pid -> :ok
    end

    env = ClaudeClient.nested_guard_env()
    previous = System.get_env(env)
    System.put_env(env, "1")

    on_exit(fn ->
      if previous, do: System.put_env(env, previous), else: System.delete_env(env)
    end)

    :ok
  end

  test "refuses to spawn mix test when already inside a test_check child" do
    pattern = "test/prismatic/mcp/claude_client_test.exs"

    {elapsed_us, result} =
      :timer.tc(fn -> ClaudeClient.execute_tool("claude.test_check", %{"pattern" => pattern}) end)

    assert {:error, error} = result
    assert error["success"] == false
    assert error["error"]["code"] == "RECURSIVE_TEST_CHECK"
    assert error["error"]["details"][:pattern] == pattern
    # A refusal is immediate; spawning `mix test` takes seconds at minimum.
    assert elapsed_us < 1_000_000
  end

  test "refuses with the default pattern too" do
    assert {:error, error} = ClaudeClient.execute_tool("claude.test_check", %{})
    assert error["error"]["code"] == "RECURSIVE_TEST_CHECK"
    assert error["error"]["details"][:pattern] == "test/"
  end

  test "coverage_report refuses to spawn mix test --cover inside a guarded child" do
    {elapsed_us, result} =
      :timer.tc(fn -> ClaudeClient.execute_tool("claude.coverage_report", %{}) end)

    assert {:error, error} = result
    assert error["success"] == false
    assert error["error"]["code"] == "RECURSIVE_TEST_CHECK"
    assert error["error"]["details"][:guard] == ClaudeClient.nested_guard_env()
    # A refusal is immediate; `mix test --cover` takes seconds at minimum.
    assert elapsed_us < 1_000_000
  end

  test "guard is off in a normal session" do
    System.delete_env(ClaudeClient.nested_guard_env())
    refute ClaudeClient.nested_test_check?()
  end

  # #2111 review: every child excludes :integration, and ExUnit exits 0 when every selected
  # test was excluded, so exit status 0 alone is not a pass. These run against a fake `mix`
  # first on PATH, never a real `mix test`.
  describe "outside a guarded child" do
    setup do
      System.delete_env(ClaudeClient.nested_guard_env())
      :ok
    end

    test "test_check reports NO_TESTS_EXECUTED when every selected test was excluded" do
      install_mix_shim("0 tests, 0 failures (2 excluded)")

      assert {:error, error} =
               ClaudeClient.execute_tool("claude.test_check", %{"pattern" => "test/x_test.exs"})

      assert error["error"]["code"] == "NO_TESTS_EXECUTED"
      details = error["error"]["details"]
      assert details["tests_run"] == 0
      assert details["excluded"] == 2
      # The child carried the guard variable and excluded :integration.
      assert details["output"] =~ "SHIM_GUARD=1"
      assert details["output"] =~ "SHIM_ARGS=test test/x_test.exs --exclude integration"
    end

    test "positive control: test_check succeeds when tests executed" do
      install_mix_shim("3 tests, 0 failures (1 excluded)")

      assert {:ok, response} =
               ClaudeClient.execute_tool("claude.test_check", %{"pattern" => "test/x_test.exs"})

      assert response["data"]["status"] == "success"
      assert response["data"]["tests_run"] == 3
      assert response["data"]["excluded"] == 1
    end

    test "coverage_report reports NO_TESTS_EXECUTED instead of a coverage figure" do
      install_mix_shim("0 tests, 0 failures (5 excluded)")

      assert {:error, error} = ClaudeClient.execute_tool("claude.coverage_report", %{})
      assert error["error"]["code"] == "NO_TESTS_EXECUTED"
      assert error["error"]["details"][:output] =~ "SHIM_GUARD=1"
      assert error["error"]["details"][:output] =~ "SHIM_ARGS=test --cover --exclude integration"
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
    echo "SHIM_GUARD=${#{ClaudeClient.nested_guard_env()}:-unset}"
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
