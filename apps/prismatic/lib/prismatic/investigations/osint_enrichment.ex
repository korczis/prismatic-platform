defmodule Prismatic.Investigations.OsintEnrichment do
  @moduledoc """
  OSINT enrichment layer for investigations.

  Connects the Investigations context with external OSINT data sources like ARES
  to enrich investigation data with real-world business intelligence.

  This module handles:
  - Fetching ARES data for Czech business entities
  - Normalizing external data to internal format
  - Persisting raw responses for audit
  - Resolving and upserting entities
  - Triggering Meilisearch indexing

  ## Usage

      # Enrich investigation with ARES data
      {:ok, enrichment_result} = OsintEnrichment.enrich_with_ares(investigation_id, "12345678")

      # Get ARES enrichment status
      {:ok, status} = OsintEnrichment.get_ares_status(investigation_id)
  """

  require Logger

  alias Prismatic.Repo
  alias Prismatic.Investigations
  alias Prismatic.Investigations.{OsintRawSource, CompanyEntity}
  alias Prismatic.Registries.AresClient
  alias PrismaticStorage

  import Ecto.Query, only: [from: 2]

  @doc """
  Enrich investigation with ARES business registry data.

  ## Parameters
    * `investigation_id` - UUID of the investigation to enrich
    * `ico` - Czech business registration number (IČO)

  ## Returns
    * `{:ok, enrichment_result}` - Success with normalized entity data
    * `{:error, reason}` - Failure reason

  ## Examples

      iex> OsintEnrichment.enrich_with_ares(investigation_id, "12345678")
      {:ok, %{entity: %{...}, raw_source_id: "..."}}
  """
  @spec enrich_with_ares(String.t(), String.t()) ::
          {:ok, map()} | {:error, term()}
  @spec enrich_with_ares(term(), term()) :: term()
  def enrich_with_ares(investigation_id, ico) when is_binary(ico) do
    Logger.info("Enriching investigation #{investigation_id} with ARES data for IČO: #{ico}")

    with {:ok, case_record} <- get_case_by_investigation(investigation_id),
         {:ok, ares_data} <- fetch_ares_data(ico),
         {:ok, raw_source} <- persist_raw_ares_response(case_record.id, ico, ares_data),
         {:ok, normalized} <- normalize_ares_data(ares_data),
         {:ok, entity} <- resolve_and_upsert_entity(case_record.id, normalized),
         :ok <- index_entity_in_search(entity) do
      {:ok,
       %{
         entity: entity,
         raw_source_id: raw_source.id,
         confidence: calculate_confidence(normalized),
         fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    end
  end

  @doc """
  Search company entities by text query.

  Uses Meilisearch for full-text search across company names, identifiers,
  addresses, and legal forms.

  ## Parameters
    * `query` - Search query string
    * `opts` - Search options:
      - `:case_id` - Filter by investigation case ID
      - `:status` - Filter by entity status
      - `:source` - Filter by data source (e.g., "ares")
      - `:limit` - Number of results (default: 20)

  ## Returns
    * `{:ok, results}` - List of matching company entities
    * `{:error, reason}` - Search failed

  ## Examples

      iex> OsintEnrichment.search_entities("Prague s.r.o.", case_id: case_id)
      {:ok, [%CompanyEntity{...}, ...]}

      iex> OsintEnrichment.search_entities("12345678", source: "ares")
      {:ok, [%CompanyEntity{...}]}
  """
  @spec search_entities(String.t(), keyword()) :: {:ok, [CompanyEntity.t()]} | {:error, term()}
  def search_entities(query, opts \\ []) do
    # Search via Meilisearch
    search_opts = build_search_options(opts)

    case PrismaticStorage.query(:search_index, Map.put(search_opts, :q, query)) do
      {:ok, results} ->
        # Extract IDs from search results
        ids = Enum.map(results, fn result -> result["id"] end)

        if ids == [] do
          {:ok, []}
        else
          # Fetch full records from PostgreSQL
          entities =
            Repo.all(
              from e in CompanyEntity,
                where: e.id in ^ids,
                order_by: [desc: e.updated_at],
                limit: 1000
            )

          {:ok, entities}
        end

      {:error, reason} ->
        Logger.warning("Search failed: #{inspect(reason)}, falling back to empty results")
        {:ok, []}
    end
  end

  @doc """
  Get ARES enrichment status for an investigation.

  Returns the most recent ARES fetch metadata and entity information.

  ## Examples

      iex> OsintEnrichment.get_ares_status(investigation_id)
      {:ok, %{last_fetch: ~U[...], entity_count: 1, raw_sources: [...]}}
  """
  @spec get_ares_status(String.t()) :: {:ok, map()} | {:error, term()}
  def get_ares_status(investigation_id) do
    import Ecto.Query, only: [from: 2]

    with {:ok, _case_record} <- get_case_by_investigation(investigation_id) do
      # Get case_id for query
      case_id =
        case get_case_by_investigation(investigation_id) do
          {:ok, case_rec} -> case_rec.id
          _ -> nil
        end

      raw_sources =
        if case_id do
          Repo.all(
            from r in OsintRawSource,
              where: r.case_id == ^case_id and r.source == "ares",
              order_by: [desc: r.fetched_at],
              limit: 10
          )
        else
          []
        end

      status = %{
        has_ares_data: not Enum.empty?(raw_sources),
        last_fetch: extract_last_fetch(raw_sources),
        fetch_count: length(raw_sources),
        raw_sources: Enum.map(raw_sources, &format_raw_source_summary/1)
      }

      {:ok, status}
    end
  end

  # Private Functions

  defp get_case_by_investigation(investigation_id) do
    # In M1, investigations might be represented as Case entities
    # This adapter handles the mapping using get_case!/1
    try do
      case_record = Investigations.get_case!(investigation_id)
      {:ok, case_record}
    rescue
      Ecto.NoResultsError -> {:error, :investigation_not_found}
      e -> {:error, {:database_error, e}}
    end
  end

  defp fetch_ares_data(ico) do
    case AresClient.get_by_ico(ico) do
      {:ok, data} ->
        {:ok, data}

      {:error, :not_found} ->
        Logger.warning("ARES data not found for IČO: #{ico}")
        {:error, :ares_not_found}

      {:error, reason} ->
        Logger.error("ARES fetch failed for IČO #{ico}: #{inspect(reason)}")
        {:error, {:ares_fetch_failed, reason}}
    end
  end

  defp persist_raw_ares_response(case_id, ico, ares_data) do
    attrs = %{
      case_id: case_id,
      source: "ares",
      request_params: %{ico: ico},
      raw_payload: ares_data,
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    %OsintRawSource{}
    |> OsintRawSource.changeset(attrs)
    |> Repo.insert()
  end

  defp normalize_ares_data(ares_data) do
    # Normalize ARES response to internal entity format
    normalized = %{
      identifier: ares_data.ico,
      name: ares_data.name,
      legal_form: extract_legal_form(ares_data),
      address: normalize_address(ares_data.address),
      establishment_date: ares_data.registration_date,
      termination_date: ares_data.termination_date,
      status: determine_status(ares_data),
      dic: ares_data.dic,
      vat_payer: ares_data.vat_payer,
      source: "ares"
    }

    {:ok, normalized}
  end

  defp extract_legal_form(ares_data) do
    case ares_data.legal_form do
      %{code: code, name: name} ->
        %{code: code, name: name}

      _ ->
        nil
    end
  end

  defp normalize_address(nil), do: nil

  defp normalize_address(ares_address) do
    %{
      street: ares_address.street,
      house_number: ares_address.house_number,
      city: ares_address.city,
      postal_code: ares_address.postal_code,
      region: ares_address.region,
      country: "CZ",
      full: ares_address.full_address || build_full_address_string(ares_address)
    }
  end

  defp build_full_address_string(addr) do
    parts = [
      addr.street,
      addr.house_number,
      addr.city,
      addr.postal_code
    ]

    parts
    |> Enum.reject(&is_nil/1)
    |> Enum.join(", ")
  end

  defp determine_status(ares_data) do
    cond do
      ares_data.termination_date != nil -> :inactive
      ares_data.status == "Aktivní" -> :active
      true -> :active
    end
  end

  defp resolve_and_upsert_entity(case_id, normalized) do
    # Entity resolution: Check if entity already exists
    existing =
      Repo.one(
        from e in CompanyEntity,
          where:
            e.case_id == ^case_id and
              e.identifier == ^normalized.identifier and
              e.source == ^normalized.source,
          limit: 1
      )

    entity_attrs = %{
      case_id: case_id,
      identifier: normalized.identifier,
      name: normalized.name,
      legal_form: normalized.legal_form,
      address: normalized.address,
      establishment_date: normalized.establishment_date,
      termination_date: normalized.termination_date,
      status: normalized.status,
      dic: normalized.dic,
      vat_payer: normalized.vat_payer,
      source: normalized.source,
      metadata: Map.get(normalized, :metadata, %{})
    }

    case existing do
      nil ->
        # Create new entity
        %CompanyEntity{}
        |> CompanyEntity.changeset(entity_attrs)
        |> Repo.insert()

      entity ->
        # Update existing entity
        entity
        |> CompanyEntity.changeset(entity_attrs)
        |> Repo.update()
    end
  end

  defp calculate_confidence(normalized) do
    # Calculate confidence based on data completeness
    fields = [
      normalized.identifier,
      normalized.name,
      normalized.address,
      normalized.legal_form,
      normalized.establishment_date
    ]

    present_count = Enum.count(fields, &(&1 != nil))

    # Base confidence: 0.60 + 0.08 per field = max 1.0
    base = 0.60
    per_field = 0.08

    min(base + present_count * per_field, 1.0)
  end

  defp extract_last_fetch([]), do: nil
  defp extract_last_fetch([first | _]), do: first.fetched_at

  defp format_raw_source_summary(raw_source) do
    %{
      id: raw_source.id,
      fetched_at: raw_source.fetched_at,
      ico: get_in(raw_source.request_params, ["ico"]) || get_in(raw_source.request_params, [:ico])
    }
  end

  defp index_entity_in_search(entity) do
    # Index company entity in Meilisearch for full-text search
    document = %{
      id: entity.id,
      case_id: entity.case_id,
      identifier: entity.identifier,
      name: entity.name,
      legal_form_code: get_in(entity.legal_form, [:code]) || get_in(entity.legal_form, ["code"]),
      legal_form_name: get_in(entity.legal_form, [:name]) || get_in(entity.legal_form, ["name"]),
      address_city: get_in(entity.address, [:city]) || get_in(entity.address, ["city"]),
      address_country: get_in(entity.address, [:country]) || get_in(entity.address, ["country"]),
      address_full: get_in(entity.address, [:full]) || get_in(entity.address, ["full"]),
      status: to_string(entity.status),
      dic: entity.dic,
      vat_payer: entity.vat_payer,
      source: entity.source,
      establishment_date: date_to_iso8601(entity.establishment_date),
      termination_date: date_to_iso8601(entity.termination_date),
      inserted_at: datetime_to_unix(entity.inserted_at),
      updated_at: datetime_to_unix(entity.updated_at)
    }

    case PrismaticStorage.put(:search_index, entity.id, document) do
      :ok ->
        Logger.debug("Indexed company entity #{entity.id} in Meilisearch")
        :ok

      {:error, reason} ->
        Logger.warning("Failed to index company entity in Meilisearch: #{inspect(reason)}")
        # Don't fail the enrichment if indexing fails - graceful degradation
        :ok
    end
  end

  defp date_to_iso8601(nil), do: nil
  defp date_to_iso8601(date), do: Date.to_iso8601(date)

  defp datetime_to_unix(nil), do: nil
  defp datetime_to_unix(datetime), do: DateTime.to_unix(datetime)

  defp build_search_options(opts) do
    base = %{limit: Keyword.get(opts, :limit, 20)}

    # Build filter expression
    filters =
      []
      |> maybe_add_filter("case_id", Keyword.get(opts, :case_id))
      |> maybe_add_filter("status", Keyword.get(opts, :status))
      |> maybe_add_filter("source", Keyword.get(opts, :source))

    if filters == [] do
      base
    else
      Map.put(base, :filter, Enum.join(filters, " AND "))
    end
  end

  defp maybe_add_filter(filters, _key, nil), do: filters

  defp maybe_add_filter(filters, key, value) when is_binary(value) do
    filters ++ ["#{key} = '#{value}'"]
  end

  defp maybe_add_filter(filters, key, value) do
    filters ++ ["#{key} = #{value}"]
  end
end
