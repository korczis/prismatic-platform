defmodule PrismaticAgents.Runtime.LoaderTest do
  use ExUnit.Case, async: false
  doctest PrismaticAgents.Runtime.Loader

  alias PrismaticAgents.Runtime.Loader

  @agent_spec %{
    id: "dynamic_test_agent_#{:rand.uniform(1000000)}",
    type: "test",
    capabilities: ["dynamic", "load"],
    config: %{max_concurrent_tasks: 2},
    metadata: %{description: "Dynamic agent for loader tests"}
  }

  describe "register_agent/1 and deregister_agent/1" do
    test "dynamically registers and deregisters an agent" do
      {:ok, pid} = Loader.register_agent(@agent_spec)
      assert is_pid(pid)
      assert Process.alive?(pid)

      # Deregister and ensure process is stopped
      assert :ok = Loader.deregister_agent(@agent_spec.id)
      ref = Process.monitor(pid)
      assert_receive {:DOWN, ^ref, :process, ^pid, _}, 500
    end

    test "returns error when deregistering non-existent agent" do
      assert {:error, :not_found} = Loader.deregister_agent("nonexistent_agent_#{:rand.uniform(1000000)}")
    end
  end

  describe "load_agent_spec/1" do
    test "returns error for missing agent spec file" do
      result = Loader.load_agent_spec("missing_agent_#{:rand.uniform(1000000)}")

      # Can return either :agents_directory_not_found or {:agent_not_found, _}
      # depending on whether .claude/agents directory exists
      assert match?({:error, :agents_directory_not_found}, result) or
               match?({:error, {:agent_not_found, _}}, result)
    end
  end

  describe "parse_agent_file/1" do
    test "returns error for missing file" do
      assert {:error, {:file_read_error, _}} = Loader.parse_agent_file("nonexistent_file.md")
    end
  end
end
