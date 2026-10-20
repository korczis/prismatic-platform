defmodule Prismatic.Investigations.OsintEnrichment.Justice do
  @moduledoc """
  Justice.cz integration orchestrator for OSINT investigations.

  This module serves as the integration layer between JusticeClient and the OSINT
  enrichment pipeline, providing a clean interface for:

  - ISIR (Insolvency Register) data collection
  - Commercial Register data collection (future)
  - Court decisions data collection (future)
  - Raw data → Normalized entities transformation
  - Error handling and edge cases

  The module implements GAP 1 from the OSINT E2E MVP analysis, providing the missing
  orchestration layer that enables end-to-end OSINT pipeline execution.

  ## Integration Flow

  1. **Input Validation** - Validate search parameters (ICO, name, etc.)
  2. **Justice Client Call** - Fetch raw data from Justice.cz sources
  3. **Pipeline Processing** - Transform raw data through OSINT enrichment pipeline
  4. **Result Aggregation** - Return structured results with entities and raw sources
  5. **Error Handling** - Handle network failures, parsing errors, validation issues

  ## Supported Sources

  - `:isir` - Insolvency Register (ISIR) search and detail retrieval
  - `:commercial_register` - Commercial Register (future implementation)
  - `:court_decisions` - Court decisions (future implementation)
  """

  alias Prismatic.Investigations.OsintEnrichment.Pipeline
  alias Prismatic.Registries.JusticeClient

  require Logger

  @type search_params :: %{
          query: String.t(),
          type: :ico | :name | :case_number,
          case_id: String.t()
        }

  @type justice_source :: :isir | :commercial_register | :court_decisions

  @type enrichment_result :: %{
          entities: list(map()),
          raw_sources: list(map()),
          search_metadata: map(),
          statistics: map()
        }

  @type integration_result ::
          {:ok, enrichment_result()}
          | {:error, {:validation, term()}}
          | {:error, {:justice_client, term()}}
          | {:error, {:pipeline, term()}}
          | {:error, {:no_results, map()}}

  @doc """
  Searches ISIR (Insolvency Register) and processes results through OSINT pipeline.

  This is the main entry point for ISIR-based investigations. Accepts either IČO
  (Czech company identification number) or company/person name for search.

  ## Parameters
    - search_params: Map containing search configuration
      - `:query` - Search term (IČO or name)
      - `:type` - Search type (:ico, :name, or :case_number)
      - `:case_id` - Investigation case UUID
    - opts: Pipeline options (see Pipeline.process_isir_data/4)

  ## Options
    - `:max_results` - Limit number of results processed (default: 20)
    - `:include_details` - Fetch detailed case information (default: true).
      Each detail fetch waits for an ISIR slot (one per 2 s across the VM)
      within `:timeout`; an entry whose fetch runs out of time is returned
      without its details, never dropped.
    - `:skip_indexing` - Skip Meilisearch indexing (default: false)
    - `:validation_strict` - Enable strict validation (default: false)
    - `:timeout` - Request timeout in milliseconds (default: 30_000)

  ## Returns
    - `{:ok, enrichment_result}` - Successful processing with entities and sources
    - `{:error, {category, reason}}` - Error with categorization for debugging

  `search_metadata` says how much of ISIR's answer the entities cover:
  `stated_count` is the number of debtors ISIR states it found, `truncated`
  is `true` when that is more than the 50 one request returns (the entities
  then come from the first 50 only), and `max_results_applied` is `true` when
  `:max_results` dropped some of the returned debtors. For a `:case_number`
  detail lookup `stated_count` is `nil` and both flags are `false`.

  ## Examples
      # Search by IČO (Czech company ID)
      iex> Justice.search_isir(%{
      ...>   query: "12345678",
      ...>   type: :ico,
      ...>   case_id: "550e8400-e29b-41d4-a716-446655440000"
      ...> })
      {:ok, %{
        entities: [%{name: "ACME s.r.o.", identifier: "12345678", ...}],
        raw_sources: [%{source: "isir", raw_payload: %{...}}],
        search_metadata: %{query: "12345678", type: :ico, results_count: 1},
        statistics: %{processing_time_ms: 1245, entities_created: 1, entities_updated: 0}
      }}

      # Search by company name
      iex> Justice.search_isir(%{
      ...>   query: "ACME s.r.o.",
      ...>   type: :name,
      ...>   case_id: "550e8400-e29b-41d4-a716-446655440001"
      ...> })
      {:ok, %{...}}

      # No results found
      iex> Justice.search_isir(%{
      ...>   query: "NonexistentCompany",
      ...>   type: :name,
      ...>   case_id: "550e8400-e29b-41d4-a716-446655440002"
      ...> })
      {:error, {:no_results, %{
        query: "NonexistentCompany",
        search_duration_ms: 890,
        searched_sources: [:isir]
      }}}
  """
  @spec search_isir(search_params(), keyword()) :: integration_result()
  def search_isir(search_params, opts \\ []) do
    start_time = System.monotonic_time(:millisecond)

    with {:ok, validated_params} <- validate_search_params(search_params),
         {:ok, raw_results, coverage} <- fetch_isir_data(validated_params, opts),
         {:ok, enrichment_results} <-
           process_through_pipeline(raw_results, validated_params, opts) do
      end_time = System.monotonic_time(:millisecond)
      processing_time = end_time - start_time

      result = %{
        entities: enrichment_results.entities,
        raw_sources: enrichment_results.raw_sources,
        search_metadata:
          Map.merge(coverage, %{
            query: validated_params.query,
            type: validated_params.type,
            case_id: validated_params.case_id,
            results_count: length(enrichment_results.entities),
            searched_sources: [:isir]
          }),
        statistics: %{
          processing_time_ms: processing_time,
          entities_created: enrichment_results.statistics.entities_created,
          entities_updated: enrichment_results.statistics.entities_updated,
          raw_sources_stored: length(enrichment_results.raw_sources)
        }
      }

      Logger.info("ISIR search completed",
        query: validated_params.query,
        case_id: validated_params.case_id,
        results_count: result.search_metadata.results_count,
        processing_time_ms: processing_time
      )

      # Emit telemetry event for monitoring
      :telemetry.execute(
        [:prismatic, :osint, :justice, :search, :complete],
        %{
          count: 1,
          duration_ms: processing_time,
          entities_count: length(enrichment_results.entities),
          sources_count: length(enrichment_results.raw_sources)
        },
        %{
          source: :isir,
          query_type: validated_params.type,
          case_id: validated_params.case_id,
          success: true
        }
      )

      {:ok, result}
    else
      {:error, {category, reason} = error} ->
        end_time = System.monotonic_time(:millisecond)
        processing_time = end_time - start_time

        Logger.error("ISIR search failed",
          query: Map.get(search_params, :query),
          case_id: Map.get(search_params, :case_id),
          category: category,
          reason: inspect(reason),
          processing_time_ms: processing_time
        )

        # Emit telemetry event for error monitoring
        :telemetry.execute(
          [:prismatic, :osint, :justice, :search, :error],
          %{count: 1, duration_ms: processing_time},
          %{
            source: :isir,
            error_category: category,
            case_id: Map.get(search_params, :case_id),
            success: false
          }
        )

        # The categorised reason inside its {:error, _}, as integration_result()
        # states; the bare {category, reason} used to be returned here. No
        # caller under lib/ depends on the old shape (#2094, 2026-10-18):
        # `git grep -n -w search_isir -- apps | grep /lib/` finds only this
        # module and CzechRegistryClient's unrelated private search_isir/1, and
        # `git grep -n ":search_isir" -- apps config` only a test.
        {:error, error}
    end
  end

  @doc """
  Fetches detailed ISIR case information and processes it through the pipeline.

  Used when you have a specific ISIR case number and need detailed information
  including creditors, assets, proceedings history, and administrator details.

  ## Parameters
    - case_number: ISIR case number (e.g., "KSPH 45 INS 12345/2023")
    - case_id: Investigation case UUID
    - opts: Pipeline options

  ## Returns
    Same as search_isir/2 but with detailed case information

  ## Examples
      iex> Justice.get_isir_details("KSPH 45 INS 12345/2023", case_id)
      {:ok, %{
        entities: [%{...}],
        raw_sources: [%{...detailed_case_data...}],
        search_metadata: %{case_number: "KSPH 45 INS 12345/2023", ...},
        statistics: %{...}
      }}
  """
  @spec get_isir_details(String.t(), String.t(), keyword()) :: integration_result()
  def get_isir_details(case_number, case_id, opts \\ [])
      when is_binary(case_number) and is_binary(case_id) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("Fetching ISIR case details", case_number: case_number, case_id: case_id)

    with {:ok, case_details} <- fetch_case_details(case_number, opts),
         search_params <- %{query: case_number, type: :case_number, case_id: case_id},
         {:ok, enrichment_results} <-
           process_through_pipeline([case_details], search_params, opts) do
      end_time = System.monotonic_time(:millisecond)
      processing_time = end_time - start_time

      result = %{
        entities: enrichment_results.entities,
        raw_sources: enrichment_results.raw_sources,
        search_metadata: %{
          case_number: case_number,
          case_id: case_id,
          detail_fetch: true,
          searched_sources: [:isir_details]
        },
        statistics: %{
          processing_time_ms: processing_time,
          entities_created: enrichment_results.statistics.entities_created,
          entities_updated: enrichment_results.statistics.entities_updated,
          raw_sources_stored: length(enrichment_results.raw_sources)
        }
      }

      {:ok, result}
    else
      {:error, reason} ->
        end_time = System.monotonic_time(:millisecond)
        processing_time = end_time - start_time

        Logger.error("ISIR case details fetch failed",
          case_number: case_number,
          case_id: case_id,
          reason: inspect(reason),
          processing_time_ms: processing_time
        )

        {:error, {:justice_client, reason}}
    end
  end

  @doc """
  Health check for Justice.cz integration components.

  Verifies that all dependencies are available and properly configured:
  - JusticeClient connectivity
  - Pipeline health check
  - Database connectivity (via Pipeline)
  - Meilisearch availability (via Pipeline)

  ## Returns
    - `:ok` if all components healthy
    - `{:error, issues}` with list of issues

  ## Examples
      iex> Justice.health_check()
      :ok

      iex> Justice.health_check()
      {:error, [:justice_client_unreachable, :meilisearch_unavailable]}
  """
  @spec health_check() :: :ok | {:error, list(atom())}
  def health_check do
    checks = [
      check_justice_client(),
      check_pipeline_health()
    ]

    issues =
      checks
      |> Enum.reject(&(&1 == :ok))
      |> Enum.map(fn {:error, issue} -> issue end)

    if Enum.empty?(issues) do
      :ok
    else
      {:error, issues}
    end
  end

  # Private helper functions

  @spec validate_search_params(map()) :: {:ok, search_params()} | {:error, {:validation, term()}}
  defp validate_search_params(params) do
    with {:ok, query} <- validate_query(params),
         {:ok, type} <- validate_type(params),
         {:ok, case_id} <- validate_case_id(params) do
      {:ok, %{query: query, type: type, case_id: case_id}}
    else
      {:error, reason} -> {:error, {:validation, reason}}
    end
  end

  @spec validate_query(map()) :: {:ok, String.t()} | {:error, term()}
  defp validate_query(%{query: query}) when is_binary(query) and byte_size(query) > 0 do
    # Additional validation for IČO format (8 digits)
    case String.match?(query, ~r/^\d{8}$/) do
      true ->
        # Validate IČO checksum
        case validate_ico_checksum(query) do
          true ->
            {:ok, query}

          false ->
            Logger.warning("Invalid IČO checksum", ico: query)
            # Still proceed as it might be a valid name search
            {:ok, query}
        end

      false ->
        {:ok, query}
    end
  end

  defp validate_query(%{query: query}) when not is_binary(query), do: {:error, :query_not_string}
  defp validate_query(%{query: ""}), do: {:error, :query_empty}
  defp validate_query(_), do: {:error, :query_missing}

  @spec validate_type(map()) :: {:ok, atom()} | {:error, term()}
  defp validate_type(%{type: type}) when type in [:ico, :name, :case_number], do: {:ok, type}
  defp validate_type(%{type: type}) when is_atom(type), do: {:error, :invalid_type}
  defp validate_type(%{type: type}) when not is_atom(type), do: {:error, :type_not_atom}
  # Default to name search
  defp validate_type(_), do: {:ok, :name}

  @spec validate_case_id(map()) :: {:ok, String.t()} | {:error, term()}
  defp validate_case_id(%{case_id: case_id}) when is_binary(case_id) do
    case String.match?(
           case_id,
           ~r/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/
         ) do
      true -> {:ok, case_id}
      false -> {:error, :invalid_case_id_format}
    end
  end

  defp validate_case_id(%{case_id: case_id}) when not is_binary(case_id),
    do: {:error, :case_id_not_string}

  defp validate_case_id(_), do: {:error, :case_id_missing}

  @doc false
  @spec validate_ico_checksum(String.t()) :: boolean()
  def validate_ico_checksum(ico) when byte_size(ico) == 8 do
    digits =
      ico
      |> String.graphemes()
      |> Enum.map(&String.to_integer/1)

    # Czech IČO checksum algorithm
    weights = [8, 7, 6, 5, 4, 3, 2]
    check_digit = List.last(digits)

    sum =
      digits
      |> Enum.take(7)
      |> Enum.zip(weights)
      |> Enum.map(fn {digit, weight} -> digit * weight end)
      |> Enum.sum()

    remainder = rem(sum, 11)

    expected_check_digit =
      if remainder < 2 do
        remainder
      else
        11 - remainder
      end

    expected_check_digit == check_digit
  end

  def validate_ico_checksum(_), do: false

  # The search returns the page form (entries plus ISIR's stated count and
  # truncation flag) so the caller can tell a complete list from the first 50
  # of more; the bare-list search_insolvency/1 dropped that marker.
  @spec fetch_isir_data(search_params(), keyword()) ::
          {:ok, list(map()), map()}
          | {:error, {:justice_client, term()} | {:no_results, map()}}
  defp fetch_isir_data(%{query: query, type: type}, opts) do
    timeout = Keyword.get(opts, :timeout, 30_000)
    max_results = Keyword.get(opts, :max_results, 20)
    include_details = Keyword.get(opts, :include_details, true)

    # Use different client methods based on search type. An IČO and a name
    # both go to the lustrace search; a case number with "INS" is a detail.
    client_result =
      if type == :case_number and String.contains?(query, "INS") do
        JusticeClient.get_insolvency_details(query)
      else
        JusticeClient.search_insolvency_page(query)
      end

    case client_result do
      {:ok, %{entries: []}} ->
        {:error, {:no_results, %{query: query, type: type}}}

      {:ok, %{entries: results, stated_count: stated, truncated: truncated}} ->
        limited_results = Enum.take(results, max_results)

        coverage = %{
          stated_count: stated,
          truncated: truncated,
          max_results_applied: length(limited_results) < length(results)
        }

        if include_details do
          # Fetch detailed information for each result
          detailed_results = fetch_detailed_results(limited_results, timeout)
          {:ok, detailed_results, coverage}
        else
          {:ok, limited_results, coverage}
        end

      {:ok, single_result} when is_map(single_result) ->
        # Single result from get_insolvency_details: not a list, nothing cut.
        {:ok, [single_result], %{stated_count: nil, truncated: false, max_results_applied: false}}

      {:error, reason} ->
        {:error, {:justice_client, reason}}
    end
  rescue
    e ->
      Logger.error("Exception in fetch_isir_data", exception: inspect(e))
      {:error, {:justice_client, {:exception, e}}}
  end

  @spec fetch_detailed_results(list(map()), integer()) :: list(map())
  defp fetch_detailed_results(results, timeout) do
    results
    |> Task.async_stream(
      fn result ->
        case Map.get(result, :detail_url) do
          nil ->
            result

          detail_url ->
            case fetch_detail_from_url(detail_url, timeout) do
              {:ok, details} -> Map.merge(result, details)
              # Keep original on error
              {:error, _reason} -> result
            end
        end
      end,
      # Don't overwhelm Justice.cz
      max_concurrency: 3,
      timeout: timeout,
      on_timeout: :kill_task
    )
    |> Enum.zip_with(results, fn
      {:ok, detailed}, _found ->
        detailed

      # A detail fetch that ran out of time keeps the entry ISIR found, as a
      # failed one does: dropping it would report a proceeding as absent. The
      # time includes the wait for an ISIR slot (JusticeClient spaces every
      # ISIR request in the VM), so a busy queue alone can end it (#2115).
      {:exit, reason}, found ->
        Logger.warning("ISIR detail fetch ended without details, entry kept",
          reason: inspect(reason)
        )

        found
    end)
  end

  @spec fetch_detail_from_url(String.t(), integer()) :: {:ok, map()} | {:error, term()}
  defp fetch_detail_from_url(url, _timeout) do
    # Extract case ID from URL and fetch details
    case extract_case_id_from_url(url) do
      {:ok, case_id} -> JusticeClient.get_insolvency_details(case_id)
      {:error, reason} -> {:error, reason}
    end
  end

  @doc false
  @spec extract_case_id_from_url(String.t()) :: {:ok, String.t()} | {:error, term()}
  def extract_case_id_from_url(url) when is_binary(url) do
    # Extract case ID from Justice.cz detail URLs
    # Example: /public/detail.do?id=12345 -> "12345"
    case Regex.run(~r/id=([^&]+)/, url) do
      [_, case_id] -> {:ok, case_id}
      _ -> {:error, :cannot_extract_case_id}
    end
  end

  def extract_case_id_from_url(_), do: {:error, :invalid_url}

  @spec fetch_case_details(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  defp fetch_case_details(case_number, _opts) do
    JusticeClient.get_insolvency_details(case_number)
  end

  @spec process_through_pipeline(list(map()), search_params(), keyword()) ::
          {:ok, %{entities: list(map()), raw_sources: list(map()), statistics: map()}}
          | {:error, {:pipeline, term()}}
  defp process_through_pipeline(raw_results, search_params, opts) when is_list(raw_results) do
    results =
      raw_results
      |> Enum.with_index()
      |> Enum.map(fn {raw_data, index} ->
        Logger.debug("Processing result #{index + 1}/#{length(raw_results)}")

        case Pipeline.process_isir_data(raw_data, search_params.case_id, "isir", opts) do
          {:ok, %{entity: entity, raw_source: raw_source}} ->
            {:ok, entity, raw_source}

          {:error, reason} ->
            Logger.warning("Pipeline processing failed for result #{index + 1}",
              reason: inspect(reason)
            )

            {:error, reason}
        end
      end)

    # Separate successful and failed results
    {successful_results, failed_results} = Enum.split_with(results, &match?({:ok, _, _}, &1))

    if not Enum.empty?(failed_results) do
      Logger.warning(
        "Pipeline processing failed for #{length(failed_results)}/#{length(raw_results)} results"
      )
    end

    # Extract entities and raw sources from successful results
    {final_entities, final_raw_sources} =
      successful_results
      |> Enum.reduce({[], []}, fn {:ok, entity, raw_source}, {entities_acc, sources_acc} ->
        {[entity | entities_acc], [raw_source | sources_acc]}
      end)

    # Check if we have any successful results
    case final_entities do
      [] when raw_results != [] ->
        {:error, {:pipeline, :all_processing_failed}}

      [] ->
        {:error,
         {:no_results,
          %{
            query: search_params.query,
            raw_results_count: 0
          }}}

      _ ->
        statistics = %{
          # Simplified for MVP
          entities_created: length(final_entities),
          # Simplified for MVP
          entities_updated: 0,
          processing_errors: length(failed_results)
        }

        {:ok,
         %{
           entities: Enum.reverse(final_entities),
           raw_sources: Enum.reverse(final_raw_sources),
           statistics: statistics
         }}
    end
  rescue
    e ->
      Logger.error("Exception in process_through_pipeline", exception: inspect(e))
      {:error, {:pipeline, {:exception, e}}}
  end

  # Health check helpers

  @spec check_justice_client() :: :ok | {:error, :justice_client_unreachable}
  defp check_justice_client do
    # Simple connectivity test to Justice.cz
    test_query = "TEST"

    case JusticeClient.search_insolvency_page(test_query) do
      {:ok, _results} -> :ok
      # 404 is expected for test query
      {:error, {:api_error, 404}} -> :ok
      # Other API errors indicate connectivity
      {:error, {:api_error, _status}} -> :ok
      {:error, {:request_failed, _reason}} -> {:error, :justice_client_unreachable}
      _ -> {:error, :justice_client_unreachable}
    end
  rescue
    _ -> {:error, :justice_client_unreachable}
  end

  @spec check_pipeline_health() :: :ok | {:error, atom()}
  defp check_pipeline_health do
    case Pipeline.health_check() do
      :ok ->
        :ok

      {:error, issues} when is_list(issues) ->
        # Return the first issue for simplicity
        {:error, List.first(issues, :pipeline_unhealthy)}

      {:error, issue} ->
        {:error, issue}
    end
  end
end
