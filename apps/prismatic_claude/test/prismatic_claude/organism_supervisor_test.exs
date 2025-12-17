defmodule PrismaticClaude.OrganismSupervisorTest do
  use ExUnit.Case, async: true

  alias PrismaticClaude.OrganismSupervisor

  describe "start_link/1" do
    test "starts the supervisor" do
      # Note: May already be started by application, so handle gracefully
      case OrganismSupervisor.start_link([]) do
        {:ok, pid} ->
          assert is_pid(pid)
          GenServer.stop(pid)

        {:error, {:already_started, pid}} ->
          assert is_pid(pid)
      end
    end
  end

  describe "child_spec/1" do
    test "returns valid child spec" do
      spec = OrganismSupervisor.child_spec([])
      assert is_map(spec)
      assert Map.has_key?(spec, :id)
      assert Map.has_key?(spec, :start)
    end
  end

  describe "init/1" do
    test "initializes with valid children" do
      {:ok, {sup_flags, children}} = OrganismSupervisor.init([])

      assert is_map(sup_flags)
      assert Map.has_key?(sup_flags, :strategy)
      assert is_list(children)
    end
  end
end
