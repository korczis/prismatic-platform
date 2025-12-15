defmodule Prismatic.Evidence.Ingestor do
  @moduledoc """
  Evidence Ingestor behaviour and generic pipeline for normalizing OSINT data into Evidence Graph.

  ## Overview

  This module provides:
  1. **Behaviour definition** - Contract for OSINT adapter → Evidence Node mapping
  2. **Generic pipeline** - Common ingest flow with validation and error handling
  3. **Confidence calculation** - Source-based confidence scoring
  4. **Entity deduplication** - Prevention of duplicate nodes

  ## Architecture

  ```
  OSINT Query → Raw Data → Ingestor → Evidence Nodes → Graph.append_node → Evidence Vault
                                    ↓
                           Evidence Relations → Graph.append_relation
  ```

  ## Implementing an Ingestor

      defmodule MySourceIngestor do
        @behaviour Prismatic.Evidence.Ingestor

        @impl true
        def to_evidence_nodes(raw_data, metadata) do
          # Transform raw OSINT data to nodes and relations
          nodes = [...]
          relations = [...]
          {:ok, nodes, relations}
        end

        @impl true
        def get_source_type, do: :my_source

        @impl true
        def get_entity_types, do: [:company, :person, :address]
      end

  ## Phase 2.2 - 7 Architectural Pillars Integration
  """

  alias Prismatic.Evidence.{Node, Relation, Graph}

  require Logger

  # ============================================================================
  # BEHAVIOUR CALLBACKS
  # ============================================================================

  @doc """
  Transform raw OSINT data into Evidence Nodes and Relations.

  ## Parameters
  - `raw_data` - Raw data from OSINT adapter (adapter-specific format)
  - `metadata` - Context metadata including tenant_id, investigation_id, etc.

  ## Returns
  - `{:ok, nodes, relations}` - List of nodes and list of relations
  - `{:error, reason}` - If transformation fails

  ## Metadata Fields
  - `:tenant_id` - Required for multi-tenancy
  - `:investigation_id` - Optional investigation context
  - `:session_id` - Optional session tracking
  """
  @callback to_evidence_nodes(raw_data :: any(), metadata :: map()) ::
              {:ok, [Node.t()], [Relation.t()]} | {:error, any()}

  @doc """
  Returns the source type atom for this ingestor (e.g., :ares, :isir, :whois).
  """
  @callback get_source_type() :: atom()

  @doc """
  Returns list of entity types this ingestor can produce.
  """
  @callback get_entity_types() :: [atom()]

  # ============================================================================
  # SOURCE CONFIDENCE WEIGHTS
  # ============================================================================

  @doc """
  Base confidence scores by source type.
  Official government sources have highest confidence.
  """
  @source_confidence %{
    # Czech Government Sources (highest confidence)
    ares: 0.95,
    isir: 0.90,
    commercial_register: 0.93,
    court_registry: 0.90,
    executors: 0.88,
    cnb: 0.92,
    justice: 0.88,

    # EU Sources
    ebr: 0.85,

    # Technical Sources
    whois: 0.80,
    dns: 0.85,
    ssl_cert: 0.82,

    # Open Sources
    social_media: 0.60,
    hlidac_statu: 0.75,

    # LLM-derived (lowest confidence)
    llm: 0.50,

    # Manual entry
    manual_entry: 0.70,

    # Default
    other: 0.50
  }

  @spec get_source_confidence(atom()) :: float()
  def get_source_confidence(source) do
    Map.get(@source_confidence, source, 0.50)
  end

  # ============================================================================
  # GENERIC INGEST PIPELINE
  # ============================================================================

  @doc """
  Main ingest function that transforms OSINT data and appends to Evidence Graph.

  ## Parameters
  - `ingestor_module` - Module implementing the Ingestor behaviour
  - `raw_data` - Raw OSINT data
  - `graph` - Target Evidence Graph
  - `opts` - Options including:
    - `:tenant_id` - Required multi-tenancy identifier
    - `:investigation_id` - Optional investigation context
    - `:session_id` - Optional session tracking
    - `:validate` - Whether to validate nodes (default: true)
    - `:deduplicate` - Whether to deduplicate entities (default: true)

  ## Returns
  - `{:ok, %{graph: updated_graph, nodes: added_nodes, relations: added_relations}}`
  - `{:error, reason}`
  """
  @spec ingest(module(), any(), Graph.t(), keyword()) ::
          {:ok, %{graph: Graph.t(), nodes: [Node.t()], relations: [Relation.t()]}}
          | {:error, any()}
  def ingest(ingestor_module, raw_data, graph, opts \\ []) do
    tenant_id = Keyword.fetch!(opts, :tenant_id)
    investigation_id = Keyword.get(opts, :investigation_id)
    session_id = Keyword.get(opts, :session_id)
    validate? = Keyword.get(opts, :validate, true)
    deduplicate? = Keyword.get(opts, :deduplicate, true)

    metadata = %{
      tenant_id: tenant_id,
      investigation_id: investigation_id,
      session_id: session_id
    }

    Logger.info(
      "[Evidence.Ingestor] Starting ingest with #{inspect(ingestor_module)}, " <>
        "tenant: #{tenant_id}, investigation: #{investigation_id || "none"}"
    )

    with {:ok, nodes, relations} <- ingestor_module.to_evidence_nodes(raw_data, metadata),
         {:ok, validated_nodes} <- maybe_validate(nodes, validate?),
         {:ok, deduped_nodes} <- maybe_deduplicate(validated_nodes, graph, deduplicate?),
         {:ok, graph_with_nodes, added_nodes} <- append_nodes(graph, deduped_nodes),
         {:ok, final_graph, added_relations} <- append_relations(graph_with_nodes, relations) do
      Logger.info(
        "[Evidence.Ingestor] Completed ingest: #{length(added_nodes)} nodes, " <>
          "#{length(added_relations)} relations"
      )

      {:ok,
       %{
         graph: final_graph,
         nodes: added_nodes,
         relations: added_relations
       }}
    else
      {:error, reason} = error ->
        Logger.error("[Evidence.Ingestor] Ingest failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Batch ingest from multiple OSINT sources.

  ## Parameters
  - `sources` - List of `{ingestor_module, raw_data}` tuples
  - `graph` - Target Evidence Graph
  - `opts` - Same options as `ingest/4`

  ## Returns
  - `{:ok, %{graph: updated_graph, summary: summary_map}}`
  """
  @spec batch_ingest([{module(), any()}], Graph.t(), keyword()) ::
          {:ok, %{graph: Graph.t(), summary: map()}} | {:error, any()}
  def batch_ingest(sources, graph, opts \\ []) do
    tenant_id = Keyword.fetch!(opts, :tenant_id)

    Logger.info(
      "[Evidence.Ingestor] Starting batch ingest of #{length(sources)} sources, " <>
        "tenant: #{tenant_id}"
    )

    result =
      Enum.reduce_while(sources, {:ok, %{graph: graph, total_nodes: 0, total_relations: 0}}, fn
        {ingestor_module, raw_data}, {:ok, acc} ->
          case ingest(ingestor_module, raw_data, acc.graph, opts) do
            {:ok, %{graph: updated_graph, nodes: nodes, relations: relations}} ->
              {:cont,
               {:ok,
                %{
                  graph: updated_graph,
                  total_nodes: acc.total_nodes + length(nodes),
                  total_relations: acc.total_relations + length(relations)
                }}}

            {:error, reason} ->
              Logger.warning(
                "[Evidence.Ingestor] Batch ingest partial failure for " <>
                  "#{inspect(ingestor_module)}: #{inspect(reason)}"
              )

              # Continue with other sources on partial failure
              {:cont, {:ok, acc}}
          end
      end)

    case result do
      {:ok, %{graph: final_graph, total_nodes: nodes, total_relations: relations}} ->
        {:ok,
         %{
           graph: final_graph,
           summary: %{
             sources_processed: length(sources),
             nodes_added: nodes,
             relations_added: relations,
             tenant_id: tenant_id
           }
         }}

      error ->
        error
    end
  end

  @doc """
  Validate a list of Evidence Nodes.

  Checks:
  - Required fields present (id, tenant_id, type, source)
  - Confidence in valid range [0.0, 1.0]
  - Valid type and source atoms
  """
  @spec validate_nodes([Node.t()]) :: {:ok, [Node.t()]} | {:error, {:validation_failed, [any()]}}
  def validate_nodes(nodes) do
    errors =
      nodes
      |> Enum.with_index()
      |> Enum.flat_map(fn {node, idx} ->
        case Node.validate(node) do
          {:ok, _} -> []
          {:error, reason} -> [{idx, reason}]
        end
      end)

    case errors do
      [] -> {:ok, nodes}
      _ -> {:error, {:validation_failed, errors}}
    end
  end

  # ============================================================================
  # PRIVATE HELPERS
  # ============================================================================

  defp maybe_validate(nodes, true), do: validate_nodes(nodes)
  defp maybe_validate(nodes, false), do: {:ok, nodes}

  defp maybe_deduplicate(nodes, graph, true), do: deduplicate_nodes(nodes, graph)
  defp maybe_deduplicate(nodes, _graph, false), do: {:ok, nodes}

  @doc """
  Deduplicate nodes against existing graph entries.

  Uses attribute matching to find potential duplicates:
  - Companies: Match by ICO
  - Persons: Match by name + role
  - Domains: Match by domain name
  - Emails: Match by email address
  """
  @spec deduplicate_nodes([Node.t()], Graph.t()) :: {:ok, [Node.t()]}
  def deduplicate_nodes(nodes, graph) do
    {:ok, existing_nodes} = Graph.list_nodes(graph, [])

    deduped =
      Enum.map(nodes, fn node ->
        case find_duplicate(node, existing_nodes) do
          nil ->
            node

          existing_node ->
            # Mark as derived from existing node
            # Create relation using Relation.new/1 - source is implicit (this node)
            # target is the existing node we're deriving from
            dedup_relation =
              Relation.new(%{
                edge_type: :derived_from,
                target_node_id: existing_node.id,
                confidence: 0.95,
                metadata: %{reason: "deduplication", derived_from_node_id: node.id}
              })

            updated_relations = node.relations ++ [dedup_relation]

            %{node | relations: updated_relations}
        end
      end)

    {:ok, deduped}
  end

  defp find_duplicate(node, existing_nodes) do
    Enum.find(existing_nodes, fn existing ->
      match_key(node) == match_key(existing) and node.type == existing.type
    end)
  end

  defp match_key(%Node{type: :company, attributes: attrs}) do
    Map.get(attrs, :ico) || Map.get(attrs, "ico")
  end

  defp match_key(%Node{type: :person, attributes: attrs}) do
    name = Map.get(attrs, :name) || Map.get(attrs, "name")
    role = Map.get(attrs, :role) || Map.get(attrs, "role")
    "#{name}:#{role}"
  end

  defp match_key(%Node{type: :domain, attributes: attrs}) do
    Map.get(attrs, :domain) || Map.get(attrs, "domain")
  end

  defp match_key(%Node{type: :email, attributes: attrs}) do
    Map.get(attrs, :email) || Map.get(attrs, "email")
  end

  defp match_key(%Node{type: :phone, attributes: attrs}) do
    Map.get(attrs, :phone) || Map.get(attrs, "phone")
  end

  defp match_key(%Node{type: :address, attributes: attrs}) do
    Map.get(attrs, :full_address) || Map.get(attrs, "full_address")
  end

  defp match_key(%Node{id: id}), do: id

  defp append_nodes(graph, nodes) do
    result =
      Enum.reduce_while(nodes, {:ok, graph, []}, fn node, {:ok, g, added} ->
        case Graph.append_node(g, node) do
          {:ok, updated_graph} -> {:cont, {:ok, updated_graph, [node | added]}}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)

    case result do
      {:ok, final_graph, added_nodes} -> {:ok, final_graph, Enum.reverse(added_nodes)}
      error -> error
    end
  end

  defp append_relations(graph, relations) do
    result =
      Enum.reduce_while(relations, {:ok, graph, []}, fn relation, {:ok, g, added} ->
        case Graph.append_relation(g, relation.source_node_id, relation) do
          {:ok, updated_graph} -> {:cont, {:ok, updated_graph, [relation | added]}}
          {:error, reason} -> {:halt, {:error, reason}}
        end
      end)

    case result do
      {:ok, final_graph, added_relations} -> {:ok, final_graph, Enum.reverse(added_relations)}
      error -> error
    end
  end
end
