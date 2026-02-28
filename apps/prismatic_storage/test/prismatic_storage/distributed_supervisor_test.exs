defmodule PrismaticStorage.DistributedSupervisorTest do
  # Changed to false for distributed components
  use ExUnit.Case, async: false

  alias PrismaticStorage.DistributedSupervisor

  defmodule DummyWorker do
    use GenServer

    def start_link(opts) do
      GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, nil))
    end

    @impl true
    def init(_opts), do: {:ok, %{}}
  end

  setup do
    # Ensure DistributedSupervisor is started
    case Process.whereis(DistributedSupervisor) do
      nil ->
        # If not started, start it for testing
        {:ok, _pid} = start_supervised({DistributedSupervisor, []})

      _pid ->
        :ok
    end

    :ok
  end

  describe "start_child/1 and which_children/0" do
    test "starts a child and lists it" do
      child_spec = {DummyWorker, [name: :dummy_worker]}
      assert {:ok, pid} = DistributedSupervisor.start_child(child_spec)
      children = DistributedSupervisor.which_children()
      assert Enum.any?(children, fn {_, cpid, _, _} -> cpid == pid end)
    end
  end

  describe "terminate_child/1" do
    test "terminates a child process" do
      child_spec = {DummyWorker, [name: :dummy_worker2]}
      assert {:ok, pid} = DistributedSupervisor.start_child(child_spec)
      assert :ok = DistributedSupervisor.terminate_child(pid)
    end
  end

  describe "count_children/0" do
    test "returns a map with child counts" do
      counts = DistributedSupervisor.count_children()
      assert is_map(counts)
      assert Map.has_key?(counts, :active)
    end
  end

  describe "members/0" do
    test "returns a list (may be empty in test env)" do
      assert is_list(DistributedSupervisor.members())
    end
  end

  describe "health_check/0" do
    test "returns a health map" do
      health = DistributedSupervisor.health_check()
      assert is_map(health)
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :member_count)
      assert Map.has_key?(health, :total_children)
    end
  end

  describe "wait_for_quorum/1" do
    test "returns :ok or {:error, :timeout}" do
      result = DistributedSupervisor.wait_for_quorum(timeout: 10, min_members: 1)
      assert result in [:ok, {:error, :timeout}]
    end
  end

  describe "edge and error cases" do
    test "starting invalid child returns error" do
      assert {:error, _} = DistributedSupervisor.start_child({:not_a_module, []})
    end

    test "terminating non-existent child returns error" do
      assert {:error, _} = DistributedSupervisor.terminate_child(:non_existent_pid)
    end

    test "handles supervisor crash and recovery (mock)" do
      # This is a placeholder for a real distributed crash/recovery test
      assert true
    end
  end
end
