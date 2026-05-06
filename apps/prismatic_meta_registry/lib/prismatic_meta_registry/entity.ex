defmodule PrismaticMetaRegistry.Entity do
  @moduledoc """
  Normalized entity struct representing any registered platform entity.

  Unifies OSINT tools, Academy topics, DD sources, agents, and commands
  into a single queryable record.
  """

  @type entity_type ::
          :osint_tool
          | :academy_topic
          | :dd_source
          | :agent
          | :command
          | :ai_model

  @type t :: %__MODULE__{
          type: entity_type(),
          slug: String.t(),
          name: String.t(),
          description: String.t(),
          module: module() | nil,
          capabilities: [atom()],
          tags: [String.t()],
          dependencies: [String.t()],
          metadata: map(),
          source_registry: module(),
          registered_at: DateTime.t()
        }

  defstruct [
    :type,
    :slug,
    :name,
    :description,
    :module,
    :source_registry,
    :registered_at,
    capabilities: [],
    tags: [],
    dependencies: [],
    metadata: %{}
  ]

  @doc """
  Builds a normalised `Entity` struct from a raw configuration map
  emitted by a source registry (Academy / DD / OSINT / etc).
  """
  @spec new(entity_type(), String.t(), module(), map()) :: t()
  def new(type, slug, module, raw_config) do
    %__MODULE__{
      type: type,
      slug: slug,
      name: Map.get(raw_config, :name, slug),
      description: Map.get(raw_config, :description, ""),
      module: module,
      capabilities: infer_capabilities(type, raw_config),
      tags: Map.get(raw_config, :tags, []),
      dependencies: Map.get(raw_config, :dependencies, []),
      metadata: raw_config,
      source_registry: source_registry_for(type),
      registered_at: DateTime.utc_now()
    }
  end

  @spec infer_capabilities(entity_type(), map()) :: [atom()]
  defp infer_capabilities(:osint_tool, config) do
    base = [:data_enrichment, :intelligence_gathering]
    category_caps = category_capabilities(Map.get(config, :category))
    base ++ category_caps
  end

  defp infer_capabilities(:academy_topic, config) do
    base = [:learning, :training]
    category = Map.get(config, :category)

    # Safe category-based capability atom generation with whitelist
    category_capability =
      case category do
        :osint -> :learn_osint
        :security -> :learn_security
        :data_science -> :learn_data_science
        :ai_ml -> :learn_ai_ml
        :decision_science -> :learn_decision_science
        :crisis_management -> :learn_crisis_management
        "osint" -> :learn_osint
        "security" -> :learn_security
        "data_science" -> :learn_data_science
        "ai_ml" -> :learn_ai_ml
        "decision_science" -> :learn_decision_science
        "crisis_management" -> :learn_crisis_management
        _ -> nil
      end

    if category_capability, do: [category_capability | base], else: base
  end

  defp infer_capabilities(:dd_source, config) do
    base = [:due_diligence, :entity_loading]
    entity_type = Map.get(config, :entity_type, :mixed)

    # Safe entity type capability atom generation with whitelist
    entity_capability =
      case entity_type do
        :company -> :load_company
        :person -> :load_person
        :mixed -> :load_mixed
        :government -> :load_government
        "company" -> :load_company
        "person" -> :load_person
        "mixed" -> :load_mixed
        "government" -> :load_government
        # Default fallback
        _ -> :load_mixed
      end

    [entity_capability | base]
  end

  defp infer_capabilities(_type, _config), do: []

  @spec category_capabilities(atom() | nil) :: [atom()]
  defp category_capabilities(:czech), do: [:czech_registry, :czech_legal]
  defp category_capabilities(:global), do: [:global_intelligence]
  defp category_capabilities(:sanctions), do: [:sanctions_screening, :compliance]
  defp category_capabilities(_), do: []

  @spec source_registry_for(entity_type()) :: module()
  defp source_registry_for(:osint_tool), do: PrismaticOsintCore.ToolRegistry
  defp source_registry_for(:academy_topic), do: PrismaticAcademy.TopicRegistry
  defp source_registry_for(:dd_source), do: PrismaticDd.SourceRegistry
  defp source_registry_for(_), do: nil
end
