defmodule PrismaticAiAlignmentCore.Behaviors.EvolutionObserver do
  @moduledoc """
  GenServer behavior template for evolution observation engines.

  Provides a standardized GenServer structure for modules that
  track system evolution over time and detect behavioral or
  performance drift. Includes default state management and
  dispatch for evolution tracking and drift detection operations.

  ## Usage

      defmodule MyEvolutionObserver do
        use PrismaticAiAlignmentCore.Behaviors.EvolutionObserver

        @impl true
        def init_observer(opts) do
          {:ok, %{history: [], baseline: opts[:baseline]}}
        end

        @impl true
        def handle_track_evolution(subject, opts, state) do
          entry = record_state(subject, opts)
          updated = %{state | history: [entry | state.history]}
          {:reply, {:ok, entry}, updated}
        end

        @impl true
        def handle_detect_drift(subject, opts, state) do
          drift = compute_drift(subject, state.baseline, state.history)
          {:reply, {:ok, drift}, state}
        end
      end

  ## Callbacks

  - `init_observer/1` - Initialize observer state from options (required)
  - `handle_track_evolution/3` - Handle evolution tracking requests (required)
  - `handle_detect_drift/3` - Handle drift detection requests (required)

  ## Injected GenServer Plumbing

  The `__using__/1` macro injects:

  - `start_link/1` with optional `:name` key (defaults to `__MODULE__`)
  - `GenServer.init/1` delegating to `init_observer/1`
  - `handle_call` clauses for `{:track, subject, opts}` and
    `{:detect_drift, subject, opts}`
  - Public API functions `track_evolution/3` and `detect_drift/3`

  ## Examples

      # Start the observer
      {:ok, pid} = MyEvolutionObserver.start_link(baseline: initial_state())

      # Track evolution
      {:ok, entry} = MyEvolutionObserver.track_evolution(pid, model, [])

      # Detect drift
      {:ok, drift} = MyEvolutionObserver.detect_drift(pid, model, [])

  """

  @doc """
  Initialize the evolution observer state.

  Called during `GenServer.init/1`. Returns `{:ok, state}` to proceed
  or `{:error, reason}` to stop the process.
  """
  @callback init_observer(opts :: keyword()) :: {:ok, term()} | {:error, term()}

  @doc """
  Handle an evolution tracking request.

  Receives the subject to track, options, and current state.
  Must return a standard `GenServer.handle_call/3` reply tuple.
  """
  @callback handle_track_evolution(subject :: term(), opts :: keyword(), state :: term()) ::
              {:reply, term(), term()} | {:noreply, term()}

  @doc """
  Handle a drift detection request.

  Receives the subject to analyze, options, and current state.
  Must return a standard `GenServer.handle_call/3` reply tuple.
  """
  @callback handle_detect_drift(subject :: term(), opts :: keyword(), state :: term()) ::
              {:reply, term(), term()} | {:noreply, term()}

  @doc false
  defmacro __using__(_opts) do
    quote do
      use GenServer
      @behaviour GenServer
      @behaviour PrismaticAiAlignmentCore.Behaviors.EvolutionObserver

      @doc """
      Starts the evolution observer as a linked GenServer process.

      ## Options

      - `:name` - Process registration name (defaults to `__MODULE__`)

      All options are forwarded to `init_observer/1`.
      """
      @spec start_link(keyword()) :: GenServer.on_start()
      def start_link(init_opts \\ []) do
        name = Keyword.get(init_opts, :name, __MODULE__)
        GenServer.start_link(__MODULE__, init_opts, name: name)
      end

      @impl GenServer
      def init(opts) do
        case init_observer(opts) do
          {:ok, state} -> {:ok, state}
          {:error, reason} -> {:stop, reason}
        end
      end

      @impl GenServer
      def handle_call({:track, subject, opts}, _from, state) do
        handle_track_evolution(subject, opts, state)
      end

      def handle_call({:detect_drift, subject, opts}, _from, state) do
        handle_detect_drift(subject, opts, state)
      end

      @doc """
      Track evolution of a subject.

      Sends a synchronous `{:track, subject, opts}` call to the observer.
      """
      @spec track_evolution(GenServer.server(), term(), keyword()) :: term()
      def track_evolution(server \\ __MODULE__, subject, opts \\ []) do
        GenServer.call(server, {:track, subject, opts}, 5_000)
      end

      @doc """
      Detect drift for a subject.

      Sends a synchronous `{:detect_drift, subject, opts}` call to the observer.
      """
      @spec detect_drift(GenServer.server(), term(), keyword()) :: term()
      def detect_drift(server \\ __MODULE__, subject, opts \\ []) do
        GenServer.call(server, {:detect_drift, subject, opts}, 5_000)
      end

      defoverridable start_link: 0, start_link: 1
    end
  end
end
