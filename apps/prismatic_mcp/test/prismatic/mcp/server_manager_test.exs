defmodule Prismatic.MCP.ServerManagerTest do
  @moduledoc """
  Singleton, message-handling and env-expansion contract of `Prismatic.MCP.ServerManager`.

  The `:prismatic_mcp` application already runs the named manager in the test env, so
  these tests never start or stop one: they observe the running singleton read-only and
  drive callbacks directly on a state value.

  async: false — the placeholder tests mutate OS environment variables.
  """

  use ExUnit.Case, async: false

  alias Prismatic.MCP.ServerManager

  describe "singleton" do
    test "is started by the application and registered" do
      pid = Process.whereis(ServerManager)

      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "start_link/1 refuses a second instance" do
      pid = Process.whereis(ServerManager)

      assert is_pid(pid)
      assert {:error, {:already_started, ^pid}} = ServerManager.start_link([])
    end
  end

  describe "handle_info/2" do
    test "ignores unknown messages" do
      state = %{}

      assert {:noreply, ^state} = ServerManager.handle_info(:unknown_message, state)
    end
  end

  describe "expand_env_placeholders/1 (regression: charlist Port.open fix)" do
    test "passes through non-binary values unchanged" do
      assert ServerManager.expand_env_placeholders(nil) == nil
      assert ServerManager.expand_env_placeholders(42) == 42
      assert ServerManager.expand_env_placeholders([:a, :b]) == [:a, :b]
    end

    test "passes through binaries without placeholders unchanged" do
      assert ServerManager.expand_env_placeholders("hello") == "hello"
      assert ServerManager.expand_env_placeholders("--flag=value") == "--flag=value"
    end

    test "expands ${VAR} placeholders from System.get_env at call time" do
      var = "PRISMATIC_MCP_TEST_EXPAND_#{System.unique_integer([:positive])}"

      try do
        System.put_env(var, "expanded-value")

        assert ServerManager.expand_env_placeholders("prefix-${#{var}}-suffix") ==
                 "prefix-expanded-value-suffix"
      after
        System.delete_env(var)
      end
    end

    test "expands missing env vars to empty string (Port.open binary safety)" do
      missing = "PRISMATIC_MCP_NEVER_SET_#{System.unique_integer([:positive])}"
      assert ServerManager.expand_env_placeholders("a-${#{missing}}-b") == "a--b"
    end
  end
end
