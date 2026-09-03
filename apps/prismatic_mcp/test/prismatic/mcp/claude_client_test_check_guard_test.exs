defmodule Prismatic.MCP.ClaudeClientTestCheckGuardTest do
  @moduledoc """
  Regression (2026-08-20): `claude.test_check` spawned `mix test`, whose suite
  contained tests that called `claude.test_check` again. Each level forked
  another BEAM; the pre-push gate reached 132 BEAMs and load 87 and never
  converged. The child now runs with `PRISMATIC_MCP_TEST_CHECK_NESTED=1`, and a
  nested call refuses instead of spawning.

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

  test "guard is off in a normal session" do
    System.delete_env(ClaudeClient.nested_guard_env())
    refute ClaudeClient.nested_test_check?()
  end
end
