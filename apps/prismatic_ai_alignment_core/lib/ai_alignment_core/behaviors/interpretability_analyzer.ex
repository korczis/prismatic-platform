defmodule PrismaticAiAlignmentCore.Behaviors.InterpretabilityAnalyzer do
  @moduledoc """
  GenServer behavior template for interpretability analysis engines.

  Provides a standardized GenServer structure for modules that
  generate human-readable explanations and compute feature importance
  for AI system decisions. Includes default state management and
  dispatch for explanation and feature analysis requests.

  ## Usage

      defmodule MyInterpretabilityAnalyzer do
        use PrismaticAiAlignmentCore.Behaviors.InterpretabilityAnalyzer

        @impl true
        def init_analyzer(opts) do
          {:ok, %{model: opts[:model], config: opts}}
        end

        @impl true
        def handle_explanation(subject, opts, state) do
          explanation = generate_explanation(subject, state.model)
          {:reply, {:ok, explanation}, state}
        end
      end

  ## Callbacks

  - `init_analyzer/1` - Initialize analyzer state from options (required)
  - `handle_explanation/3` - Handle explanation generation requests (required)
  - `handle_feature_analysis/3` - Handle feature importance requests (optional)

  ## Injected GenServer Plumbing

  The `__using__/1` macro injects:

  - `start_link/1` with optional `:name` key (defaults to `__MODULE__`)
  - `GenServer.init/1` delegating to `init_analyzer/1`
  - `handle_call` clauses for `{:explain, subject, opts}` and
    `{:features, subject, opts}`
  - Public API functions `explain/3` and `feature_importance/3`

  ## Examples

      # Start the analyzer
      {:ok, pid} = MyInterpretabilityAnalyzer.start_link(model: my_model())

      # Generate explanation
      {:ok, explanation} = MyInterpretabilityAnalyzer.explain(pid, decision, [])

      # Compute feature importance (if handle_feature_analysis/3 is implemented)
      {:ok, features} = MyInterpretabilityAnalyzer.feature_importance(pid, decision, [])

  """

  @doc """
  Initialize the interpretability analyzer state.

  Called during `GenServer.init/1`. Returns `{:ok, state}` to proceed
  or `{:error, reason}` to stop the process.
  """
  @callback init_analyzer(opts :: keyword()) :: {:ok, term()} | {:error, term()}

  @doc """
  Handle an explanation generation request.

  Receives the subject to explain, options, and current state.
  Must return a standard `GenServer.handle_call/3` reply tuple.
  """
  @callback handle_explanation(subject :: term(), opts :: keyword(), state :: term()) ::
              {:reply, term(), term()} | {:noreply, term()}

  @doc """
  Handle a feature importance analysis request.

  Receives the subject to analyze, options, and current state.
  Must return a standard `GenServer.handle_call/3` reply tuple.
  This callback is optional; if not implemented, feature importance
  calls return `{:error, {:optional_callback, callback_name, module}}`.
  """
  @callback handle_feature_analysis(subject :: term(), opts :: keyword(), state :: term()) ::
              {:reply, term(), term()} | {:noreply, term()}

  @optional_callbacks handle_feature_analysis: 3

  @doc false
  defmacro __using__(_opts) do
    quote do
      use GenServer
      @behaviour PrismaticAiAlignmentCore.Behaviors.InterpretabilityAnalyzer

      @doc """
      Starts the interpretability analyzer as a linked GenServer process.

      ## Options

      - `:name` - Process registration name (defaults to `__MODULE__`)

      All options are forwarded to `init_analyzer/1`.
      """
      @spec start_link(keyword()) :: GenServer.on_start()
      def start_link(init_opts \\ []) do
        name = Keyword.get(init_opts, :name, __MODULE__)
        GenServer.start_link(__MODULE__, init_opts, name: name)
      end

      @impl GenServer
      def init(opts) do
        case init_analyzer(opts) do
          {:ok, state} -> {:ok, state}
          {:error, reason} -> {:stop, reason}
        end
      end

      @impl GenServer
      def handle_call({:explain, subject, opts}, _from, state) do
        handle_explanation(subject, opts, state)
      end

      def handle_call({:features, subject, opts}, _from, state) do
        if function_exported?(__MODULE__, :handle_feature_analysis, 3) do
          handle_feature_analysis(subject, opts, state)
        else
          # NMND DOCTRINE: Descriptive response for optional callback
          {:reply, {:error, {:optional_callback, :handle_feature_analysis, __MODULE__}}, state}
        end
      end

      @doc """
      Generate a human-readable explanation for a subject.

      Sends a synchronous `{:explain, subject, opts}` call to the analyzer.
      """
      @spec explain(GenServer.server(), term(), keyword()) :: term()
      def explain(server \\ __MODULE__, subject, opts \\ []) do
        GenServer.call(server, {:explain, subject, opts})
      end

      @doc """
      Compute feature importance for a subject.

      Sends a synchronous `{:features, subject, opts}` call to the analyzer.
      Returns `{:error, {:optional_callback, :handle_feature_analysis, module}}`
      if `handle_feature_analysis/3` is not defined.
      """
      @spec feature_importance(GenServer.server(), term(), keyword()) :: term()
      def feature_importance(server \\ __MODULE__, subject, opts \\ []) do
        GenServer.call(server, {:features, subject, opts})
      end

      defoverridable start_link: 0, start_link: 1
    end
  end
end
