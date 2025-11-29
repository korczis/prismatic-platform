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
    # Verify PubSub is available (should be started by application)
    :ok = verify_pubsub()

    # Verify Coordinator is running (should be started by application)
    # DO NOT start a new one - use the existing one from the application
    unless Map.get(tags, :async, false) do
      :ok = verify_coordinator()
    end

    # Subscribe to event topics if needed
    if Map.get(tags, :subscribe_events, false) do
      subscribe_to_events()
    end

    :ok
  end

  def verify_pubsub do
    # Verify PubSub is available (should be started by application in test_helper.exs)
    case Process.whereis(Prismatic.PubSub) do
      nil ->
        raise """
        Prismatic.PubSub not found!

        The application should start PubSub automatically in test_helper.exs.
        Make sure test_helper.exs calls Application.ensure_all_started(:prismatic).
        """

      pid when is_pid(pid) ->
        if Process.alive?(pid) do
          # PubSub is running and healthy
          :ok
        else
          raise "Prismatic.PubSub process exists but is not alive"
        end
    end
  end

  def verify_coordinator do
    alias Prismatic.Runtime.Coordinator

    # Verify Coordinator is running (should be started by application)
    # DO NOT try to start a new one - that causes PubSub Registry visibility issues
    case Process.whereis(Coordinator) do
      nil ->
        raise """
        Prismatic.Runtime.Coordinator not found!

        The application should start the Coordinator automatically.
        Make sure test_helper.exs calls Application.ensure_all_started(:prismatic).

        If you need to test Coordinator in isolation, use the coordinator directly
        instead of starting a new instance.
        """

      pid when is_pid(pid) ->
        if Process.alive?(pid) do
          # Coordinator is running and healthy
          # Give it a moment to fully initialize if just started
          :ok
        else
          raise "Prismatic.Runtime.Coordinator process exists but is not alive"
        end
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
