defmodule Prismatic.AIBridge.StoreTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Store

  test "the shipped in-memory implementation satisfies the behaviour" do
    # Store is a port: the value of declaring it is that an implementation which
    # drops a callback fails here rather than at the first orchestrator call.
    #
    # ensure_loaded! first — function_exported?/3 answers about LOADED modules,
    # and under a parallel suite this module is reached before anything has
    # called into Store.Memory, so the check reported every callback missing
    # roughly half the time.
    {:module, _} = Code.ensure_loaded(Store.Memory)

    for {fun, arity} <- Store.behaviour_info(:callbacks) do
      assert function_exported?(Store.Memory, fun, arity),
             "Store.Memory is missing #{fun}/#{arity}"
    end
  end

  test "the behaviour covers mission, event and collection access" do
    names = Store.behaviour_info(:callbacks) |> Enum.map(&elem(&1, 0)) |> Enum.uniq()

    for required <- [:put_mission, :fetch_mission, :list_missions, :append_event, :list_events] do
      assert required in names
    end
  end
end
