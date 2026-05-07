defmodule PrismaticIntelligenceFusion.TestCase do
  @moduledoc """
  Test case template for Intelligence Fusion tests.

  Provides common test setup, helpers, and utilities for testing
  the Intelligence Fusion system components.
  """

  use ExUnit.CaseTemplate

  alias PrismaticIntelligenceFusion.SessionRegistry
  alias PrismaticIntelligenceFusion.SessionSupervisor

  using do
    quote do
      use ExUnit.Case, async: true

      import PrismaticIntelligenceFusion.TestCase
      import PrismaticIntelligenceFusion.SessionFactory
      import PrismaticIntelligenceFusion.PubSubHelpers

      alias PrismaticIntelligenceFusion.{
        PubSubBridge,
        SessionCoordinator,
        SessionRegistry,
        SessionSupervisor
      }
    end
  end

  @doc """
  Create a test entity for use in session tests.

  ## Parameters
  * `type` - Entity type (`:company`, `:person`, `:domain`)
  * `opts` - Additional options

  ## Returns
  Valid entity map for session creation.
  """
  def build_test_entity(type \\ :company, opts \\ []) do
    identifier = Keyword.get(opts, :identifier, "Test Entity #{:rand.uniform(1000)}")

    %{
      type: type,
      identifier: identifier
    }
  end

  @doc """
  Wait for a session to reach a specific status.

  ## Parameters
  * `session_id` - Session UUID
  * `expected_status` - Status to wait for
  * `timeout` - Timeout in milliseconds (default: 5000)

  ## Returns
  * `{:ok, state}` - Session reached expected status
  * `{:error, :timeout}` - Timeout waiting for status
  """
  def wait_for_session_status(session_id, expected_status, timeout \\ 5000) do
    end_time = System.monotonic_time(:millisecond) + timeout

    wait_for_status_loop(session_id, expected_status, end_time)
  end

  defp wait_for_status_loop(session_id, expected_status, end_time) do
    if System.monotonic_time(:millisecond) >= end_time do
      {:error, :timeout}
    else
      case PrismaticIntelligenceFusion.get_session_state(session_id) do
        {:ok, %{status: ^expected_status} = state} ->
          {:ok, state}

        {:ok, %{status: _other_status}} ->
          Process.sleep(50)
          wait_for_status_loop(session_id, expected_status, end_time)

        {:error, :not_found} ->
          Process.sleep(50)
          wait_for_status_loop(session_id, expected_status, end_time)
      end
    end
  end

  @doc """
  Assert that an event is published to a PubSub topic within timeout.

  ## Parameters
  * `topic` - PubSub topic to monitor
  * `expected_event` - Event pattern to match
  * `timeout` - Timeout in milliseconds (default: 1000)
  """
  defmacro assert_pubsub_event(topic, expected_event, timeout \\ 1000) do
    quote do
      topic = unquote(topic)
      expected_event = unquote(expected_event)
      timeout = unquote(timeout)

      Phoenix.PubSub.subscribe(PrismaticWeb.PubSub, topic)

      assert_receive(^expected_event, timeout)
    end
  end

  @doc """
  Create a supervised session coordinator for testing.

  ## Parameters
  * `entity` - Entity to investigate
  * `session_id` - Optional session ID (generates UUID if not provided)

  ## Returns
  * `{:ok, session_id, pid}` - Session created successfully
  * `{:error, reason}` - Session creation failed
  """
  def create_test_session(entity, session_id \\ nil) do
    session_id = session_id || Ecto.UUID.generate()

    case SessionSupervisor.start_session_coordinator(entity, session_id) do
      {:ok, pid} ->
        case SessionRegistry.register_session(session_id, pid) do
          :ok ->
            {:ok, session_id, pid}

          {:error, reason} ->
            SessionSupervisor.stop_session_coordinator(session_id)
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Clean up test session resources.

  ## Parameters
  * `session_id` - Session UUID to clean up
  """
  def cleanup_test_session(session_id) do
    SessionRegistry.unregister_session(session_id)
    SessionSupervisor.stop_session_coordinator(session_id)
    :ok
  end
end
