defmodule Prismatic.MycelialCase do
  @moduledoc """
  Test case for mycelial event spine tests.

  Ensures Runtime.Coordinator and PubSub are running for E2E workflow tests.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      import Prismatic.MycelialCase

      alias Prismatic.Runtime.{Adapter, Coordinator, Event, Topics}
    end
  end

  setup tags do
    # Ensure PubSub is started
    start_pubsub()

    # Ensure Runtime.Coordinator is started if not async
    unless tags[:async] do
      start_coordinator()
    end

    # Subscribe to event topics if needed
    if tags[:subscribe_events] do
      subscribe_to_events()
    end

    :ok
  end

  def start_pubsub do
    case Process.whereis(Prismatic.PubSub) do
      nil ->
        {:ok, _pid} =
          Phoenix.PubSub.start_link(
            name: Prismatic.PubSub,
            adapter: Phoenix.PubSub.PG2
          )

        :ok

      _pid ->
        :ok
    end
  end

  def start_coordinator do
    alias Prismatic.Runtime.Coordinator

    case Process.whereis(Coordinator) do
      nil ->
        {:ok, _pid} = Coordinator.start_link([])
        :ok

      _pid ->
        :ok
    end
  end

  def subscribe_to_events do
    alias Prismatic.Runtime.Topics

    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.heartbeat())
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.run(:started))
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.run(:finished))
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.step(:enqueued))
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.step(:started))
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.step(:finished))
    :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, Topics.step(:failed))
  end

  def flush_events do
    receive do
      _ -> flush_events()
    after
      0 -> :ok
    end
  end

  def count_events(count \\ 0) do
    receive do
      _ -> count_events(count + 1)
    after
      100 -> count
    end
  end
end
