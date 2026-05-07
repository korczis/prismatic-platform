defmodule PrismaticAiAlignmentCore.Behaviors.SafetyMonitor do
  @moduledoc """
  GenServer behavior template for real-time safety monitoring.

  Provides a standardized GenServer structure for modules that
  perform continuous safety monitoring, constraint checking, and
  violation handling. Includes both synchronous safety checks and
  asynchronous violation reporting.

  ## Usage

      defmodule MySafetyMonitor do
        use PrismaticAiAlignmentCore.Behaviors.SafetyMonitor

        @impl true
        def init_monitor(opts) do
          {:ok, %{constraints: opts[:constraints] || [], violations: []}}
        end

        @impl true
        def handle_safety_check(subject, opts, state) do
          result = run_checks(subject, state.constraints)
          {:reply, {:ok, result}, state}
        end

        @impl true
        def handle_violation(violation, state) do
          updated = %{state | violations: [violation | state.violations]}
          {:noreply, updated}
        end
      end

  ## Callbacks

  - `init_monitor/1` - Initialize monitor state from options (required)
  - `handle_safety_check/3` - Handle synchronous safety check requests (required)
  - `handle_violation/2` - Handle asynchronous violation reports (required)

  ## Injected GenServer Plumbing

  The `__using__/1` macro injects:

  - `start_link/1` with optional `:name` key (defaults to `__MODULE__`)
  - `GenServer.init/1` delegating to `init_monitor/1`
  - `handle_call` clause for `{:check_safety, subject, opts}`
  - `handle_cast` clause for `{:violation, violation}`
  - Public API functions `check_safety/3` and `report_violation/2`

  ## Examples

      # Start the monitor
      {:ok, pid} = MySafetyMonitor.start_link(constraints: my_constraints())

      # Check safety synchronously
      {:ok, result} = MySafetyMonitor.check_safety(pid, decision, [])

      # Report a violation asynchronously
      :ok = MySafetyMonitor.report_violation(pid, %{type: :critical, details: "..."})

  """

  @doc """
  Initialize the safety monitor state.

  Called during `GenServer.init/1`. Returns `{:ok, state}` to proceed
  or `{:error, reason}` to stop the process.
  """
  @callback init_monitor(opts :: keyword()) :: {:ok, term()} | {:error, term()}

  @doc """
  Handle a synchronous safety check request.

  Receives the subject to check, options, and current state.
  Must return a standard `GenServer.handle_call/3` reply tuple.
  """
  @callback handle_safety_check(subject :: term(), opts :: keyword(), state :: term()) ::
              {:reply, term(), term()} | {:noreply, term()}

  @doc """
  Handle an asynchronous violation report.

  Receives the violation data and current state. Must return a
  standard `GenServer.handle_cast/2` noreply tuple. This callback
  is used for fire-and-forget violation reporting where the caller
  does not wait for a response.
  """
  @callback handle_violation(violation :: term(), state :: term()) ::
              {:noreply, term()}

  @doc false
  defmacro __using__(_opts) do
    quote do
      use GenServer
      @behaviour PrismaticAiAlignmentCore.Behaviors.SafetyMonitor

      @doc """
      Starts the safety monitor as a linked GenServer process.

      ## Options

      - `:name` - Process registration name (defaults to `__MODULE__`)

      All options are forwarded to `init_monitor/1`.
      """
      @spec start_link(keyword()) :: GenServer.on_start()
      def start_link(init_opts \\ []) do
        name = Keyword.get(init_opts, :name, __MODULE__)
        GenServer.start_link(__MODULE__, init_opts, name: name)
      end

      @impl GenServer
      def init(opts) do
        case init_monitor(opts) do
          {:ok, state} -> {:ok, state}
          {:error, reason} -> {:stop, reason}
        end
      end

      @impl GenServer
      def handle_call({:check_safety, subject, opts}, _from, state) do
        handle_safety_check(subject, opts, state)
      end

      @impl GenServer
      def handle_cast({:violation, violation}, state) do
        handle_violation(violation, state)
      end

      @doc """
      Check safety of a subject synchronously.

      Sends a synchronous `{:check_safety, subject, opts}` call to the monitor.
      """
      @spec check_safety(GenServer.server(), term(), keyword()) :: term()
      def check_safety(server \\ __MODULE__, subject, opts \\ []) do
        GenServer.call(server, {:check_safety, subject, opts}, 5_000)
      end

      @doc """
      Report a violation asynchronously.

      Sends an asynchronous `{:violation, violation}` cast to the monitor.
      Returns `:ok` immediately without waiting for processing.
      """
      @spec report_violation(GenServer.server(), term()) :: :ok
      def report_violation(server \\ __MODULE__, violation) do
        GenServer.cast(server, {:violation, violation})
      end

      defoverridable start_link: 0, start_link: 1
    end
  end
end
