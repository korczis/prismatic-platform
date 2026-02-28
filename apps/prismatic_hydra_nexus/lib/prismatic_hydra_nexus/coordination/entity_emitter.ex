defmodule PrismaticHydraNexus.Coordination.EntityEmitter do
  @moduledoc """
  Transforms raw adapter output into canonical Nexus entities.

  The EntityEmitter is the bridge between raw OSINT data and the structured
  entity model. It handles:

  - Entity type detection from raw data
  - Canonical name extraction
  - Identifier mapping
  - Evidence chain creation
  - Entity store insertion

  ## Transformation Rules

  | Adapter Category | Primary Entity Type | Key Identifiers |
  |-----------------|--------------------|-----------------|
  | Czech           | company/person     | ICO, DIC, name  |
  | Global          | varies             | domain, IP, email|
  | Sanctions       | person/organization| name, country   |
  | EU              | company            | registration_id |
  | UK              | company            | company_number  |
  | US              | company            | CIK, EIN        |
  """

  use GenServer

  alias PrismaticNexus.Entity.Canonical
  alias PrismaticNexus.Entity.Evidence
  alias PrismaticNexus.Entity.Store

  @type emit_result :: {:ok, [Canonical.t()]} | {:error, term()}

  # -- Public API --

  @doc """
  Starts the EntityEmitter GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Emits canonical entities from raw adapter output.

  Transforms raw data into one or more canonical entities with full
  evidence chains, and stores them in the Nexus entity store.

  ## Parameters

  - `adapter_name` - Source adapter name (e.g., "czech_ares")
  - `category` - Source category atom
  - `raw_data` - Raw data map from the adapter

  ## Returns

  - `{:ok, [%Canonical{}]}` - List of created/updated entities
  - `{:error, reason}` - On transformation failure
  """
  @spec emit(String.t(), atom(), map()) :: emit_result()
  def emit(adapter_name, category, raw_data) when is_binary(adapter_name) and is_atom(category) and is_map(raw_data) do
    GenServer.call(__MODULE__, {:emit, adapter_name, category, raw_data})
  end

  @doc """
  Emits a single entity with pre-built parameters.
  """
  @spec emit_entity(atom(), String.t(), map(), String.t(), atom(), map()) ::
          {:ok, Canonical.t()} | {:error, term()}
  def emit_entity(entity_type, name, identifiers, adapter_name, category, raw_data) do
    evidence =
      Evidence.new(
        source_adapter: adapter_name,
        source_category: category,
        confidence: confidence_for_category(category),
        raw_data: raw_data
      )

    case Canonical.new(entity_type, name, identifiers, evidence: [evidence]) do
      {:ok, entity} ->
        store_entity(entity)
        {:ok, entity}

      {:error, _reason} = error ->
        error
    end
  end

  # -- GenServer Callbacks --

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    {:ok, %{emit_count: 0}}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call({:emit, adapter_name, category, raw_data}, _from, state) do
    case transform_and_emit(adapter_name, category, raw_data) do
      {:ok, entities} ->
        new_state = %{state | emit_count: state.emit_count + length(entities)}

        emit_telemetry(:entities_emitted, %{
          adapter: adapter_name,
          count: length(entities)
        })

        {:reply, {:ok, entities}, new_state}

      {:error, _reason} = error ->
        emit_telemetry(:emit_error, %{adapter: adapter_name, category: category})
        {:reply, error, state}
    end
  end

  # -- Private Functions --

  @spec transform_and_emit(String.t(), atom(), map()) :: emit_result()
  defp transform_and_emit(adapter_name, category, raw_data) do
    entities = extract_entities(adapter_name, category, raw_data)

    stored_entities =
      Enum.map(entities, fn entity ->
        store_entity(entity)
        entity
      end)

    {:ok, stored_entities}
  rescue
    error -> {:error, {:transformation_failed, Exception.message(error)}}
  end

  @spec extract_entities(String.t(), atom(), map()) :: [Canonical.t()]
  defp extract_entities(adapter_name, category, raw_data) do
    entity_type = detect_entity_type(category, raw_data)
    name = extract_name(raw_data)
    identifiers = extract_identifiers(category, raw_data)

    evidence =
      Evidence.new(
        source_adapter: adapter_name,
        source_category: category,
        confidence: confidence_for_category(category),
        raw_data: raw_data
      )

    case Canonical.new(entity_type, name, identifiers, evidence: [evidence]) do
      {:ok, entity} -> [entity]
      {:error, _reason} -> []
    end
  end

  @spec detect_entity_type(atom(), map()) :: Canonical.entity_type()
  defp detect_entity_type(:czech, raw_data) do
    cond do
      Map.has_key?(raw_data, :ico) or Map.has_key?(raw_data, "ico") -> :company
      Map.has_key?(raw_data, :jmeno) or Map.has_key?(raw_data, "jmeno") -> :person
      true -> :company
    end
  end

  defp detect_entity_type(:sanctions, _raw_data), do: :person
  defp detect_entity_type(:eu, _raw_data), do: :company
  defp detect_entity_type(:uk, _raw_data), do: :company
  defp detect_entity_type(:us, _raw_data), do: :company

  defp detect_entity_type(:global, raw_data) do
    cond do
      Map.has_key?(raw_data, :domain) or Map.has_key?(raw_data, "domain") -> :domain
      Map.has_key?(raw_data, :ip) or Map.has_key?(raw_data, "ip") -> :ip_address
      Map.has_key?(raw_data, :email) or Map.has_key?(raw_data, "email") -> :email
      true -> :organization
    end
  end

  defp detect_entity_type(_category, _raw_data), do: :organization

  @spec extract_name(map()) :: String.t()
  defp extract_name(raw_data) do
    name_keys = [
      :name,
      "name",
      :nazev,
      "nazev",
      :canonical_name,
      "canonical_name",
      :jmeno,
      "jmeno",
      :domain,
      "domain",
      :email,
      "email",
      :ip,
      "ip"
    ]

    Enum.find_value(name_keys, "Unknown Entity", fn key ->
      case Map.get(raw_data, key) do
        nil -> nil
        "" -> nil
        value when is_binary(value) -> value
        _ -> nil
      end
    end)
  end

  @spec extract_identifiers(atom(), map()) :: map()
  defp extract_identifiers(:czech, raw_data) do
    identifier_keys = [:ico, "ico", :dic, "dic"]

    identifier_keys
    |> Enum.reduce(%{}, fn key, acc ->
      case Map.get(raw_data, key) do
        nil -> acc
        value -> Map.put(acc, normalize_key(key), value)
      end
    end)
    |> then(fn ids ->
      if map_size(ids) == 0, do: %{raw_hash: :erlang.phash2(raw_data)}, else: ids
    end)
  end

  defp extract_identifiers(_category, raw_data) do
    priority_keys = [
      :id,
      "id",
      :domain,
      "domain",
      :ip,
      "ip",
      :email,
      "email",
      :company_number,
      "company_number",
      :cik,
      "cik"
    ]

    found =
      Enum.reduce(priority_keys, %{}, fn key, acc ->
        case Map.get(raw_data, key) do
          nil -> acc
          value -> Map.put(acc, normalize_key(key), value)
        end
      end)

    if map_size(found) == 0 do
      %{raw_hash: :erlang.phash2(raw_data)}
    else
      found
    end
  end

  @spec normalize_key(atom() | String.t()) :: atom()
  defp normalize_key(key) when is_atom(key), do: key
  defp normalize_key(key) when is_binary(key), do: String.to_existing_atom(key)

  @spec confidence_for_category(atom()) :: float()
  defp confidence_for_category(:czech), do: 0.95
  defp confidence_for_category(:sanctions), do: 0.98
  defp confidence_for_category(:eu), do: 0.90
  defp confidence_for_category(:uk), do: 0.90
  defp confidence_for_category(:us), do: 0.90
  defp confidence_for_category(:global), do: 0.75
  defp confidence_for_category(:universal), do: 0.70
  defp confidence_for_category(_), do: 0.50

  @spec store_entity(Canonical.t()) :: :ok
  defp store_entity(%Canonical{} = entity) do
    case Store.get(entity.id) do
      {:ok, existing} ->
        # Merge evidence from new entity into existing
        new_evidence = List.first(entity.evidence_chain)

        if new_evidence do
          {:ok, updated} = Canonical.add_evidence(existing, new_evidence)
          Store.put(updated)
        else
          :ok
        end

      {:error, :not_found} ->
        Store.put(entity)
    end
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra_nexus, :entity_emitter, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
