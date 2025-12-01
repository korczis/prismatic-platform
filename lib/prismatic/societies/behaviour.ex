defmodule Prismatic.Societies.Behaviour do
  @moduledoc """
  Defines the behaviour for all Prismatic Society modules.

  A Society is an autonomous agent cluster that manages a specific operational domain.
  Each Society must implement collaboration, state management, and agent coordination.
  """

  @type agent_id :: String.t()
  @type agent_role :: atom()
  @type agent_state :: map()
  @type society_state :: map()
  @type message :: map()
  @type result :: {:ok, any()} | {:error, term()}

  @doc """
  Initializes the society with its default configuration and agents.
  """
  @callback init(opts :: keyword()) :: {:ok, society_state()} | {:error, term()}

  @doc """
  Returns the society's metadata including name, description, and capabilities.
  """
  @callback metadata() :: %{
    name: String.t(),
    description: String.t(),
    ops_category: atom(),
    capabilities: [String.t()],
    agent_count: non_neg_integer()
  }

  @doc """
  Lists all agents in the society with their current states and roles.
  """
  @callback list_agents(society_state()) :: [{agent_id(), agent_role(), agent_state()}]

  @doc """
  Broadcasts a message to all agents in the society via PubSub.
  """
  @callback broadcast(society_state(), message()) :: :ok | {:error, term()}

  @doc """
  Handles incoming messages from agents or external systems.
  """
  @callback handle_message(message(), society_state()) :: {:ok, society_state()} | {:error, term()}

  @doc """
  Executes a collaborative task using the society's agents.
  """
  @callback execute_task(task :: map(), society_state()) :: result()

  @doc """
  Returns the current health status of the society and its agents.
  """
  @callback health_check(society_state()) :: %{
    status: :healthy | :degraded | :critical,
    agents_online: non_neg_integer(),
    last_activity: DateTime.t(),
    metrics: map()
  }

  @doc """
  Gracefully shuts down the society and all its agents.
  """
  @callback shutdown(society_state()) :: :ok

  @doc """
  Optional callback for handling agent-specific events.
  """
  @callback handle_agent_event(agent_id(), event :: term(), society_state()) ::
    {:ok, society_state()} | {:error, term()}

  @optional_callbacks [handle_agent_event: 3]

  defmacro __using__(opts) do
    quote do
      @behaviour Prismatic.Societies.Behaviour

      use GenServer
      require Logger

      @ops_category Keyword.get(unquote(opts), :ops_category, :unknown)
      @pubsub_topic "society:#{@ops_category}"

      def start_link(opts \\ []) do
        name = Keyword.get(opts, :name, __MODULE__)
        GenServer.start_link(__MODULE__, opts, name: name)
      end

      def subscribe do
        Phoenix.PubSub.subscribe(Prismatic.PubSub, @pubsub_topic)
      end

      def publish(message) do
        Phoenix.PubSub.broadcast(Prismatic.PubSub, @pubsub_topic, message)
      end

      # GenServer callbacks

      @impl GenServer
      def init(opts) do
        case __MODULE__.init(opts) do
          {:ok, state} ->
            Logger.info("Society #{__MODULE__} initialized in ops category: #{@ops_category}")
            {:ok, state}
          error ->
            error
        end
      end

      @impl GenServer
      def handle_call({:execute_task, task}, _from, state) do
        case execute_task(task, state) do
          {:ok, result} -> {:reply, {:ok, result}, state}
          error -> {:reply, error, state}
        end
      end

      @impl GenServer
      def handle_call(:list_agents, _from, state) do
        {:reply, list_agents(state), state}
      end

      @impl GenServer
      def handle_call(:health_check, _from, state) do
        {:reply, health_check(state), state}
      end

      @impl GenServer
      def handle_call(:metadata, _from, state) do
        {:reply, metadata(), state}
      end

      @impl GenServer
      def handle_cast({:broadcast, message}, state) do
        broadcast(state, message)
        {:noreply, state}
      end

      @impl GenServer
      def handle_info({:pubsub_message, message}, state) do
        case handle_message(message, state) do
          {:ok, new_state} -> {:noreply, new_state}
          {:error, _reason} -> {:noreply, state}
        end
      end

      @impl GenServer
      def terminate(_reason, state) do
        shutdown(state)
      end

      # Default implementations (can be overridden)

      @impl Prismatic.Societies.Behaviour
      def health_check(state) do
        %{
          status: :healthy,
          agents_online: length(list_agents(state)),
          last_activity: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
          metrics: %{}
        }
      end

      @impl Prismatic.Societies.Behaviour
      def shutdown(_state) do
        Logger.info("Shutting down society #{__MODULE__}")
        :ok
      end

      defoverridable [health_check: 1, shutdown: 1]
    end
  end
end
