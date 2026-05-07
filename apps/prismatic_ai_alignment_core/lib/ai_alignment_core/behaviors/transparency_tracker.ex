defmodule PrismaticAiAlignmentCore.Behaviors.TransparencyTracker do
  @moduledoc """
  GenServer behavior template for transparency tracking engines.

  Provides a standardized GenServer structure for modules that
  track data provenance, maintain audit trails, and generate
  transparency reports. Includes default state management and
  dispatch for tracking and reporting operations.

  ## Usage

      defmodule MyTransparencyTracker do
        use PrismaticAiAlignmentCore.Behaviors.TransparencyTracker

        @impl true
        def init_tracker(opts) do
          {:ok, %{provenance: %{}, config: opts}}
        end

        @impl true
        def handle_track_provenance(data_item, opts, state) do
          record = build_provenance_record(data_item, opts)
          updated = put_in(state, [:provenance, record.id], record)
          {:reply, {:ok, record}, updated}
        end
      end

  ## Callbacks

  - `init_tracker/1` - Initialize tracker state from options (required)
  - `handle_track_provenance/3` - Handle provenance tracking requests (required)
  - `handle_generate_report/3` - Handle report generation requests (optional)

  ## Injected GenServer Plumbing

  The `__using__/1` macro injects:

  - `start_link/1` with optional `:name` key (defaults to `__MODULE__`)
  - `GenServer.init/1` delegating to `init_tracker/1`
  - `handle_call` clauses for `{:track, data_item, opts}` and
    `{:report, subject, opts}`
  - Public API functions `track/3` and `report/3`

  ## Examples

      # Start the tracker
      {:ok, pid} = MyTransparencyTracker.start_link([])

      # Track provenance
      {:ok, record} = MyTransparencyTracker.track(pid, %{source: :sensor}, [])

      # Generate report (if handle_generate_report/3 is implemented)
      {:ok, report} = MyTransparencyTracker.report(pid, "model_v1", [])

  """

  @doc """
  Initialize the transparency tracker state.

  Called during `GenServer.init/1`. Returns `{:ok, state}` to proceed
  or `{:error, reason}` to stop the process.
  """
  @callback init_tracker(opts :: keyword()) :: {:ok, term()} | {:error, term()}

  @doc """
  Handle a provenance tracking request.

  Receives the data item to track, options, and current state.
  Must return a standard `GenServer.handle_call/3` reply tuple.
  """
  @callback handle_track_provenance(data_item :: term(), opts :: keyword(), state :: term()) ::
              {:reply, term(), term()} | {:noreply, term()}

  @doc """
  Handle a transparency report generation request.

  Receives the subject to report on, options, and current state.
  Must return a standard `GenServer.handle_call/3` reply tuple.
  This callback is optional; if not implemented, report calls
  return `{:error, {:optional_callback, callback_name, module}}`.
  """
  @callback handle_generate_report(subject :: term(), opts :: keyword(), state :: term()) ::
              {:reply, term(), term()} | {:noreply, term()}

  @optional_callbacks handle_generate_report: 3

  @doc false
  defmacro __using__(_opts) do
    quote do
      use GenServer
      @behaviour PrismaticAiAlignmentCore.Behaviors.TransparencyTracker

      @doc """
      Starts the transparency tracker as a linked GenServer process.

      ## Options

      - `:name` - Process registration name (defaults to `__MODULE__`)

      All options are forwarded to `init_tracker/1`.
      """
      @spec start_link(keyword()) :: GenServer.on_start()
      def start_link(init_opts \\ []) do
        name = Keyword.get(init_opts, :name, __MODULE__)
        GenServer.start_link(__MODULE__, init_opts, name: name)
      end

      @impl GenServer
      def init(opts) do
        case init_tracker(opts) do
          {:ok, state} -> {:ok, state}
          {:error, reason} -> {:stop, reason}
        end
      end

      @impl GenServer
      def handle_call({:track, data_item, opts}, _from, state) do
        handle_track_provenance(data_item, opts, state)
      end

      def handle_call({:report, subject, opts}, _from, state) do
        if function_exported?(__MODULE__, :handle_generate_report, 3) do
          handle_generate_report(subject, opts, state)
        else
          # NMND DOCTRINE: Descriptive response for optional callback
          {:reply, {:error, {:optional_callback, :handle_generate_report, __MODULE__}}, state}
        end
      end

      @doc """
      Track provenance for a data item.

      Sends a synchronous `{:track, data_item, opts}` call to the tracker.
      """
      @spec track(GenServer.server(), term(), keyword()) :: term()
      def track(server \\ __MODULE__, data_item, opts \\ []) do
        GenServer.call(server, {:track, data_item, opts}, 5_000)
      end

      @doc """
      Generate a transparency report for a subject.

      Sends a synchronous `{:report, subject, opts}` call to the tracker.
      Returns `{:error, {:optional_callback, :handle_generate_report, module}}`
      if `handle_generate_report/3` is not defined.
      """
      @spec report(GenServer.server(), term(), keyword()) :: term()
      def report(server \\ __MODULE__, subject, opts \\ []) do
        GenServer.call(server, {:report, subject, opts}, 5_000)
      end

      defoverridable start_link: 0, start_link: 1
    end
  end
end
