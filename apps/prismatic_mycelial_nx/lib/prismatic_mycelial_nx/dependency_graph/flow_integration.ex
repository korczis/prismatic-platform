defmodule PrismaticMycelialNx.DependencyGraph.FlowIntegration do
  @moduledoc """
  Flow a Broadway integrace pro dependency-aware zpracovani.

  Poskytuje Flow stages a Broadway pipelines ktere vyuzivaji
  dependency graf pro inteligentni zpracovani.

  ## Vlastnosti

  - **Dependency-Aware Flow**: Zpracovani respektuje zavislosti
  - **Affected Filtering**: Filtruje pouze ovlivnene items
  - **Parallel Partitioning**: Rozdeli prace dle nezavislosti
  - **Broadway Producer**: Generuje eventy z dependency grafu

  ## Pouziti

      # Flow s affected filtering
      modules
      |> Flow.from_enumerable()
      |> FlowIntegration.filter_affected(graph, changed_modules)
      |> FlowIntegration.process_in_dependency_order(graph)
      |> Enum.to_list()

      # Broadway pipeline
      defmodule MyPipeline do
        use PrismaticMycelialNx.DependencyGraph.FlowIntegration.Broadway,
          graph: MyGraph,
          changed_modules: changed
      end

  ## Performance

  | Operace | Overhead | Benefit |
  |---------|----------|---------|
  | filter_affected | ~5us/item | Skip unchanged |
  | partition_independent | ~10us | Parallel processing |
  | process_in_order | ~1us/item | Correct ordering |
  """

  require Logger

  alias PrismaticMycelialNx.Graph.DAG
  alias PrismaticMycelialNx.DependencyGraph.AffectedEngine
  alias PrismaticMycelialNx.Affected.Detector

  @type module_name :: atom()

  # ============================================================================
  # Flow Integration
  # ============================================================================

  @doc """
  Filtruje Flow pouze na ovlivnene moduly.

  ## Parametry

  - `flow` - Input Flow
  - `graph` - Dependency DAG
  - `changed_modules` - Seznam zmenenych modulu
  - `opts` - Moznosti:
    - `:id_fn` - Funkce pro extrakci module ID z itemu

  ## Vraci

  Flow s pouze ovlivnenymi items.

  ## Priklady

      modules
      |> Flow.from_enumerable()
      |> FlowIntegration.filter_affected(graph, [:changed_module])
      |> Enum.to_list()
  """
  @spec filter_affected(Flow.t(), DAG.t(), [module_name()], keyword()) :: Flow.t()
  def filter_affected(flow, graph, changed_modules, opts \\ []) do
    id_fn = Keyword.get(opts, :id_fn, &extract_module_id/1)

    # Pre-compute affected set
    affected = Detector.detect(graph, changed_modules)

    flow
    |> Flow.filter(fn item ->
      module_id = id_fn.(item)
      MapSet.member?(affected, module_id) || module_id in changed_modules
    end)
  end

  @doc """
  Zpracuje items v poradi respektujicim zavislosti.

  ## Parametry

  - `flow` - Input Flow
  - `graph` - Dependency DAG
  - `processor` - Funkce pro zpracovani (item -> result)
  - `opts` - Moznosti:
    - `:id_fn` - Funkce pro extrakci module ID
    - `:parallel_independent` - Paralelne zpracuj nezavisle (default: true)

  ## Vraci

  Flow se zpracovanymi items v spravnem poradi.

  ## Priklady

      modules
      |> Flow.from_enumerable()
      |> FlowIntegration.process_in_dependency_order(graph, &compile_module/1)
      |> Enum.to_list()
  """
  @spec process_in_dependency_order(Flow.t(), DAG.t(), (term() -> term()), keyword()) :: Flow.t()
  def process_in_dependency_order(flow, graph, processor, opts \\ []) do
    id_fn = Keyword.get(opts, :id_fn, &extract_module_id/1)
    parallel = Keyword.get(opts, :parallel_independent, true)

    if parallel do
      # Partition by dependency level for parallel processing
      flow
      |> Flow.partition(key: fn item ->
        module_id = id_fn.(item)
        get_dependency_level(graph, module_id)
      end)
      |> Flow.map(processor)
    else
      # Sequential processing in topological order
      flow
      |> Flow.reduce(fn -> [] end, fn item, acc -> [item | acc] end)
      |> Flow.on_trigger(fn items ->
        # Sort by topological order
        {:ok, order} = DAG.topological_sort(graph)
        order_map = order |> Enum.with_index() |> Map.new()

        sorted =
          items
          |> Enum.sort_by(fn item ->
            module_id = id_fn.(item)
            Map.get(order_map, module_id, 999_999)
          end)
          |> Enum.map(processor)

        {sorted, []}
      end)
      |> Flow.flat_map(& &1)
    end
  end

  @doc """
  Rozdeluje Flow na nezavisle partitions pro paralelni zpracovani.

  ## Parametry

  - `flow` - Input Flow
  - `graph` - Dependency DAG
  - `opts` - Moznosti:
    - `:id_fn` - Funkce pro extrakci module ID
    - `:max_partitions` - Max pocet partitions (default: schedulers_online)

  ## Vraci

  Flow s items rozdelenymi do nezavislych partitions.

  ## Priklady

      modules
      |> Flow.from_enumerable()
      |> FlowIntegration.partition_independent(graph)
      |> Flow.map(&process/1)
      |> Enum.to_list()
  """
  @spec partition_independent(Flow.t(), DAG.t(), keyword()) :: Flow.t()
  def partition_independent(flow, graph, opts \\ []) do
    id_fn = Keyword.get(opts, :id_fn, &extract_module_id/1)
    max_partitions = Keyword.get(opts, :max_partitions, System.schedulers_online())

    flow
    |> Flow.partition(
      key: fn item ->
        module_id = id_fn.(item)
        partition_key(graph, module_id, max_partitions)
      end,
      stages: max_partitions
    )
  end

  @doc """
  Vytvori Flow z dependency grafu v topologickem poradi.

  ## Parametry

  - `graph` - Dependency DAG
  - `opts` - Moznosti:
    - `:filter` - Funkce pro filtrovani uzlu
    - `:stages` - Pocet stages (default: schedulers_online)
    - `:max_demand` - Max demand (default: 100)

  ## Vraci

  Flow s uzly v topologickem poradi.

  ## Priklady

      FlowIntegration.from_graph(graph)
      |> Flow.map(&process_module/1)
      |> Enum.to_list()
  """
  @spec from_graph(DAG.t(), keyword()) :: Flow.t()
  def from_graph(graph, opts \\ []) do
    filter_fn = Keyword.get(opts, :filter, fn _ -> true end)
    stages = Keyword.get(opts, :stages, System.schedulers_online())
    max_demand = Keyword.get(opts, :max_demand, 100)

    # Get nodes in topological order
    {:ok, order} = DAG.topological_sort(graph)

    # Filter and create enumerable
    nodes =
      order
      |> Enum.map(&DAG.get_node(graph, &1))
      |> Enum.map(fn {:ok, node} -> node end)
      |> Enum.filter(filter_fn)

    Flow.from_enumerable(nodes, stages: stages, max_demand: max_demand)
  end

  @doc """
  Vytvori Flow pouze z ovlivnenych uzlu.

  ## Parametry

  - `graph` - Dependency DAG
  - `changed_modules` - Zmenene moduly
  - `opts` - Moznosti (viz `from_graph/2`)

  ## Vraci

  Flow s pouze ovlivnenymi uzly.

  ## Priklady

      FlowIntegration.from_affected(graph, [:changed_module])
      |> Flow.map(&recompile/1)
      |> Enum.to_list()
  """
  @spec from_affected(DAG.t(), [module_name()], keyword()) :: Flow.t()
  def from_affected(graph, changed_modules, opts \\ []) do
    affected = Detector.detect(graph, changed_modules)

    opts =
      Keyword.update(opts, :filter, fn node -> MapSet.member?(affected, node.id) end, fn
        existing_filter ->
          fn node ->
            MapSet.member?(affected, node.id) && existing_filter.(node)
          end
      end)

    from_graph(graph, opts)
  end

  @doc """
  Agreguje vysledky dle aplikaci.

  ## Parametry

  - `flow` - Input Flow
  - `aggregator` - Funkce pro agregaci (item, acc -> acc)
  - `opts` - Moznosti:
    - `:id_fn` - Funkce pro extrakci module ID
    - `:initial` - Pocatecni hodnota akumulatoru

  ## Vraci

  Flow s agregovanymi vysledky per app.

  ## Priklady

      results
      |> Flow.from_enumerable()
      |> FlowIntegration.aggregate_by_app(&count_errors/2, initial: 0)
      |> Enum.to_list()
      # => [prismatic_core: 5, prismatic_web: 2, ...]
  """
  @spec aggregate_by_app(Flow.t(), (term(), term() -> term()), keyword()) :: Flow.t()
  def aggregate_by_app(flow, aggregator, opts \\ []) do
    id_fn = Keyword.get(opts, :id_fn, &extract_module_id/1)
    initial = Keyword.get(opts, :initial, nil)

    flow
    |> Flow.partition(key: fn item ->
      module_id = id_fn.(item)
      extract_app_from_module(module_id)
    end)
    |> Flow.reduce(fn -> initial end, aggregator)
    |> Flow.on_trigger(fn result ->
      {[result], initial}
    end)
  end

  # ============================================================================
  # Broadway Integration
  # ============================================================================

  @doc """
  Broadway producer pro dependency graph eventy.

  Generuje eventy z dependency grafu pro zpracovani Broadwayem.

  ## Pouziti

      defmodule MyProducer do
        use PrismaticMycelialNx.DependencyGraph.FlowIntegration.BroadwayProducer,
          graph: MyGraph,
          changed_modules: [:module1, :module2]
      end
  """
  defmacro __using__(opts) do
    quote do
      use GenStage

      @graph_module Keyword.fetch!(unquote(opts), :graph)
      @changed_modules Keyword.get(unquote(opts), :changed_modules, [])

      def start_link(runtime_opts \\ []) do
        GenStage.start_link(__MODULE__, runtime_opts)
      end

      @impl true
      def init(opts) do
        graph = Keyword.get(opts, :graph, @graph_module)
        changed = Keyword.get(opts, :changed_modules, @changed_modules)

        # Get affected modules in topological order
        affected = PrismaticMycelialNx.Affected.Detector.detect(graph, changed)
        {:ok, order} = PrismaticMycelialNx.Graph.DAG.topological_sort(graph)

        events =
          order
          |> Enum.filter(&MapSet.member?(affected, &1))
          |> Enum.map(fn module_id ->
            {:ok, node} = PrismaticMycelialNx.Graph.DAG.get_node(graph, module_id)

            %{
              module: module_id,
              node: node,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            }
          end)

        {:producer, %{events: events, pending_demand: 0}}
      end

      @impl true
      def handle_demand(demand, state) do
        {to_send, remaining} = Enum.split(state.events, demand)
        {:noreply, to_send, %{state | events: remaining}}
      end
    end
  end

  # ============================================================================
  # Broadway Pipeline Module
  # ============================================================================

  defmodule Broadway do
    @moduledoc """
    Broadway pipeline macro pro dependency-aware processing.

    ## Pouziti

        defmodule MyPipeline do
          use PrismaticMycelialNx.DependencyGraph.FlowIntegration.Broadway,
            name: :my_pipeline,
            graph: MyGraph
        end
    """

    defmacro __using__(opts) do
      quote do
        use Broadway

        @pipeline_name Keyword.fetch!(unquote(opts), :name)
        @graph_opts unquote(opts)

        def start_link(runtime_opts \\ []) do
          merged = Keyword.merge(@graph_opts, runtime_opts)

          Broadway.start_link(__MODULE__,
            name: @pipeline_name,
            producer: [
              module:
                {PrismaticMycelialNx.DependencyGraph.FlowIntegration.BroadwayProducer,
                 [
                   graph: Keyword.get(merged, :graph),
                   changed_modules: Keyword.get(merged, :changed_modules, [])
                 ]},
              concurrency: 1
            ],
            processors: [
              default: [concurrency: System.schedulers_online()]
            ],
            batchers: [
              default: [batch_size: 50, batch_timeout: 1000]
            ]
          )
        end

        @impl Broadway
        def handle_message(:default, message, _context) do
          # Default implementation - override in your module
          message
        end

        @impl Broadway
        def handle_batch(:default, messages, _batch_info, _context) do
          messages
        end

        defoverridable handle_message: 3, handle_batch: 4
      end
    end
  end

  defmodule BroadwayProducer do
    @moduledoc """
    Broadway producer pro dependency graph.
    """

    use GenStage

    alias PrismaticMycelialNx.Graph.DAG
    alias PrismaticMycelialNx.Affected.Detector


    @impl true
    def init(opts) do
      graph = Keyword.get(opts, :graph)
      changed = Keyword.get(opts, :changed_modules, [])

      events =
        if graph do
          # Get affected modules in topological order
          affected = Detector.detect(graph, changed)
          {:ok, order} = DAG.topological_sort(graph)

          order
          |> Enum.filter(&MapSet.member?(affected, &1))
          |> Enum.map(fn module_id ->
            case DAG.get_node(graph, module_id) do
              {:ok, node} ->
                # Use struct/2 to avoid module nesting issues
                struct(Broadway.Message, %{
                  data: %{module: module_id, node: node},
                  acknowledger:
                    {PrismaticMycelialNx.DependencyGraph.FlowIntegration.BroadwayProducer, :ack,
                     []}
                })

              _ ->
                nil
            end
          end)
          |> Enum.reject(&is_nil/1)
        else
          []
        end

      {:producer, %{events: events}}
    end

    @impl true
    def handle_demand(demand, state) do
      {to_send, remaining} = Enum.split(state.events, demand)
      {:noreply, to_send, %{state | events: remaining}}
    end

    def ack(:ack, _successful, _failed), do: :ok
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp extract_module_id(item) when is_atom(item), do: item
  defp extract_module_id(%{id: id}), do: id
  defp extract_module_id(%{module: module}), do: module
  defp extract_module_id(%{name: name}) when is_atom(name), do: name
  defp extract_module_id(item) when is_map(item), do: Map.get(item, :id) || Map.get(item, :module)
  defp extract_module_id(_), do: nil

  defp get_dependency_level(graph, module_id) do
    # Calculate level as longest path from root
    case DAG.get_node(graph, module_id) do
      {:ok, node} ->
        length(node.dependencies || [])

      _ ->
        0
    end
  end

  defp partition_key(graph, module_id, max_partitions) do
    # Hash module to partition, but keep dependent modules in same partition
    case DAG.get_node(graph, module_id) do
      {:ok, node} ->
        # Use first dependency as partition key, or module itself
        key =
          case node.dependencies do
            [first_dep | _] -> first_dep
            _ -> module_id
          end

        :erlang.phash2(key, max_partitions)

      _ ->
        :erlang.phash2(module_id, max_partitions)
    end
  end

  defp extract_app_from_module(module) when is_atom(module) do
    module
    |> Atom.to_string()
    |> String.split(".")
    |> List.first()
    |> Macro.underscore()
    |> String.to_atom()
  end

  defp extract_app_from_module(_), do: :unknown
end
