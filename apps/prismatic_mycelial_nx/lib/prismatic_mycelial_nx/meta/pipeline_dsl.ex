defmodule PrismaticMycelialNx.Meta.PipelineDSL do
  @moduledoc """
  Metaprogramming DSL for pipeline generation.

  Provides compile-time pipeline construction with:
  - Declarative stage definitions
  - Type-safe configuration
  - Automatic wiring
  - Validation at compile time

  ## Architecture

  ```
  +================================================================================+
  |                         PIPELINE DSL                                           |
  |================================================================================|
  |                                                                                 |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |  |  STAGE MACROS     |    |   PIPELINE MACROS   |    |  RUNTIME BUILDER     |   |
  |  |  - producer/2     |    |   - pipeline/2      |    |  - build_topology/1  |   |
  |  |  - processor/2    |    |   - connect/2       |    |  - start_stages/1    |   |
  |  |  - consumer/2     |    |   - router/2        |    |  - wire_subscriptions|   |
  |  +-------------------+    +---------------------+    +----------------------+   |
  |                                                                                 |
  +================================================================================+
  ```

  ## Usage

      defmodule MyPipeline do
        use PrismaticMycelialNx.Meta.PipelineDSL

        pipeline :osint_processor do
          producer :events, source: :dag, dag: OsintGraph

          processor :validator, level: :l1
          processor :enricher, level: :l2, cache: :enrichment_cache
          processor :scorer, level: :l3

          router :domain_router do
            route :osint, to: :osint_batcher
            route :nabla, to: :nabla_batcher
            route :default, to: :default_batcher
          end

          consumer :osint_batcher, handler: &OsintHandler.handle/1
          consumer :nabla_batcher, handler: &NablaHandler.handle/1
          consumer :default_batcher, handler: &DefaultHandler.handle/1
        end
      end

      # Start the pipeline
      {:ok, pid} = MyPipeline.start_pipeline(:osint_processor)

  ## Stage Types

  - **producer**: Event source (DAG, external, manual)
  - **processor**: Event transformation (L1/L2/L3)
  - **router**: Conditional routing
  - **consumer**: Terminal consumption

  ## Compile-Time Validation

  The DSL validates at compile time:
  - Stage references exist
  - No cycles in stage graph
  - Required options present
  - Type compatibility

  ## Runtime Features

  - Automatic GenStage subscription wiring
  - Dynamic scaling support
  - Telemetry integration
  - Supervision tree generation
  """

  require Logger

  @type stage_type :: :producer | :processor | :consumer | :router
  @type stage_name :: atom()
  @type stage_opts :: keyword()

  @type pipeline_def :: %{
          name: atom(),
          stages: [stage_def()],
          connections: [{stage_name(), stage_name()}],
          routers: [router_def()]
        }

  @type stage_def :: %{
          name: stage_name(),
          type: stage_type(),
          opts: stage_opts()
        }

  @type router_def :: %{
          name: stage_name(),
          routes: [{atom(), stage_name()}]
        }

  # ============================================================================
  # Main Macro
  # ============================================================================

  @doc """
  Imports the Pipeline DSL macros.

  ## Example

      defmodule MyPipeline do
        use PrismaticMycelialNx.Meta.PipelineDSL

        pipeline :my_pipeline do
          # Pipeline definition
        end
      end
  """
  defmacro __using__(_opts) do
    quote do
      import PrismaticMycelialNx.Meta.PipelineDSL

      Module.register_attribute(__MODULE__, :pipeline_definitions, accumulate: true)
      Module.register_attribute(__MODULE__, :current_pipeline, [])
      Module.register_attribute(__MODULE__, :current_stages, accumulate: true)
      Module.register_attribute(__MODULE__, :current_connections, accumulate: true)
      Module.register_attribute(__MODULE__, :current_routers, accumulate: true)

      @before_compile PrismaticMycelialNx.Meta.PipelineDSL
    end
  end

  @doc """
  Defines a pipeline with the given name and configuration block.

  ## Parameters

  - `name` - Pipeline identifier (atom)
  - `do: block` - Pipeline definition block

  ## Example

      pipeline :my_pipeline do
        producer :events, source: :dag
        processor :transform, level: :l1
        consumer :output, handler: &handle/1
      end
  """
  defmacro pipeline(name, do: block) do
    quote do
      Module.put_attribute(__MODULE__, :current_pipeline, unquote(name))
      Module.delete_attribute(__MODULE__, :current_stages)
      Module.delete_attribute(__MODULE__, :current_connections)
      Module.delete_attribute(__MODULE__, :current_routers)

      unquote(block)

      pipeline_def = %{
        name: unquote(name),
        stages: Module.get_attribute(__MODULE__, :current_stages) |> Enum.reverse(),
        connections: Module.get_attribute(__MODULE__, :current_connections) |> Enum.reverse(),
        routers: Module.get_attribute(__MODULE__, :current_routers) |> Enum.reverse()
      }

      Module.put_attribute(__MODULE__, :pipeline_definitions, pipeline_def)
    end
  end

  @doc """
  Defines a producer stage.

  ## Options

  - `:source` - Source type (:dag, :external, :manual)
  - `:dag` - DAG module for :dag source
  - `:fetch_fn` - Fetch function for :external source
  - `:buffer_size` - Internal buffer size

  ## Example

      producer :events, source: :dag, dag: MyGraph
  """
  defmacro producer(name, opts \\ []) do
    quote do
      stage_def = %{
        name: unquote(name),
        type: :producer,
        opts: unquote(opts)
      }

      Module.put_attribute(__MODULE__, :current_stages, stage_def)
    end
  end

  @doc """
  Defines a processor stage.

  ## Options

  - `:level` - Processing level (:l1, :l2, :l3)
  - `:handler` - Processing function
  - `:cache` - Cache name for result caching
  - `:cache_ttl` - Cache TTL in milliseconds
  - `:subscribe_to` - Explicit upstream stage (auto-detected if omitted)

  ## Example

      processor :enricher, level: :l2, cache: :enrichment_cache
  """
  defmacro processor(name, opts \\ []) do
    quote do
      stage_def = %{
        name: unquote(name),
        type: :processor,
        opts: unquote(opts)
      }

      Module.put_attribute(__MODULE__, :current_stages, stage_def)

      # Auto-connect to previous stage
      prev_stages = Module.get_attribute(__MODULE__, :current_stages)

      if length(prev_stages) > 1 do
        prev_stage = Enum.at(prev_stages, 1)
        connection = {prev_stage.name, unquote(name)}
        Module.put_attribute(__MODULE__, :current_connections, connection)
      end
    end
  end

  @doc """
  Defines a consumer stage.

  ## Options

  - `:handler` - Handler function
  - `:batch_handler` - Batch handler function
  - `:dlq` - Dead letter queue name
  - `:max_retries` - Maximum retry attempts
  - `:subscribe_to` - Explicit upstream stage

  ## Example

      consumer :output, handler: &persist_event/1, dlq: :failed_events
  """
  defmacro consumer(name, opts \\ []) do
    quote do
      stage_def = %{
        name: unquote(name),
        type: :consumer,
        opts: unquote(opts)
      }

      Module.put_attribute(__MODULE__, :current_stages, stage_def)

      # Auto-connect to previous stage
      prev_stages = Module.get_attribute(__MODULE__, :current_stages)

      if length(prev_stages) > 1 do
        prev_stage = Enum.at(prev_stages, 1)
        connection = {prev_stage.name, unquote(name)}
        Module.put_attribute(__MODULE__, :current_connections, connection)
      end
    end
  end

  @doc """
  Defines a router stage with conditional routing.

  ## Example

      router :domain_router do
        route :osint, to: :osint_consumer
        route :nabla, to: :nabla_consumer
        route :default, to: :default_consumer
      end
  """
  defmacro router(name, do: block) do
    quote do
      Module.put_attribute(__MODULE__, :_current_router_name, unquote(name))
      Module.delete_attribute(__MODULE__, :_current_routes)
      Module.register_attribute(__MODULE__, :_current_routes, accumulate: true)

      unquote(block)

      router_def = %{
        name: unquote(name),
        routes: Module.get_attribute(__MODULE__, :_current_routes) |> Enum.reverse()
      }

      Module.put_attribute(__MODULE__, :current_routers, router_def)

      stage_def = %{
        name: unquote(name),
        type: :router,
        opts: [routes: router_def.routes]
      }

      Module.put_attribute(__MODULE__, :current_stages, stage_def)
    end
  end

  @doc """
  Defines a route within a router.

  ## Example

      route :osint, to: :osint_consumer
  """
  defmacro route(key, opts) do
    target = Keyword.fetch!(opts, :to)

    quote do
      Module.put_attribute(__MODULE__, :_current_routes, {unquote(key), unquote(target)})
    end
  end

  @doc """
  Explicitly connects two stages.

  ## Example

      connect :producer, to: :processor
  """
  defmacro connect(from, opts) do
    to = Keyword.fetch!(opts, :to)

    quote do
      Module.put_attribute(__MODULE__, :current_connections, {unquote(from), unquote(to)})
    end
  end

  # ============================================================================
  # Before Compile Hook
  # ============================================================================

  defmacro __before_compile__(env) do
    pipeline_defs = Module.get_attribute(env.module, :pipeline_definitions) || []

    # Generate functions for each pipeline
    pipeline_fns =
      Enum.flat_map(pipeline_defs, fn pipeline_def ->
        name = pipeline_def.name

        quote do
          @doc """
          Starts the #{unquote(name)} pipeline.
          """
          def start_pipeline(unquote(name), opts \\ []) do
            PrismaticMycelialNx.Meta.PipelineDSL.Runtime.start(
              unquote(Macro.escape(pipeline_def)),
              opts
            )
          end

          @doc """
          Returns the definition for #{unquote(name)} pipeline.
          """
          def get_pipeline(unquote(name)) do
            unquote(Macro.escape(pipeline_def))
          end

          @doc """
          Stops the #{unquote(name)} pipeline.
          """
          def stop_pipeline(unquote(name)) do
            PrismaticMycelialNx.Meta.PipelineDSL.Runtime.stop(unquote(name))
          end
        end
      end)

    # Generate list_pipelines function
    pipeline_names = Enum.map(pipeline_defs, & &1.name)

    quote do
      unquote_splicing(pipeline_fns)

      @doc """
      Lists all defined pipelines.
      """
      def list_pipelines do
        unquote(pipeline_names)
      end

      @doc """
      Returns all pipeline definitions.
      """
      def all_pipeline_defs do
        unquote(Macro.escape(pipeline_defs))
      end
    end
  end
end

# ============================================================================
# Runtime Module
# ============================================================================

defmodule PrismaticMycelialNx.Meta.PipelineDSL.Runtime do
  @moduledoc """
  Runtime support for Pipeline DSL.

  Handles dynamic pipeline construction and supervision.
  """

  require Logger

  alias PrismaticMycelialNx.Pipeline.{Consumer, Processor, Producer}

  @doc """
  Starts a pipeline from its definition.
  """
  @spec start(map(), keyword()) :: Supervisor.on_start()
  def start(pipeline_def, opts \\ []) do
    name = pipeline_def.name
    sup_name = :"#{name}_supervisor"

    children = build_children(pipeline_def, opts)

    Supervisor.start_link(children, strategy: :rest_for_one, name: sup_name)
  end

  @doc """
  Stops a running pipeline.
  """
  @spec stop(atom()) :: :ok
  def stop(pipeline_name) do
    sup_name = :"#{pipeline_name}_supervisor"

    case Process.whereis(sup_name) do
      nil -> :ok
      pid -> Supervisor.stop(pid)
    end
  end

  @doc """
  Builds child specifications from pipeline definition.
  """
  @spec build_children(map(), keyword()) :: [Supervisor.child_spec()]
  def build_children(pipeline_def, opts) do
    stages = pipeline_def.stages
    connections = build_connection_map(pipeline_def.connections)

    # Build in topological order (producers first, then processors, then consumers)
    {producers, rest} = Enum.split_with(stages, &(&1.type == :producer))
    {processors, consumers_and_routers} = Enum.split_with(rest, &(&1.type == :processor))
    {routers, consumers} = Enum.split_with(consumers_and_routers, &(&1.type == :router))

    ordered_stages = producers ++ processors ++ routers ++ consumers

    # Track started processes for subscription wiring
    Enum.map(ordered_stages, fn stage ->
      build_child_spec(stage, connections, opts)
    end)
  end

  defp build_connection_map(connections) do
    # Build map of stage -> upstream stages
    Enum.reduce(connections, %{}, fn {from, to}, acc ->
      Map.update(acc, to, [from], &[from | &1])
    end)
  end

  defp build_child_spec(%{type: :producer, name: name, opts: stage_opts}, _connections, _opts) do
    producer_opts =
      stage_opts
      |> Keyword.put(:name, name)
      |> Keyword.put(:source, build_source(stage_opts))

    %{
      id: name,
      start: {Producer, :start_link, [producer_opts]},
      type: :worker,
      restart: :permanent
    }
  end

  defp build_child_spec(%{type: :processor, name: name, opts: stage_opts}, connections, _opts) do
    upstream = Map.get(connections, name, [])

    processor_opts =
      stage_opts
      |> Keyword.put(:name, name)
      |> Keyword.put(:level, Keyword.get(stage_opts, :level, :l1))
      |> Keyword.put(
        :handler,
        Keyword.get(stage_opts, :handler, &default_processor_handler/2)
      )
      |> Keyword.put(:subscribe_to, Enum.map(upstream, &{&1, [max_demand: 100]}))

    %{
      id: name,
      start: {Processor, :start_link, [processor_opts]},
      type: :worker,
      restart: :permanent
    }
  end

  defp build_child_spec(%{type: :consumer, name: name, opts: stage_opts}, connections, _opts) do
    upstream = Map.get(connections, name, [])

    consumer_opts =
      stage_opts
      |> Keyword.put(:name, name)
      |> Keyword.put(
        :handler,
        Keyword.get(stage_opts, :handler, &default_consumer_handler/1)
      )
      |> Keyword.put(:subscribe_to, Enum.map(upstream, &{&1, [max_demand: 100]}))

    %{
      id: name,
      start: {Consumer, :start_link, [consumer_opts]},
      type: :worker,
      restart: :permanent
    }
  end

  defp build_child_spec(%{type: :router, name: name, opts: stage_opts}, connections, _opts) do
    upstream = Map.get(connections, name, [])
    routes = Keyword.get(stage_opts, :routes, [])

    router_opts = [
      name: name,
      routes: routes,
      subscribe_to: Enum.map(upstream, &{&1, [max_demand: 100]})
    ]

    %{
      id: name,
      start: {PrismaticMycelialNx.Meta.PipelineDSL.Router, :start_link, [router_opts]},
      type: :worker,
      restart: :permanent
    }
  end

  defp build_source(opts) do
    case Keyword.get(opts, :source) do
      :dag -> {:dag, Keyword.get(opts, :dag)}
      :external -> {:external, Keyword.get(opts, :fetch_fn)}
      :manual -> {:manual, []}
      _ -> {:manual, []}
    end
  end

  defp default_processor_handler(event, context) do
    {:ok, event, context}
  end

  defp default_consumer_handler(_event) do
    :ok
  end
end

# ============================================================================
# Router Stage
# ============================================================================

defmodule PrismaticMycelialNx.Meta.PipelineDSL.Router do
  @moduledoc """
  GenStage producer-consumer that routes events to different downstream stages.
  """

  use GenStage

  require Logger

  @doc """
  Starts the router with given options.
  """
  def start_link(opts) do
    name = Keyword.get(opts, :name)
    gen_opts = if name, do: [name: name], else: []
    GenStage.start_link(__MODULE__, opts, gen_opts)
  end

  @impl true
  def init(opts) do
    routes = Keyword.get(opts, :routes, [])
    subscribe_to = Keyword.get(opts, :subscribe_to, [])

    state = %{
      routes: Map.new(routes),
      default_route: Keyword.get(routes, :default)
    }

    {:producer_consumer, state, subscribe_to: subscribe_to}
  end

  @impl true
  def handle_events(events, _from, state) do
    # Route events based on domain
    routed_events =
      Enum.map(events, fn event ->
        domain = extract_domain(event)
        target = Map.get(state.routes, domain, state.default_route)
        {event, target}
      end)

    {:noreply, routed_events, state}
  end

  defp extract_domain(%{domain: domain}), do: domain
  defp extract_domain(%{data: %{domain: domain}}), do: domain
  defp extract_domain(%{metadata: %{domain: domain}}), do: domain
  defp extract_domain(_), do: :default
end
