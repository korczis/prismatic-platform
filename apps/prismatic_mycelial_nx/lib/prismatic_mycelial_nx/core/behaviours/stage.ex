defmodule PrismaticMycelialNx.Core.Behaviours.Stage do
  @moduledoc """
  Behaviour for Flow/Broadway stage components.

  Stages are pluggable processing units that can be composed
  into data processing pipelines.

  ## Stage Types

  1. **Producer** - Emits events into the pipeline
  2. **Processor** - Transforms events
  3. **Consumer** - Terminal stage, handles final output
  4. **ProducerConsumer** - Both receives and emits events

  ## Required Callbacks

  - `init/1` - Initialize stage state
  - `handle_message/2` - Process a single message

  ## Optional Callbacks

  - `handle_batch/2` - Process a batch of messages
  - `terminate/2` - Cleanup on shutdown
  - `metrics/1` - Return stage metrics

  ## Broadway Integration

  Stages implementing this behaviour can be used directly
  with Broadway:

      Broadway.start_link(__MODULE__,
        name: MyPipeline,
        producer: [
          module: {MycelialNx.Broadway.Producer.GraphProducer, graph: dag}
        ],
        processors: [
          default: [module: MyStage]
        ]
      )

  ## Flow Integration

  Stages can create Flow.Stage implementations:

      MyStage.to_flow(opts)
      |> Flow.map(&transform/1)

  ## Example Implementation

      defmodule MyProcessor do
        use PrismaticMycelialNx.Core.Behaviours.Stage, type: :processor

        @impl true
        def init(opts) do
          {:ok, %{
            processed_count: 0,
            cache: Keyword.get(opts, :cache)
          }}
        end

        @impl true
        def handle_message(message, context) do
          result = process(message.data)
          updated_context = %{context | processed_count: context.processed_count + 1}
          {:ok, Broadway.Message.update_data(message, fn _ -> result end), updated_context}
        end
      end
  """

  @type t :: module()
  @type message :: Broadway.Message.t() | term()
  @type batch :: [message()]
  @type context :: map()
  @type opts :: keyword()

  @doc """
  Initializes the stage with options.

  ## Parameters

  - `opts` - Keyword list of options

  ## Returns

  - `{:ok, context}` on success
  - `{:error, reason}` on failure
  """
  @callback init(opts()) :: {:ok, context()} | {:error, term()}

  @doc """
  Processes a single message.

  ## Parameters

  - `message` - The message to process
  - `context` - Current stage context

  ## Returns

  - `{:ok, message, context}` - Single output message
  - `{:ok, [message], context}` - Multiple output messages
  - `{:error, reason, context}` - Processing failure
  """
  @callback handle_message(message(), context()) ::
              {:ok, message(), context()}
              | {:ok, [message()], context()}
              | {:error, term(), context()}

  @doc """
  Processes a batch of messages (Broadway batchers).

  ## Parameters

  - `batch` - List of messages
  - `context` - Current stage context

  ## Returns

  - `{:ok, batch, context}` - Processed batch
  - `{:error, reason, context}` - Batch processing failure
  """
  @callback handle_batch(batch(), context()) ::
              {:ok, batch(), context()}
              | {:error, term(), context()}

  @doc """
  Called on stage termination.

  ## Parameters

  - `reason` - Termination reason
  - `context` - Final stage context
  """
  @callback terminate(reason :: term(), context()) :: :ok

  @doc """
  Returns stage metrics for monitoring.

  ## Returns

  Map containing:
  - `:processed` - Messages processed
  - `:errors` - Error count
  - `:latency_ms` - Average latency
  """
  @callback metrics(context()) :: map()

  @optional_callbacks [handle_batch: 2, terminate: 2, metrics: 1]

  @doc """
  Injects default implementations and helper functions when used.

  ## Options

  - `:type` - Stage type (`:producer`, `:processor`, `:consumer`, `:producer_consumer`)
  """
  defmacro __using__(opts) do
    stage_type = Keyword.get(opts, :type, :processor)

    quote do
      @behaviour PrismaticMycelialNx.Core.Behaviours.Stage
      @stage_type unquote(stage_type)

      @impl true
      def handle_batch(batch, context) do
        {results, final_context} =
          Enum.reduce(batch, {[], context}, fn msg, {acc, ctx} ->
            case handle_message(msg, ctx) do
              {:ok, result, new_ctx} -> {[result | acc], new_ctx}
              {:ok, results, new_ctx} when is_list(results) -> {results ++ acc, new_ctx}
              {:error, _reason, new_ctx} -> {acc, new_ctx}
            end
          end)

        {:ok, Enum.reverse(results), final_context}
      end

      @impl true
      def terminate(_reason, _context), do: :ok

      @impl true
      def metrics(context) do
        %{
          processed: Map.get(context, :processed_count, 0),
          errors: Map.get(context, :error_count, 0),
          latency_ms: Map.get(context, :avg_latency_ms, 0)
        }
      end

      @doc """
      Returns the stage type.
      """
      @spec stage_type() :: atom()
      def stage_type, do: @stage_type

      @doc """
      Creates a Flow.Stage from this module.

      ## Options

      - `:stages` - Number of parallel stages
      - `:max_demand` - Maximum demand
      - `:context` - Initial context
      """
      @spec to_flow(keyword()) :: Flow.t()
      def to_flow(opts \\ []) do
        PrismaticMycelialNx.Flow.Stage.create(__MODULE__, opts)
      end

      @doc """
      Creates Broadway processor configuration.

      ## Options

      All options passed to the processor.
      """
      @spec to_broadway_processor(keyword()) :: keyword()
      def to_broadway_processor(opts \\ []) do
        [module: {__MODULE__, opts}]
      end

      defoverridable handle_batch: 2, terminate: 2, metrics: 1
    end
  end
end
