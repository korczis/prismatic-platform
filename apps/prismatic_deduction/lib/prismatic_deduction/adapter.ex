defmodule PrismaticDeduction.Adapter do
  @moduledoc """
  Behaviour for integrating external data sources with the deduction system.

  This adapter pattern enables the deduction engine to work with data from
  various sources while maintaining clean separation of concerns. Adapters
  translate external data formats into the internal Claim and Relation structures.

  ## Evolution Architecture

  This behaviour is designed for seamless integration with:
  - Decision Integrity Layer (DIL) - via DIL data adapters
  - PrismaticBlackboard - via memory frame adapters
  - PrismaticStorageCore - via canonical data adapters
  - External knowledge graphs - via graph adapters

  ## Implementation Examples

      defmodule MyDILAdapter do
        @behaviour PrismaticDeduction.Adapter

        def to_claim(%DIL.Assertion{} = assertion) do
          {:ok, PrismaticDeduction.Claim.new!(%{
            id: assertion.id,
            subject: assertion.entity,
            predicate: assertion.property,
            object: assertion.value,
            confidence: assertion.confidence,
            scope: assertion.context
          })}
        end

        def to_relations(%DIL.Assertion{} = assertion, graph) do
          # Convert DIL dependency relationships to deduction relations
          for dep <- assertion.dependencies do
            PrismaticDeduction.Relation.new!(%{
              from_id: assertion.id,
              to_id: dep.id,
              type: :requires,
              weight: dep.strength
            })
          end
        end
      end

  ## Blackboard Integration Example

      defmodule BlackboardAdapter do
        @behaviour PrismaticDeduction.Adapter

        def to_claim(%{type: "finding", content: %{assertion: data}} = frame) do
          {:ok, PrismaticDeduction.Claim.new!(%{
            id: frame.id,
            subject: data.subject,
            predicate: data.predicate,
            object: data.object,
            confidence: frame.metadata[:confidence] || 1.0,
            scope: frame.metadata[:session_id] || :global
          })}
        end

        def to_relations(frame, graph) do
          # Extract implicit relationships from blackboard metadata
          case frame.metadata[:relationships] do
            nil -> []
            relationships ->
              for rel <- relationships do
                PrismaticDeduction.Relation.new!(%{
                  from_id: frame.id,
                  to_id: rel.target,
                  type: rel.type,
                  weight: rel.strength || 1.0
                })
              end
          end
        end
      end
  """

  alias PrismaticDeduction.{Claim, Graph, Relation}

  @doc """
  Converts external data into a Claim structure.

  This function should handle validation and transformation of external
  data formats into the internal Claim representation.

  ## Parameters

  - `data`: External data in any format

  ## Returns

  - `{:ok, claim}` on successful conversion
  - `{:error, reason}` on conversion failure

  ## Examples

      iex> adapter.to_claim(%{entity: "alice", property: "age", value: 25})
      {:ok, %PrismaticDeduction.Claim{...}}

      iex> adapter.to_claim(%{invalid: "data"})
      {:error, :missing_required_fields}
  """
  @callback to_claim(term()) :: {:ok, Claim.t()} | {:error, term()}

  @doc """
  Extracts relations from external data within the context of a graph.

  This function should identify and create relationships between the
  current data element and existing claims in the graph.

  ## Parameters

  - `data`: External data element
  - `graph`: Current deduction graph for context

  ## Returns

  List of Relation structures representing discovered relationships.

  ## Examples

      iex> adapter.to_relations(data, graph)
      [%PrismaticDeduction.Relation{from_id: "c1", to_id: "c2", type: :implies}]

      iex> adapter.to_relations(simple_data, empty_graph)
      []
  """
  @callback to_relations(term(), Graph.t()) :: [Relation.t()]

  @doc """
  Optional callback for batch processing external data sources.

  Adapters can implement this for efficient processing of large datasets.
  Default implementation processes items individually.

  ## Parameters

  - `data_items`: List of external data items
  - `graph`: Current deduction graph

  ## Returns

  - `{:ok, {updated_graph, new_relations}}` on success
  - `{:error, reason}` on failure
  """
  @callback batch_convert(list(), Graph.t()) ::
              {:ok, {Graph.t(), [Relation.t()]}} | {:error, term()}

  @doc """
  Optional callback for adapter-specific configuration validation.

  ## Parameters

  - `config`: Adapter configuration map

  ## Returns

  - `:ok` if configuration is valid
  - `{:error, reason}` if configuration is invalid
  """
  @callback validate_config(map()) :: :ok | {:error, term()}

  @doc """
  Optional callback for adapter metadata and capabilities.

  ## Returns

  Map containing adapter information:
  - `:name` - Adapter name
  - `:version` - Adapter version
  - `:supported_formats` - List of supported data formats
  - `:capabilities` - List of adapter capabilities
  """
  @callback adapter_info() :: map()

  # Default implementations

  defmacro __using__(_opts) do
    quote do
      @behaviour PrismaticDeduction.Adapter

      @doc """
      Default batch conversion implementation.
      Processes items individually using to_claim/1 and to_relations/2.
      """
      def batch_convert(data_items, %Graph{} = graph) do
        {updated_graph, all_relations} =
          Enum.reduce(data_items, {graph, []}, fn item, {acc_graph, acc_relations} ->
            case to_claim(item) do
              {:ok, claim} ->
                new_graph = Graph.put_claim(acc_graph, claim)
                new_relations = to_relations(item, new_graph)
                {new_graph, acc_relations ++ new_relations}

              {:error, _reason} ->
                # Skip invalid items in batch processing
                {acc_graph, acc_relations}
            end
          end)

        # Add all relations to the graph
        final_graph =
          Enum.reduce(all_relations, updated_graph, fn relation, acc_graph ->
            case Graph.put_relation(acc_graph, relation) do
              {:ok, new_graph} -> new_graph
              # Skip invalid relations
              {:error, _} -> acc_graph
            end
          end)

        {:ok, {final_graph, all_relations}}
      end

      @doc """
      Default configuration validation - accepts any configuration.
      Override for adapter-specific validation.
      """
      def validate_config(_config), do: :ok

      @doc """
      Default adapter information.
      Override to provide specific adapter details.
      """
      def adapter_info do
        %{
          name: __MODULE__,
          version: "1.0.0",
          supported_formats: [:generic],
          capabilities: [:basic_conversion]
        }
      end

      defoverridable batch_convert: 2, validate_config: 1, adapter_info: 0
    end
  end

  @doc """
  Convenience function to apply an adapter to a single data item.

  ## Examples

      iex> PrismaticDeduction.Adapter.convert(MyAdapter, data, graph)
      {:ok, {updated_graph, [relation1, relation2]}}
  """
  @spec convert(module(), term(), Graph.t()) ::
          {:ok, {Graph.t(), [Relation.t()]}} | {:error, term()}
  def convert(adapter_module, data, %Graph{} = graph) do
    with {:ok, claim} <- adapter_module.to_claim(data) do
      updated_graph = Graph.put_claim(graph, claim)
      relations = adapter_module.to_relations(data, updated_graph)

      final_graph =
        Enum.reduce(relations, updated_graph, fn relation, acc_graph ->
          case Graph.put_relation(acc_graph, relation) do
            {:ok, new_graph} -> new_graph
            {:error, _} -> acc_graph
          end
        end)

      {:ok, {final_graph, relations}}
    end
  end

  @doc """
  Registers an adapter for future use.

  This function can be used by applications to register adapters
  for specific data types or sources.
  """
  @spec register_adapter(atom(), module()) :: :ok
  def register_adapter(adapter_name, adapter_module) do
    # Store in process dictionary for now
    # In production, this could use ETS or a registry
    Process.put({:adapter_registry, adapter_name}, adapter_module)
    :ok
  end

  @doc """
  Retrieves a registered adapter by name.
  """
  @spec get_adapter(atom()) :: {:ok, module()} | {:error, :not_found}
  def get_adapter(adapter_name) do
    case Process.get({:adapter_registry, adapter_name}) do
      nil -> {:error, :not_found}
      adapter_module -> {:ok, adapter_module}
    end
  end

  @doc """
  Lists all registered adapters.
  """
  @spec list_adapters() :: [atom()]
  def list_adapters do
    Process.get()
    |> Enum.filter(fn
      {{:adapter_registry, _name}, _module} -> true
      _ -> false
    end)
    |> Enum.map(fn {{:adapter_registry, name}, _module} -> name end)
  end
end
