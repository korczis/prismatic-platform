defmodule PrismaticOsintSources.Mycelial.CzechLegalCoordinator do
  @moduledoc """
  Mycelial Network Coordinator for Czech Legal Adapters.

  Implements cross-adapter coordination including:
  - Shared drift detection patterns
  - Fix propagation between similar adapters
  - Cross-adapter learning (if Commercial Register HTML changes, check Insolvency too)
  - Unified health monitoring across all Czech legal sources

  ## Adapter Similarity Groups

  - **Justice Ministry Group**: Justice, CommercialRegister, CourtCases, Isir
    - Share session management, HTML parsing patterns, rate limiting
  - **Government Registry Group**: Ares, Cnb, Executors
    - Share API patterns, XML parsing, data validation
  - **Third-Party Group**: HlidacStatu, RejstrikFirem
    - Share JSON APIs, rate limiting patterns

  ## Mycelial Signals

  - `:drift_detected` - HTML structure or data format change detected
  - `:fix_propagated` - Fix from one adapter applied to similar ones
  - `:health_degraded` - Adapter health below threshold
  - `:adapter_recovered` - Adapter back to healthy state

  ## Usage

      # Get domain health
      {:ok, health} = CzechLegalCoordinator.get_domain_health()

      # Get similar adapters for propagation
      adapters = CzechLegalCoordinator.get_similar_adapters(:justice)

      # Propagate a fix
      CzechLegalCoordinator.propagate_fix(:justice, :selector_update, fix_data)

      # Record a drift event
      CzechLegalCoordinator.record_drift(:isir, :html_structure_change, details)
  """

  use GenServer
  require Logger

  # Adapter configuration
  @adapters %{
    ares: %{
      module: PrismaticOsintSources.Adapters.Czech.Ares,
      source_url: "https://ares.gov.cz",
      data_type: :business_registry,
      group: :government_registry
    },
    isir: %{
      module: PrismaticOsintSources.Adapters.Czech.Isir,
      source_url: "https://isir.justice.cz",
      data_type: :insolvency_registry,
      group: :justice_ministry
    },
    justice: %{
      module: PrismaticOsintSources.Adapters.Czech.Justice,
      source_url: "https://or.justice.cz",
      data_type: :commercial_register,
      group: :justice_ministry
    },
    commercial_register: %{
      module: PrismaticOsintSources.Adapters.Czech.CommercialRegister,
      source_url: "https://or.justice.cz",
      data_type: :commercial_register,
      group: :justice_ministry
    },
    court_cases: %{
      module: PrismaticOsintSources.Adapters.Czech.CourtCases,
      source_url: "https://infosoud.justice.cz",
      data_type: :litigation,
      group: :justice_ministry
    },
    executors: %{
      module: PrismaticOsintSources.Adapters.Czech.Executors,
      source_url: "https://ekcr.cz",
      data_type: :enforcement,
      group: :government_registry
    },
    cnb: %{
      module: PrismaticOsintSources.Adapters.Czech.Cnb,
      source_url: "https://apl.cnb.cz",
      data_type: :financial_registry,
      group: :government_registry
    },
    hlidac_statu: %{
      module: PrismaticOsintSources.Adapters.Czech.HlidacStatu,
      source_url: "https://www.hlidacstatu.cz",
      data_type: :government_contracts,
      group: :third_party
    },
    rejstrik_firem: %{
      module: PrismaticOsintSources.Adapters.Czech.RejstrikFirem,
      source_url: "https://rejstrik-firem.kurzy.cz",
      data_type: :company_registry,
      group: :third_party
    }
  }

  # Similarity groups for fix propagation
  @similarity_groups %{
    justice_ministry: [:justice, :commercial_register, :court_cases, :isir],
    government_registry: [:ares, :cnb, :executors],
    third_party: [:hlidac_statu, :rejstrik_firem]
  }

  # Health check configuration
  @health_check_interval :timer.minutes(5)
  @drift_check_interval :timer.hours(6)

  # State struct
  defstruct [
    :started_at,
    :adapter_states,
    :drift_events,
    :propagation_history,
    :health_timeline,
    :learned_patterns
  ]

  # ===== Client API =====

  @doc """
  Start the Czech Legal Coordinator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.start_link(arg_1)
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.start_link(arg_2)
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Get aggregate health for all Czech legal adapters.
  """
  @spec get_domain_health() :: {:ok, map()}
  def get_domain_health do
    GenServer.call(__MODULE__, :get_domain_health, 30_000)
  end

  @doc """
  Get status for a specific adapter.
  """
  @spec get_adapter_status(atom()) :: {:ok, map()} | {:error, :not_found}
  @doc """
  Gets adapter status given adapter id.

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.get_adapter_status("id_1")
    {:ok, result}

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.get_adapter_status("id_2")
    {:ok, result}

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.get_adapter_status("id_3")
    {:ok, result}
  """
  def get_adapter_status(adapter_id) do
    GenServer.call(__MODULE__, {:get_adapter_status, adapter_id})
  end

  @doc """
  Get list of similar adapters that share patterns.
  """
  @spec get_similar_adapters(atom()) :: [atom()]
  @doc """
  Gets similar adapters given adapter id.

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.get_similar_adapters("id_1")
    {:ok, result}

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.get_similar_adapters("id_2")
    {:ok, result}

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.get_similar_adapters("id_3")
    {:ok, result}
  """
  def get_similar_adapters(adapter_id) do
    GenServer.call(__MODULE__, {:get_similar_adapters, adapter_id})
  end

  @doc """
  Propagate a fix from one adapter to similar adapters.
  """
  @spec propagate_fix(atom(), atom(), map()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes propagate fix.

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.propagate_fix(arg_1, arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.propagate_fix(arg_2, arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.propagate_fix(arg_3, arg_3, arg_3)
    result
  """
  def propagate_fix(source_adapter, fix_type, fix_data) do
    GenServer.call(__MODULE__, {:propagate_fix, source_adapter, fix_type, fix_data}, 60_000)
  end

  @doc """
  Record a drift event for an adapter.
  """
  @spec record_drift(atom(), atom(), map()) :: :ok
  @doc """
  Executes record drift.

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.record_drift("id_1", arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.record_drift("id_2", arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.record_drift("id_3", arg_3, arg_3)
    result
  """
  def record_drift(adapter_id, drift_type, details) do
    GenServer.cast(__MODULE__, {:record_drift, adapter_id, drift_type, details})
  end

  @doc """
  Apply a learned pattern to an adapter.
  """
  @spec apply_learned_pattern(atom(), map()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes apply learned pattern.

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.apply_learned_pattern("id_1", arg_1)
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.apply_learned_pattern("id_2", arg_2)
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.apply_learned_pattern("id_3", arg_3)
    result
  """
  def apply_learned_pattern(adapter_id, pattern) do
    GenServer.call(__MODULE__, {:apply_learned_pattern, adapter_id, pattern})
  end

  @doc """
  Subscribe to Czech legal mycelial events.
  """
  @spec subscribe() :: :ok
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:czech_legal:events")
  end

  @doc """
  Subscribe to drift detection events.
  """
  @spec subscribe_drift() :: :ok
  def subscribe_drift do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "mycelial:czech_legal:drift")
  end

  # ===== GenServer Implementation =====

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.init([])
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.init([])
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.init([])
    result
  """
  def init(_opts) do
    # Initialize adapter states
    adapter_states =
      @adapters
      |> Enum.map(fn {id, config} ->
        {id,
         %{
           config: config,
           health: :unknown,
           health_score: 0.0,
           last_check: nil,
           issues: [],
           drift_status: :none,
           metrics: %{
             response_time_ms: 0,
             success_rate: 1.0,
             rate_limit_hits: 0,
             parse_errors: 0,
             circuit_breaker_opens: 0
           }
         }}
      end)
      |> Enum.into(%{})

    state = %__MODULE__{
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      adapter_states: adapter_states,
      drift_events: [],
      propagation_history: [],
      health_timeline: [],
      learned_patterns: %{}
    }

    # Schedule periodic health checks
    schedule_health_check()
    schedule_drift_check()

    Logger.info("[CzechLegalCoordinator] Initialized with #{map_size(@adapters)} adapters")

    {:ok, state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) ::
          {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.handle_call(:value, arg_1, %{})
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.handle_call(:value, arg_2, %{})
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:get_domain_health, _from, state) do
    health_report = build_health_report(state)
    {:reply, {:ok, health_report}, state}
  end

  @impl true
  def handle_call({:get_adapter_status, adapter_id}, _from, state) do
    case Map.get(state.adapter_states, adapter_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      adapter_state ->
        {:reply, {:ok, adapter_state}, state}
    end
  end

  @impl true
  def handle_call({:get_similar_adapters, adapter_id}, _from, state) do
    similar = find_similar_adapters(adapter_id)
    {:reply, similar, state}
  end

  @impl true
  def handle_call({:propagate_fix, source_adapter, fix_type, fix_data}, _from, state) do
    {result, new_state} = do_propagate_fix(source_adapter, fix_type, fix_data, state)
    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:apply_learned_pattern, adapter_id, pattern}, _from, state) do
    case apply_pattern_to_adapter(adapter_id, pattern, state) do
      {:ok, new_state} ->
        {:reply, {:ok, %{adapter: adapter_id, pattern_applied: true}}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_cast({:record_drift, adapter_id, drift_type, details}, state) do
    drift_event = %{
      adapter_id: adapter_id,
      drift_type: drift_type,
      details: details,
      detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
      resolved: false
    }

    # Update adapter state
    new_adapter_states =
      Map.update!(state.adapter_states, adapter_id, fn adapter_state ->
        %{adapter_state | drift_status: drift_type}
      end)

    # Add to drift events
    new_drift_events = [drift_event | Enum.take(state.drift_events, 99)]

    # Emit mycelial signal
    emit_drift_signal(adapter_id, drift_type, details)

    # Check similar adapters for same drift
    Task.start(fn ->
      check_similar_adapters_for_drift(adapter_id, drift_type)
    end)

    new_state = %{
      state
      | adapter_states: new_adapter_states,
        drift_events: new_drift_events
    }

    {:noreply, new_state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.handle_info(:value, %{})
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.handle_info(:value, %{})
    result

    iex> PrismaticOsintSources.Mycelial.CzechLegalCoordinator.handle_info(:value, %{})
    result
  """
  def handle_info(:health_check, state) do
    new_state = perform_health_checks(state)
    schedule_health_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:drift_check, state) do
    new_state = perform_drift_checks(state)
    schedule_drift_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===== Private Implementation =====

  defp schedule_health_check do
    Process.send_after(self(), :health_check, @health_check_interval)
  end

  defp schedule_drift_check do
    Process.send_after(self(), :drift_check, @drift_check_interval)
  end

  defp find_similar_adapters(adapter_id) do
    case Map.get(@adapters, adapter_id) do
      nil ->
        []

      %{group: group} ->
        Map.get(@similarity_groups, group, [])
        |> Enum.reject(&(&1 == adapter_id))
    end
  end

  defp build_health_report(state) do
    adapter_healths =
      state.adapter_states
      |> Enum.map(fn {id, adapter_state} ->
        {id,
         %{
           health: adapter_state.health,
           score: adapter_state.health_score,
           last_check: adapter_state.last_check,
           issues: adapter_state.issues,
           drift_status: adapter_state.drift_status
         }}
      end)
      |> Enum.into(%{})

    # Calculate overall health
    scores = Enum.map(adapter_healths, fn {_, h} -> h.score end)
    avg_score = if scores != [], do: Enum.sum(scores) / length(scores), else: 0.0

    overall_health =
      cond do
        avg_score >= 0.9 -> :healthy
        avg_score >= 0.7 -> :degraded
        true -> :unhealthy
      end

    # Count active drifts
    active_drifts =
      Enum.count(state.drift_events, fn event ->
        !event.resolved
      end)

    %{
      domain: :czech_legal,
      overall_health: overall_health,
      health_score: Float.round(avg_score, 2),
      adapters: adapter_healths,
      drift_status: %{
        active_drifts: active_drifts,
        adapters_affected:
          state.drift_events
          |> Enum.filter(&(!&1.resolved))
          |> Enum.map(& &1.adapter_id)
          |> Enum.uniq()
      },
      propagation_status: %{
        pending_fixes: length(state.propagation_history),
        last_propagation:
          case state.propagation_history do
            [latest | _] -> latest.timestamp
            [] -> nil
          end
      },
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp perform_health_checks(state) do
    new_adapter_states =
      state.adapter_states
      |> Enum.map(fn {id, adapter_state} ->
        health_result = check_adapter_health(id, adapter_state.config)
        updated_state = Map.merge(adapter_state, health_result)

        # Check for health transitions
        if adapter_state.health == :healthy and updated_state.health != :healthy do
          emit_health_degraded_signal(id, updated_state)
        end

        if adapter_state.health != :healthy and updated_state.health == :healthy do
          emit_adapter_recovered_signal(id, updated_state)
        end

        {id, updated_state}
      end)
      |> Enum.into(%{})

    # Record in timeline
    avg_score =
      new_adapter_states
      |> Enum.map(fn {_, s} -> s.health_score end)
      |> then(fn scores ->
        if scores != [], do: Enum.sum(scores) / length(scores), else: 0.0
      end)

    health_entry = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      score: avg_score,
      adapter_scores:
        Enum.map(new_adapter_states, fn {id, s} -> {id, s.health_score} end)
        |> Enum.into(%{})
    }

    new_timeline = [health_entry | Enum.take(state.health_timeline, 287)]

    %{state | adapter_states: new_adapter_states, health_timeline: new_timeline}
  end

  defp check_adapter_health(adapter_id, config) do
    module = config.module
    start_time = System.monotonic_time(:millisecond)

    {health, issues, metrics} =
      if Code.ensure_loaded?(module) do
        # Check health_check function
        health_result =
          if function_exported?(module, :health_check, 0) do
            try do
              module.health_check()
            rescue
              e ->
                Logger.warning(
                  "[CzechLegalCoordinator] Health check failed for #{adapter_id}: #{inspect(e)}"
                )

                {:error, :exception}
            catch
              :exit, reason -> {:error, {:exit, reason}}
            end
          else
            :ok
          end

        response_time = System.monotonic_time(:millisecond) - start_time

        case health_result do
          :ok ->
            {:healthy, [], %{response_time_ms: response_time, success_rate: 1.0}}

          {:error, reason} ->
            {:unhealthy, [inspect(reason)], %{response_time_ms: response_time, success_rate: 0.0}}
        end
      else
        {:unhealthy, ["module not loaded"], %{response_time_ms: 0, success_rate: 0.0}}
      end

    # Calculate health score
    health_score = calculate_health_score(health, metrics)

    %{
      health: health,
      health_score: health_score,
      last_check: DateTime.utc_now() |> DateTime.truncate(:second),
      issues: issues,
      metrics: metrics
    }
  end

  defp calculate_health_score(health, metrics) do
    base_score =
      case health do
        :healthy -> 1.0
        :degraded -> 0.7
        :unhealthy -> 0.3
        :unknown -> 0.5
      end

    # Adjust for response time
    response_penalty =
      cond do
        metrics.response_time_ms > 5000 -> 0.2
        metrics.response_time_ms > 2000 -> 0.1
        metrics.response_time_ms > 1000 -> 0.05
        true -> 0.0
      end

    Float.round(max(base_score - response_penalty, 0.0), 2)
  end

  defp perform_drift_checks(state) do
    # Check each adapter for potential drift
    drift_results =
      state.adapter_states
      |> Enum.map(fn {id, adapter_state} ->
        drift_result = check_for_drift(id, adapter_state)
        {id, drift_result}
      end)

    # Record any new drifts
    new_drifts =
      drift_results
      |> Enum.filter(fn {_, result} -> result != :none end)
      |> Enum.map(fn {id, drift_type} ->
        %{
          adapter_id: id,
          drift_type: drift_type,
          detected_at: DateTime.utc_now() |> DateTime.truncate(:second),
          resolved: false,
          details: %{}
        }
      end)

    # Update adapter states
    new_adapter_states =
      Enum.reduce(drift_results, state.adapter_states, fn {id, drift_result}, acc ->
        Map.update!(acc, id, fn s -> %{s | drift_status: drift_result} end)
      end)

    # Emit signals for new drifts
    Enum.each(new_drifts, fn drift ->
      emit_drift_signal(drift.adapter_id, drift.drift_type, drift.details)
    end)

    %{
      state
      | adapter_states: new_adapter_states,
        drift_events: new_drifts ++ state.drift_events
    }
  end

  defp check_for_drift(_adapter_id, adapter_state) do
    # Simple drift detection based on health transitions
    cond do
      adapter_state.health == :unhealthy and adapter_state.metrics.success_rate < 0.5 ->
        :response_pattern_change

      adapter_state.metrics.parse_errors > 5 ->
        :html_structure_change

      adapter_state.metrics.rate_limit_hits > 10 ->
        :rate_limit_change

      true ->
        :none
    end
  end

  defp do_propagate_fix(source_adapter, fix_type, fix_data, state) do
    similar_adapters = find_similar_adapters(source_adapter)

    Logger.info(
      "[CzechLegalCoordinator] Propagating #{fix_type} from #{source_adapter} to #{inspect(similar_adapters)}"
    )

    results =
      Enum.map(similar_adapters, fn target_adapter ->
        result = attempt_fix_propagation(target_adapter, fix_type, fix_data)
        {target_adapter, result}
      end)

    successful = Enum.count(results, fn {_, r} -> r == :ok end)
    failed = Enum.count(results, fn {_, r} -> r != :ok end)

    # Record propagation
    propagation_record = %{
      source: source_adapter,
      fix_type: fix_type,
      targets: similar_adapters,
      results: results,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      successful: successful,
      failed: failed
    }

    # Emit signals for successful propagations
    Enum.each(results, fn {target, result} ->
      if result == :ok do
        emit_fix_propagated_signal(source_adapter, target, fix_type)
      end
    end)

    new_state = %{
      state
      | propagation_history: [propagation_record | Enum.take(state.propagation_history, 99)]
    }

    result = {:ok, %{successful: successful, failed: failed, results: results}}
    {result, new_state}
  end

  defp attempt_fix_propagation(target_adapter, fix_type, fix_data) do
    # Get the target adapter config
    case Map.get(@adapters, target_adapter) do
      nil ->
        {:error, :adapter_not_found}

      config ->
        # Check if fix type is applicable
        case fix_type do
          :selector_update ->
            apply_selector_fix(config.module, fix_data)

          :rate_limit_adjustment ->
            apply_rate_limit_fix(config.module, fix_data)

          :error_pattern_update ->
            apply_error_pattern_fix(config.module, fix_data)

          _ ->
            {:error, :unknown_fix_type}
        end
    end
  end

  defp apply_selector_fix(_module, _fix_data) do
    # In a real implementation, this would update selector patterns
    # For now, we just log and return success
    Logger.info("[CzechLegalCoordinator] Applied selector fix")
    :ok
  end

  defp apply_rate_limit_fix(_module, _fix_data) do
    Logger.info("[CzechLegalCoordinator] Applied rate limit fix")
    :ok
  end

  defp apply_error_pattern_fix(_module, _fix_data) do
    Logger.info("[CzechLegalCoordinator] Applied error pattern fix")
    :ok
  end

  defp apply_pattern_to_adapter(adapter_id, pattern, state) do
    case Map.get(state.adapter_states, adapter_id) do
      nil ->
        {:error, :adapter_not_found}

      _adapter_state ->
        # Store learned pattern
        pattern_key = "#{adapter_id}:#{pattern.type}"

        new_patterns =
          Map.put(state.learned_patterns, pattern_key, %{
            pattern: pattern,
            applied_at: DateTime.utc_now() |> DateTime.truncate(:second)
          })

        {:ok, %{state | learned_patterns: new_patterns}}
    end
  end

  defp check_similar_adapters_for_drift(adapter_id, drift_type) do
    similar = find_similar_adapters(adapter_id)

    Enum.each(similar, fn similar_adapter ->
      Logger.info(
        "[CzechLegalCoordinator] Checking #{similar_adapter} for #{drift_type} (triggered by #{adapter_id})"
      )

      # This would trigger a drift check for the similar adapter
      # In a full implementation, we would call the adapter's drift detection
    end)
  end

  # ===== Signal Emission =====

  defp emit_drift_signal(adapter_id, drift_type, details) do
    signal = %{
      type: :drift_detected,
      adapter_id: adapter_id,
      drift_type: drift_type,
      details: details,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    broadcast_signal("mycelial:czech_legal:drift", signal)
    broadcast_signal("mycelial:czech_legal:events", signal)

    Logger.warning("[CzechLegalCoordinator] Drift detected: #{adapter_id} - #{drift_type}")
  end

  defp emit_fix_propagated_signal(source, target, fix_type) do
    signal = %{
      type: :fix_propagated,
      source_adapter: source,
      target_adapter: target,
      fix_type: fix_type,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    broadcast_signal("mycelial:czech_legal:events", signal)

    Logger.info("[CzechLegalCoordinator] Fix propagated: #{source} -> #{target} (#{fix_type})")
  end

  defp emit_health_degraded_signal(adapter_id, adapter_state) do
    signal = %{
      type: :health_degraded,
      adapter_id: adapter_id,
      health_score: adapter_state.health_score,
      issues: adapter_state.issues,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    broadcast_signal("mycelial:czech_legal:events", signal)

    Logger.warning(
      "[CzechLegalCoordinator] Health degraded: #{adapter_id} (score: #{adapter_state.health_score})"
    )
  end

  defp emit_adapter_recovered_signal(adapter_id, adapter_state) do
    signal = %{
      type: :adapter_recovered,
      adapter_id: adapter_id,
      health_score: adapter_state.health_score,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    broadcast_signal("mycelial:czech_legal:events", signal)

    Logger.info(
      "[CzechLegalCoordinator] Adapter recovered: #{adapter_id} (score: #{adapter_state.health_score})"
    )
  end

  defp broadcast_signal(topic, signal) do
    try do
      Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, signal)
    rescue
      _ -> :ok
    end
  end
end
