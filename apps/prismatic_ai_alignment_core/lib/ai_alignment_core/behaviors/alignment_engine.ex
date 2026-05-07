defmodule PrismaticAiAlignmentCore.Behaviors.AlignmentEngine do
  @moduledoc """
  GenServer behavior template for alignment assessment engines.

  Provides a standardized GenServer structure for modules that
  perform alignment assessment operations. Includes default
  state management, assessment queueing, and telemetry emission.

  ## Usage

      defmodule MyAlignmentEngine do
        use PrismaticAiAlignmentCore.Behaviors.AlignmentEngine

        @impl true
        def init_engine(opts) do
          {:ok, %{config: opts}}
        end

        @impl true
        def handle_assessment(subject, opts, state) do
          result = perform_assessment(subject, opts)
          {:reply, {:ok, result}, state}
        end
      end

  ## Callbacks

  - `init_engine/1` - Initialize engine state from options (required)
  - `handle_assessment/3` - Handle alignment assessment requests (required)
  - `handle_enforcement/3` - Handle alignment enforcement requests (optional)

  ## Injected GenServer Plumbing

  The `__using__/1` macro injects:

  - `start_link/1` with optional `:name` key (defaults to `__MODULE__`)
  - `GenServer.init/1` delegating to `init_engine/1`
  - `handle_call` clauses for `{:assess, subject, opts}` and `{:enforce, subject, opts}`
  - Public API functions `assess/3` and `enforce/3`

  ## Examples

      # Start the engine
      {:ok, pid} = MyAlignmentEngine.start_link([])

      # Assess alignment
      {:ok, result} = MyAlignmentEngine.assess(pid, %{action: "approve"}, [])

      # Enforce alignment (if handle_enforcement/3 is implemented)
      {:ok, result} = MyAlignmentEngine.enforce(pid, %{action: "approve"}, [])

  """

  @doc """
  Initialize the alignment engine state.

  Called during `GenServer.init/1`. Returns `{:ok, state}` to proceed
  or `{:error, reason}` to stop the process.
  """
  @callback init_engine(opts :: keyword()) :: {:ok, term()} | {:error, term()}

  @doc """
  Handle an alignment assessment request.

  Receives the subject to assess, options, and current state.
  Must return a standard `GenServer.handle_call/3` reply tuple.
  """
  @callback handle_assessment(subject :: term(), opts :: keyword(), state :: term()) ::
              {:reply, term(), term()} | {:noreply, term()}

  @doc """
  Handle an alignment enforcement request.

  Receives the subject to enforce against, options, and current state.
  Must return a standard `GenServer.handle_call/3` reply tuple.
  This callback is optional; if not implemented, enforcement calls
  return `{:error, {:optional_callback, callback_name, module}}`.
  """
  @callback handle_enforcement(subject :: term(), opts :: keyword(), state :: term()) ::
              {:reply, term(), term()} | {:noreply, term()}

  @optional_callbacks handle_enforcement: 3

  @doc false
  defmacro __using__(_opts) do
    quote do
      use GenServer
      @behaviour PrismaticAiAlignmentCore.Behaviors.AlignmentEngine

      @doc """
      Starts the alignment engine as a linked GenServer process.

      ## Options

      - `:name` - Process registration name (defaults to `__MODULE__`)

      All options are forwarded to `init_engine/1`.
      """
      @spec start_link(keyword()) :: GenServer.on_start()
      def start_link(init_opts \\ []) do
        name = Keyword.get(init_opts, :name, __MODULE__)
        GenServer.start_link(__MODULE__, init_opts, name: name)
      end

      @impl GenServer
      def init(opts) do
        case init_engine(opts) do
          {:ok, state} -> {:ok, state}
          {:error, reason} -> {:stop, reason}
        end
      end

      @impl GenServer
      def handle_call({:assess, subject, opts}, _from, state) do
        handle_assessment(subject, opts, state)
      end

      def handle_call({:enforce, subject, opts}, _from, state) do
        if function_exported?(__MODULE__, :handle_enforcement, 3) do
          handle_enforcement(subject, opts, state)
        else
          # NMND DOCTRINE: Descriptive response for optional callback
          {:reply, {:error, {:optional_callback, :handle_enforcement, __MODULE__}}, state}
        end
      end

      @doc """
      Assess alignment of a subject.

      Sends a synchronous `{:assess, subject, opts}` call to the engine.
      """
      @spec assess(GenServer.server(), term(), keyword()) :: term()
      def assess(server \\ __MODULE__, subject, opts \\ []) do
        GenServer.call(server, {:assess, subject, opts}, 5_000)
      end

      @doc """
      Enforce alignment policies on a subject.

      Sends a synchronous `{:enforce, subject, opts}` call to the engine.
      Returns `{:error, {:optional_callback, :handle_enforcement, module}}` if `handle_enforcement/3` is not defined.
      """
      @spec enforce(GenServer.server(), term(), keyword()) :: term()
      def enforce(server \\ __MODULE__, subject, opts \\ []) do
        GenServer.call(server, {:enforce, subject, opts}, 5_000)
      end

      defoverridable start_link: 0, start_link: 1
    end
  end
end
