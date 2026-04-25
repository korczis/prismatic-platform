defmodule Prismatic.NestedLoop do
  @moduledoc """
  Unified Nested Loop Protocol for Prismatic Platform

  This behaviour unifies three distinct nested systems:
  1. Six Nested Loops (Psychological/NLP domain)
  2. Nested Persona Loop (Operational/Intelligence domain)
  3. Code-level nested patterns (Technical domain)

  ## Features

  - LIFO (Last In, First Out) stack architecture
  - Adaptive depth limiting based on runtime metrics
  - Cross-domain telemetry and circuit breaking
  - Graceful degradation and error recovery
  - Meta-awareness and self-optimization

  ## Example

      defmodule MyNestedWorkflow do
        use Prismatic.NestedLoop

        def my_transformation(input) do
          levels = [
            %Level{name: :context, handler: &establish_context/2},
            %Level{name: :resources, handler: &activate_resources/2},
            %Level{name: :processing, handler: &process_core/2}
          ]

          execute_nested(levels, input)
        end
      end

  ## Circuit Breaker Integration

  All nested executions are automatically protected by circuit breakers
  with configurable timeouts and depth limits.

  ## Telemetry Events

  - `[:prismatic, :nested_loop, :enter]` - Entering a nested level
  - `[:prismatic, :nested_loop, :exit]` - Exiting a nested level
  - `[:prismatic, :nested_loop, :timeout]` - Timeout or depth limit hit
  - `[:prismatic, :nested_loop, :error]` - Error during execution
  """

  @doc """
  Enter a nested level with context and safety checks
  """
  @callback enter(level :: term(), context :: term()) ::
    {:ok, new_context :: term()} | {:error, reason :: term()}

  @doc """
  Process within the nested level
  """
  @callback process(level :: term(), input :: term(), context :: term()) ::
    {:ok, result :: term()} |
    {:continue, result :: term(), new_context :: term()} |
    {:complete, result :: term()} |
    {:error, reason :: term()}

  @doc """
  Exit the nested level with cleanup
  """
  @callback exit(level :: term(), result :: term(), context :: term()) ::
    {:ok, final_result :: term()} | {:error, reason :: term()}

  @doc """
  Check if execution should continue to deeper level
  """
  @callback should_descend?(level :: term(), context :: term()) :: boolean()

  @doc """
  Handle termination conditions (timeout, depth limit, etc.)
  """
  @callback terminate(level :: term(), reason :: term(), context :: term()) ::
    {:ok, partial_result :: term()} | {:error, reason :: term()}

  @optional_callbacks [should_descend?: 2, terminate: 3]

  defstruct [
    :levels,        # Stack of nested levels
    :context,       # Execution context
    :telemetry,     # Telemetry state
    :circuit_state, # Circuit breaker state
    :depth,         # Current nesting depth
    :max_depth,     # Maximum allowed depth
    :timeout,       # Total timeout for execution
    :started_at     # Start timestamp
  ]

  alias Prismatic.NestedLoop.{Executor, CircuitBreaker, Telemetry}

  @doc """
  Execute a nested loop workflow with unified coordination
  """
  def execute_nested(levels, input, opts \\ []) do
    config = %__MODULE__{
      levels: levels,
      context: build_context(input, opts),
      max_depth: Keyword.get(opts, :max_depth, 10),
      timeout: Keyword.get(opts, :timeout, 30_000),
      depth: 0,
      started_at: System.monotonic_time(:millisecond)
    }

    Executor.execute(config)
  end

  @doc """
  Execute with circuit breaker protection
  """
  def execute_protected(levels, input, opts \\ []) do
    CircuitBreaker.protect(fn ->
      execute_nested(levels, input, opts)
    end, opts)
  end

  @doc """
  Calculate optimal depth based on runtime metrics
  """
  def calculate_optimal_depth(base_depth, context \\ %{}) do
    memory_factor = available_memory_ratio()
    cpu_factor = available_cpu_ratio()

    min(base_depth, round(base_depth * memory_factor * cpu_factor))
  end

  @doc """
  Check if should continue to deeper nested level
  """
  def should_continue?(level, context, opts \\ []) do
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.7)
    max_depth = Keyword.get(opts, :max_depth, 10)

    cond do
      context.depth >= max_depth -> false
      get_confidence(context) < confidence_threshold -> false
      level.skip_remaining? -> false
      true -> true
    end
  end

  defp build_context(input, opts) do
    %{
      input: input,
      opts: opts,
      depth: 0,
      stack: [],
      metrics: %{},
      started_at: System.monotonic_time(:millisecond)
    }
  end

  defp available_memory_ratio() do
    # Simplified - would integrate with :recon or system metrics
    0.8
  end

  defp available_cpu_ratio() do
    # Simplified - would integrate with system monitoring
    0.9
  end

  defp get_confidence(context) do
    # Extract confidence from context metrics
    Map.get(context.metrics, :confidence, 1.0)
  end

  defmacro __using__(opts \\ []) do
    quote do
      @behaviour Prismatic.NestedLoop

      import Prismatic.NestedLoop

      def enter(level, context) do
        emit_telemetry(:enter, level, context)
        {:ok, context}
      end

      def process(level, input, context) do
        # Default processing - can be overridden
        {:continue, input, context}
      end

      def exit(level, result, context) do
        emit_telemetry(:exit, level, context)
        {:ok, result}
      end

      def should_descend?(level, context) do
        Prismatic.NestedLoop.should_continue?(level, context)
      end

      def terminate(level, reason, context) do
        emit_telemetry(:terminate, %{level: level, reason: reason}, context)
        {:error, reason}
      end

      defoverridable [enter: 2, process: 3, exit: 3, should_descend?: 2, terminate: 3]

      defp emit_telemetry(event, metadata, context) do
        Prismatic.NestedLoop.Telemetry.emit(event, metadata, context)
      end
    end
  end
end
