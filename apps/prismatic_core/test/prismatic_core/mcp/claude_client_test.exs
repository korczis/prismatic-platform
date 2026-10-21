defmodule PrismaticCore.MCP.ClaudeClientTest do
  @moduledoc """
  Regression (#2111): the fallback `claude.test_check` of `PrismaticCore.MCP.ClaudeClient`
  (used when `Prismatic.MCP.ClaudeClient` is not loaded) spawned `mix test <pattern>` with
  no nested guard and with `:integration` included. It now goes through
  `PrismaticCore.MCP.NestedMixTestGuard`, like the production client.

  The fallback path is driven through `handle_call/3` directly, so the test does not depend
  on whether prismatic_mcp happens to be loaded in this BEAM. `async: false` because the
  tests mutate the OS environment.
  """
  use ExUnit.Case, async: false

  alias PrismaticCore.MCP.ClaudeClient
  alias PrismaticCore.MCP.NestedMixTestGuard

  setup do
    env = NestedMixTestGuard.env_var()
    previous = System.get_env(env)
    System.put_env(env, "1")

    on_exit(fn ->
      if previous, do: System.put_env(env, previous), else: System.delete_env(env)
    end)

    {:ok, state} = ClaudeClient.init([])
    %{state: state}
  end

  test "fallback test_check refuses to spawn mix test inside a guarded child", %{state: state} do
    pattern = "test/prismatic_core/mcp/claude_client_test.exs"
    request = {:execute_tool, "claude.test_check", %{"pattern" => pattern}}

    {elapsed_us, reply} =
      :timer.tc(fn -> ClaudeClient.handle_call(request, {self(), make_ref()}, state) end)

    assert {:reply, {:error, error}, new_state} = reply
    assert error["success"] == false
    assert error["error"]["code"] == "RECURSIVE_TEST_CHECK"
    assert error["error"]["details"]["pattern"] == pattern
    assert error["error"]["details"]["guard"] == NestedMixTestGuard.env_var()
    assert new_state.execution_count == state.execution_count + 1
    # A refusal is immediate; spawning `mix test` takes seconds at minimum.
    assert elapsed_us < 1_000_000
  end

  test "the default pattern is refused too", %{state: state} do
    request = {:execute_tool, "claude.test_check", %{}}

    assert {:reply, {:error, error}, _state} =
             ClaudeClient.handle_call(request, {self(), make_ref()}, state)

    assert error["error"]["code"] == "RECURSIVE_TEST_CHECK"
    assert error["error"]["details"]["pattern"] == "test/"
  end

  # #2111 review: the child excludes :integration, and ExUnit exits 0 when every selected
  # test was excluded, so exit status 0 alone is not a pass. These run against a fake `mix`
  # first on PATH, never a real `mix test`.
  describe "outside a guarded child" do
    setup do
      System.delete_env(NestedMixTestGuard.env_var())
      :ok
    end

    test "fallback test_check reports NO_TESTS_EXECUTED when nothing ran", %{state: state} do
      install_mix_shim("0 tests, 0 failures (2 excluded)")
      request = {:execute_tool, "claude.test_check", %{"pattern" => "test/x_test.exs"}}

      assert {:reply, {:error, error}, _state} =
               ClaudeClient.handle_call(request, {self(), make_ref()}, state)

      assert error["error"]["code"] == "NO_TESTS_EXECUTED"
      output = error["error"]["details"]["output"]
      # The child carried the guard variable and excluded :integration.
      assert output =~ "SHIM_GUARD=1"
      assert output =~ "SHIM_ARGS=test test/x_test.exs --exclude integration"
    end

    test "positive control: fallback test_check succeeds when tests executed", %{state: state} do
      install_mix_shim("3 tests, 0 failures")
      request = {:execute_tool, "claude.test_check", %{"pattern" => "test/x_test.exs"}}

      assert {:reply, {:ok, response}, _state} =
               ClaudeClient.handle_call(request, {self(), make_ref()}, state)

      assert response["success"] == true
      assert response["data"]["status"] == "success"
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
