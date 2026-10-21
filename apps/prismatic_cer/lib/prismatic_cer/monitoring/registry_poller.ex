defmodule PrismaticCer.Monitoring.RegistryPoller do
  @moduledoc """
  Registry change detection through direct polling of Czech registries.

  Implements intelligent polling of:
  - ARES (business registry)
  - ISIR (insolvency register)
  - Commercial Register (company details)

  ## Features

  - Exponential backoff for failed requests
  - ETS-based state caching for change detection
  - Telemetry integration for monitoring
  - Graceful degradation when registries unavailable

  ## Architecture

  ```
  RegistryPoller
  ├── poll_ares/2      - Business registry changes
  ├── poll_isir/2      - Insolvency registry changes
  ├── poll_or/2        - Commercial register changes
  └── detect_changes/3 - Unified change detection
  ```
  """

  require Logger

  alias PrismaticCer.{Cache, Telemetry}
  alias PrismaticOsintSources.Adapters.Czech.{Ares, CommercialRegister, Isir}

  @type entity_id :: String.t()
  @type registry_source :: :ares | :isir | :commercial_register
  @type poll_result :: {:ok, map()} | {:error, term()}
  @type change :: %{
          source: registry_source(),
          type: atom(),
          severity: :info | :warning | :critical,
          previous: term(),
          current: term(),
          detected_at: DateTime.t()
        }

  # Retry configuration
  @max_retries 3
  @base_backoff_ms 1_000
  @max_backoff_ms 30_000

  # Cache TTL for registry state (24 hours)
  @state_cache_ttl 86_400

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Polls all configured registries for an entity and detects changes.

  ## Parameters

  - `entity_id` - ICO or entity identifier
  - `sources` - List of sources to poll (default: all)
  - `opts` - Options:
    - `:force_refresh` - Bypass cache (default: false)
    - `:timeout` - Timeout per source in ms (default: 15_000)

  ## Returns

  - `{:ok, %{state: map(), changes: [change()]}}` - Current state and detected changes
  - `{:error, reason}` - Error with reason
  """
  @spec poll_all(entity_id(), [registry_source()], keyword()) ::
          {:ok, %{state: map(), changes: [change()]}} | {:error, term()}
  def poll_all(entity_id, sources \\ [:ares, :isir, :commercial_register], opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 15_000)

    # Fetch previous state from cache
    previous_state = get_cached_state(entity_id)

    # Poll all sources in parallel with timeout protection
    tasks =
      sources
      |> Enum.map(fn source ->
        Task.async(fn ->
          result = poll_source(entity_id, source, opts)
          {source, result}
        end)
      end)

    # Collect results with timeout
    results =
      tasks
      |> Task.yield_many(timeout)
      |> Enum.map(fn {task, result} ->
        case result do
          {:ok, {source, poll_result}} ->
            {source, poll_result}

          nil ->
            Task.shutdown(task, :brutal_kill)
            source = extract_source_from_task(task, sources)
            Logger.warning("Registry poll timeout for #{entity_id}:#{source}")
            {source, {:error, :timeout}}
        end
      end)
      |> Map.new()

    # Build current state from successful polls
    current_state = build_current_state(results)

    # Check if all sources failed
    all_failed = Enum.all?(results, fn {_, result} -> match?({:error, _}, result) end)

    if all_failed and map_size(results) > 0 do
      # All sources failed - return error
      errors =
        Enum.map(results, fn {source, {:error, reason}} -> {source, reason} end) |> Map.new()

      {:error, {:all_sources_failed, errors}}
    else
      # At least one source succeeded - detect changes
      changes = detect_all_changes(entity_id, previous_state, current_state)

      # Cache the new state
      cache_state(entity_id, current_state)

      # Emit telemetry
      Enum.each(sources, fn source ->
        case Map.get(results, source) do
          {:ok, _} ->
            Telemetry.emit_monitoring_check(entity_id, source, %{
              status: :success,
              changes: length(changes)
            })

          {:error, reason} ->
            Telemetry.emit_monitoring_check(entity_id, source, %{status: :error, reason: reason})
        end
      end)

      {:ok, %{state: current_state, changes: changes}}
    end
  end

  @doc """
  Polls a single registry source with retry logic.
  """
  @spec poll_source(entity_id(), registry_source(), keyword()) :: poll_result()
  def poll_source(entity_id, source, opts \\ []) do
    poll_with_retry(entity_id, source, opts, 0)
  end

  @doc """
  Gets the cached state for an entity.
  """
  @spec get_cached_state(entity_id()) :: map()
  def get_cached_state(entity_id) do
    case Cache.get(:cer_monitoring, "registry_state:#{entity_id}") do
      {:ok, state} -> state
      :miss -> %{}
    end
  end

  @doc """
  Clears the cached state for an entity.
  """
  @spec clear_cached_state(entity_id()) :: :ok
  def clear_cached_state(entity_id) do
    Cache.delete(:cer_monitoring, "registry_state:#{entity_id}")
  end

  # ============================================================================
  # Private Functions - Polling
  # ============================================================================

  defp poll_with_retry(entity_id, source, opts, retry_count) when retry_count < @max_retries do
    case do_poll(entity_id, source, opts) do
      {:ok, data} ->
        {:ok, data}

      {:error, _reason} when retry_count < @max_retries - 1 ->
        backoff = calculate_backoff(retry_count)

        Logger.debug(
          "Retry #{retry_count + 1}/#{@max_retries} for #{source}:#{entity_id} after #{backoff}ms"
        )

        # Use receive/after pattern for OTP-compliant non-blocking delay
        receive do
        after
          backoff -> poll_with_retry(entity_id, source, opts, retry_count + 1)
        end

      {:error, reason} ->
        Logger.warning(
          "Registry poll failed after #{@max_retries} retries: #{source}:#{entity_id}, reason: #{inspect(reason)}"
        )

        {:error, reason}
    end
  end

  defp poll_with_retry(_entity_id, _source, _opts, _retry_count) do
    {:error, :max_retries_exceeded}
  end

  defp do_poll(entity_id, :ares, _opts) do
    case Ares.get_by_ico(entity_id) do
      {:ok, company} ->
        {:ok,
         %{
           name: get_in(company, [:data, :name]) || company.title,
           status: get_in(company, [:data, :status]) || company.status,
           legal_form: get_in(company, [:data, :legal_form]) || company.legal_form,
           address: get_in(company, [:data, :address]) || company.address,
           registration_date: get_in(company, [:data, :registration_date]),
           statutory_representatives: get_in(company, [:data, :statutory_representatives]) || [],
           polled_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }}

      {:error, reason} ->
        {:error, {:ares_error, reason}}
    end
  rescue
    e ->
      Logger.error("ARES poll exception for #{entity_id}: #{inspect(e)}")
      {:error, {:ares_exception, e}}
  end

  defp do_poll(entity_id, :isir, _opts) do
    case Isir.search_by_ico(entity_id) do
      {:ok, proceedings} ->
        {:ok,
         %{
           has_proceedings: proceedings != [],
           proceedings:
             Enum.map(proceedings, fn p ->
               %{
                 case_number: p.data.case_number,
                 type: p.data.proceeding_type,
                 status: p.data.status,
                 filing_date: p.data.filing_date
               }
             end),
           total_proceedings: length(proceedings),
           active_proceedings:
             Enum.count(
               proceedings,
               &(get_in(&1, [:data, :status]) in ["active", "AKTIVNI", :active])
             ),
           polled_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }}

      {:error, reason} ->
        {:error, {:isir_error, reason}}
    end
  rescue
    e ->
      Logger.error("ISIR poll exception for #{entity_id}: #{inspect(e)}")
      {:error, {:isir_exception, e}}
  end

  defp do_poll(entity_id, :commercial_register, _opts) do
    case CommercialRegister.get_details(entity_id) do
      {:ok, company} ->
        {:ok,
         %{
           company_name: company.company_name,
           legal_form: company.legal_form,
           registered_office: company.registered_office,
           status: company.status,
           registration_date: company.registration_date,
           share_capital: company.share_capital,
           statutory_body: company.statutory_body,
           other_facts: company.other_facts,
           polled_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }}

      {:error, reason} ->
        {:error, {:commercial_register_error, reason}}
    end
  rescue
    e ->
      Logger.error("Commercial Register poll exception for #{entity_id}: #{inspect(e)}")
      {:error, {:commercial_register_exception, e}}
  end

  # ============================================================================
  # Private Functions - Change Detection
  # ============================================================================

  defp detect_all_changes(entity_id, previous_state, current_state) do
    changes = []

    # ARES changes
    changes =
      changes ++
        detect_ares_changes(
          entity_id,
          Map.get(previous_state, :ares, %{}),
          Map.get(current_state, :ares, %{})
        )

    # ISIR changes
    changes =
      changes ++
        detect_isir_changes(
          entity_id,
          Map.get(previous_state, :isir, %{}),
          Map.get(current_state, :isir, %{})
        )

    # Commercial Register changes
    changes =
      changes ++
        detect_or_changes(
          entity_id,
          Map.get(previous_state, :commercial_register, %{}),
          Map.get(current_state, :commercial_register, %{})
        )

    changes
  end

  defp detect_ares_changes(_entity_id, previous, _current) when previous == %{} do
    # First poll - no changes to detect
    []
  end

  defp detect_ares_changes(_entity_id, _previous, current) when current == %{} do
    # Current poll failed - no changes
    []
  end

  defp detect_ares_changes(entity_id, previous, current) do
    changes = []
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Check status change
    changes =
      if Map.get(previous, :status) != Map.get(current, :status) do
        severity =
          determine_status_severity(Map.get(previous, :status), Map.get(current, :status))

        [
          %{
            source: :ares,
            type: :status_change,
            severity: severity,
            previous: Map.get(previous, :status),
            current: Map.get(current, :status),
            entity_id: entity_id,
            detected_at: now
          }
          | changes
        ]
      else
        changes
      end

    # Check name change
    changes =
      if Map.get(previous, :name) != Map.get(current, :name) and Map.get(current, :name) != nil do
        [
          %{
            source: :ares,
            type: :name_change,
            severity: :warning,
            previous: Map.get(previous, :name),
            current: Map.get(current, :name),
            entity_id: entity_id,
            detected_at: now
          }
          | changes
        ]
      else
        changes
      end

    # Check address change
    changes =
      if Map.get(previous, :address) != Map.get(current, :address) and
           Map.get(current, :address) != nil do
        [
          %{
            source: :ares,
            type: :address_change,
            severity: :info,
            previous: Map.get(previous, :address),
            current: Map.get(current, :address),
            entity_id: entity_id,
            detected_at: now
          }
          | changes
        ]
      else
        changes
      end

    # Check statutory representative change
    prev_reps = Map.get(previous, :statutory_representatives, []) |> MapSet.new()
    curr_reps = Map.get(current, :statutory_representatives, []) |> MapSet.new()

    changes =
      if prev_reps != curr_reps do
        [
          %{
            source: :ares,
            type: :statutory_representative_change,
            severity: :warning,
            previous: MapSet.to_list(prev_reps),
            current: MapSet.to_list(curr_reps),
            entity_id: entity_id,
            detected_at: now
          }
          | changes
        ]
      else
        changes
      end

    changes
  end

  defp detect_isir_changes(_entity_id, previous, _current) when previous == %{} do
    []
  end

  defp detect_isir_changes(_entity_id, _previous, current) when current == %{} do
    []
  end

  defp detect_isir_changes(entity_id, previous, current) do
    changes = []
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Check for new insolvency proceedings
    prev_cases = MapSet.new(Map.get(previous, :proceedings, []), & &1.case_number)
    curr_cases = MapSet.new(Map.get(current, :proceedings, []), & &1.case_number)
    new_cases = MapSet.difference(curr_cases, prev_cases)

    changes =
      if Enum.empty?(new_cases) do
        changes
      else
        [
          %{
            source: :isir,
            type: :new_insolvency_proceeding,
            severity: :critical,
            previous: MapSet.to_list(prev_cases),
            current: MapSet.to_list(curr_cases),
            new_cases: MapSet.to_list(new_cases),
            entity_id: entity_id,
            detected_at: now
          }
          | changes
        ]
      end

    # Check for resolved proceedings
    resolved_cases = MapSet.difference(prev_cases, curr_cases)

    changes =
      if Enum.empty?(resolved_cases) do
        changes
      else
        [
          %{
            source: :isir,
            type: :insolvency_resolved,
            severity: :info,
            previous: MapSet.to_list(prev_cases),
            current: MapSet.to_list(curr_cases),
            resolved_cases: MapSet.to_list(resolved_cases),
            entity_id: entity_id,
            detected_at: now
          }
          | changes
        ]
      end

    # Check active proceedings count change
    prev_active = Map.get(previous, :active_proceedings, 0)
    curr_active = Map.get(current, :active_proceedings, 0)

    changes =
      if curr_active > prev_active do
        [
          %{
            source: :isir,
            type: :active_proceedings_increased,
            severity: :critical,
            previous: prev_active,
            current: curr_active,
            entity_id: entity_id,
            detected_at: now
          }
          | changes
        ]
      else
        changes
      end

    changes
  end

  defp detect_or_changes(_entity_id, previous, _current) when previous == %{} do
    []
  end

  defp detect_or_changes(_entity_id, _previous, current) when current == %{} do
    []
  end

  defp detect_or_changes(entity_id, previous, current) do
    changes = []
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Check status change
    changes =
      if Map.get(previous, :status) != Map.get(current, :status) do
        severity =
          determine_status_severity(Map.get(previous, :status), Map.get(current, :status))

        [
          %{
            source: :commercial_register,
            type: :status_change,
            severity: severity,
            previous: Map.get(previous, :status),
            current: Map.get(current, :status),
            entity_id: entity_id,
            detected_at: now
          }
          | changes
        ]
      else
        changes
      end

    # Check statutory body changes
    prev_body = Map.get(previous, :statutory_body, %{}) |> normalize_statutory_body()
    curr_body = Map.get(current, :statutory_body, %{}) |> normalize_statutory_body()

    changes =
      if prev_body != curr_body do
        [
          %{
            source: :commercial_register,
            type: :statutory_body_change,
            severity: :warning,
            previous: prev_body,
            current: curr_body,
            entity_id: entity_id,
            detected_at: now
          }
          | changes
        ]
      else
        changes
      end

    # Check share capital change
    prev_capital = normalize_share_capital(Map.get(previous, :share_capital))
    curr_capital = normalize_share_capital(Map.get(current, :share_capital))

    changes =
      if prev_capital != curr_capital and prev_capital != nil do
        severity = if curr_capital < prev_capital, do: :warning, else: :info

        [
          %{
            source: :commercial_register,
            type: :share_capital_change,
            severity: severity,
            previous: prev_capital,
            current: curr_capital,
            entity_id: entity_id,
            detected_at: now
          }
          | changes
        ]
      else
        changes
      end

    # Check for new "other facts" (liquidation, restrictions, etc.)
    prev_facts = Map.get(previous, :other_facts) || ""
    curr_facts = Map.get(current, :other_facts) || ""

    changes =
      if prev_facts != curr_facts and detect_critical_facts(curr_facts) do
        [
          %{
            source: :commercial_register,
            type: :critical_facts_change,
            severity: :critical,
            previous: prev_facts,
            current: curr_facts,
            entity_id: entity_id,
            detected_at: now
          }
          | changes
        ]
      else
        changes
      end

    changes
  end

  # ============================================================================
  # Private Functions - Helpers
  # ============================================================================

  defp calculate_backoff(retry_count) do
    backoff = (@base_backoff_ms * :math.pow(2, retry_count)) |> round()
    # Add jitter (0-25% of backoff)
    jitter = :rand.uniform(div(backoff, 4))
    min(backoff + jitter, @max_backoff_ms)
  end

  defp build_current_state(results) do
    results
    |> Enum.filter(fn {_source, result} -> match?({:ok, _}, result) end)
    |> Enum.map(fn {source, {:ok, data}} -> {source, data} end)
    |> Map.new()
  end

  defp cache_state(entity_id, state) do
    Cache.put(:cer_monitoring, "registry_state:#{entity_id}", state, ttl: @state_cache_ttl)
  end

  defp extract_source_from_task(_task, [source | _]), do: source
  defp extract_source_from_task(_task, []), do: :unknown

  defp determine_status_severity(previous, current) do
    prev_lower = normalize_status_string(previous)
    curr_lower = normalize_status_string(current)

    cond do
      # Transition to inactive/liquidation is critical
      curr_lower in ["likvidace", "v likvidaci", "zaniklý", "vymazán", "inactive", "liquidation"] ->
        :critical

      # Transition from inactive to active is good news
      prev_lower in ["likvidace", "v likvidaci", "zaniklý", "inactive"] and
          curr_lower == "aktivni" ->
        :info

      # Any other change is a warning
      true ->
        :warning
    end
  end

  defp normalize_status_string(nil), do: ""

  defp normalize_status_string(status) when is_atom(status),
    do: Atom.to_string(status) |> String.downcase()

  defp normalize_status_string(status) when is_binary(status), do: String.downcase(status)
  defp normalize_status_string(_), do: ""

  defp normalize_statutory_body(nil), do: %{}
  defp normalize_statutory_body(body) when is_map(body), do: body
  defp normalize_statutory_body(_), do: %{}

  defp normalize_share_capital(nil), do: nil
  defp normalize_share_capital(%{amount: amount}) when is_number(amount), do: amount
  defp normalize_share_capital(%Decimal{} = d), do: Decimal.to_float(d)
  defp normalize_share_capital(amount) when is_number(amount), do: amount
  defp normalize_share_capital(_), do: nil

  defp detect_critical_facts(nil), do: false
  defp detect_critical_facts(""), do: false

  defp detect_critical_facts(facts) when is_binary(facts) do
    facts_lower = String.downcase(facts)

    critical_patterns = [
      "likvidace",
      "konkurs",
      "insolvenc",
      "zákaz",
      "exekuc",
      "trestní",
      "omezení",
      "vymazání"
    ]

    Enum.any?(critical_patterns, &String.contains?(facts_lower, &1))
  end
end
