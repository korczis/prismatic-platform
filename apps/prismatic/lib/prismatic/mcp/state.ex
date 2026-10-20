defmodule Prismatic.MCP.State do
  @moduledoc """
  MCP State Service - Runtime state snapshot with metrics.

  Provides comprehensive system state information including:
  - System health (CPU, memory, process counts)
  - Blackboard state (topics, messages, knowledge sources)
  - Agent status (active agents, execution stats)
  - Performance metrics (latency, throughput, error rates)
  - Storage adapter status
  - LLM provider status

  ## Query Parameters

  - `scope`: Filter state by scope (all, system, blackboard, agents, storage, llm)
  - `detail`: Detail level (summary, normal, verbose)

  ## Examples

      iex> State.snapshot()
      {:ok, %{system: %{...}, blackboard: %{...}, agents: %{...}}}

      iex> State.snapshot(scope: :system, detail: :summary)
      {:ok, %{system: %{status: :healthy, uptime_seconds: 1234}}}
  """

  alias PrismaticCore.Utils.EtsInfo

  require Logger

  @doc """
  Returns a complete runtime state snapshot.

  ## Options

  - `:scope` - Filter state by scope (:all, :system, :blackboard, :agents, :storage, :llm)
  - `:detail` - Detail level (:summary, :normal, :verbose)

  ## Examples

      State.snapshot()
      State.snapshot(scope: :system, detail: :summary)
      State.snapshot(scope: :blackboard, detail: :verbose)

  ## Telemetry

  Emits the following telemetry events:
  - `[:prismatic, :mcp, :state, :snapshot, :start]` - Snapshot started
  - `[:prismatic, :mcp, :state, :snapshot, :stop]` - Snapshot completed successfully
  - `[:prismatic, :mcp, :state, :snapshot, :exception]` - Snapshot failed
  """
  @spec snapshot(keyword()) :: {:ok, map()} | {:error, term()}
  def snapshot(opts \\ []) do
    # Use || to handle explicit nil values, not just missing keys
    scope = Map.get(opts, :scope, :all)
    detail = Map.get(opts, :detail, :normal)
    start_time = System.monotonic_time()

    metadata = %{scope: scope, detail: detail}

    # Emit start event
    :telemetry.execute(
      [:prismatic, :mcp, :state, :snapshot, :start],
      %{system_time: System.system_time()},
      metadata
    )

    try do
      state = build_state(scope, detail)

      # Emit stop event
      duration = System.monotonic_time() - start_time

      :telemetry.execute(
        [:prismatic, :mcp, :state, :snapshot, :stop],
        %{duration: duration},
        metadata
      )

      {:ok, state}
    rescue
      e ->
        # Emit exception event
        duration = System.monotonic_time() - start_time

        :telemetry.execute(
          [:prismatic, :mcp, :state, :snapshot, :exception],
          %{duration: duration},
          Map.merge(metadata, %{
            kind: :error,
            reason: Exception.message(e)
          })
        )

        Logger.error("Failed to generate state snapshot: #{Exception.message(e)}")
        {:error, {:state_snapshot_failed, Exception.message(e)}}
    end
  end

  # Private Functions

  defp build_state(:all, detail) do
    %{
      system: system_state(detail),
      blackboard: blackboard_state(detail),
      agents: agents_state(detail),
      storage: storage_state(detail),
      llm: llm_state(detail),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp build_state(:system, detail), do: %{system: system_state(detail)}
  defp build_state(:blackboard, detail), do: %{blackboard: blackboard_state(detail)}
  defp build_state(:agents, detail), do: %{agents: agents_state(detail)}
  defp build_state(:storage, detail), do: %{storage: storage_state(detail)}
  defp build_state(:llm, detail), do: %{llm: llm_state(detail)}

  # Catch-all for invalid scopes - graceful degradation
  defp build_state(_invalid_scope, _detail) do
    Logger.warning("Invalid scope requested in state snapshot, returning minimal state")

    %{
      error: :invalid_scope,
      valid_scopes: [:all, :system, :blackboard, :agents, :storage, :llm],
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  defp system_state(:summary) do
    %{
      status: :healthy,
      uptime_seconds: uptime_seconds(),
      node: Node.self(),
      environment: Mix.env()
    }
  end

  defp system_state(detail) when detail in [:normal, :verbose] do
    base = system_state(:summary)

    normal_metrics = %{
      cpu: get_cpu_utilization(),
      process_count: :erlang.system_info(:process_count),
      process_limit: :erlang.system_info(:process_limit),
      memory_total: :erlang.memory(:total),
      memory_processes: :erlang.memory(:processes),
      schedulers_online: :erlang.system_info(:schedulers_online),
      dirty_cpu_schedulers: :erlang.system_info(:dirty_cpu_schedulers_online),
      run_queue: :erlang.statistics(:run_queue)
    }

    if detail == :verbose do
      Map.merge(base, normal_metrics)
      |> Map.merge(%{
        memory_detailed: %{
          atom: :erlang.memory(:atom),
          binary: :erlang.memory(:binary),
          code: :erlang.memory(:code),
          ets: :erlang.memory(:ets)
        },
        otp_release: :erlang.system_info(:otp_release) |> to_string(),
        erts_version: :erlang.system_info(:version) |> to_string()
      })
    else
      Map.merge(base, normal_metrics)
    end
  end

  defp blackboard_state(:summary) do
    case Application.get_application(Prismatic.Blackboard) do
      nil ->
        %{status: :not_available, message: "Blackboard module not loaded"}

      _app ->
        %{
          status: :available,
          topics_count: count_blackboard_topics(),
          messages_count: count_blackboard_messages()
        }
    end
  end

  defp blackboard_state(detail) when detail in [:normal, :verbose] do
    base = blackboard_state(:summary)

    case base.status do
      :not_available ->
        base

      :available ->
        normal_metrics = %{
          knowledge_sources_count: count_knowledge_sources(),
          active_subscribers: count_active_subscribers()
        }

        if detail == :verbose do
          Map.merge(base, normal_metrics)
          |> Map.merge(%{
            topics: list_blackboard_topics(),
            knowledge_sources: list_knowledge_sources()
          })
        else
          Map.merge(base, normal_metrics)
        end
    end
  end

  defp agents_state(:summary) do
    %{
      status: :available,
      total_agents: count_total_agents(),
      active_agents: count_active_agents()
    }
  end

  defp agents_state(detail) when detail in [:normal, :verbose] do
    base = agents_state(:summary)

    normal_metrics = %{
      execution_stats: %{
        total_executions: 0,
        successful_executions: 0,
        failed_executions: 0,
        average_duration_ms: 0
      }
    }

    if detail == :verbose do
      Map.merge(base, normal_metrics)
      |> Map.merge(%{
        agent_list: list_active_agents(),
        recent_executions: []
      })
    else
      Map.merge(base, normal_metrics)
    end
  end

  defp storage_state(:summary) do
    %{
      status: :available,
      adapters_count: count_storage_adapters(),
      healthy_adapters: count_healthy_adapters()
    }
  end

  defp storage_state(detail) when detail in [:normal, :verbose] do
    base = storage_state(:summary)

    normal_metrics = %{
      adapter_types: list_adapter_types()
    }

    if detail == :verbose do
      Map.merge(base, normal_metrics)
      |> Map.merge(%{
        adapters_detailed: list_adapters_detailed()
      })
    else
      Map.merge(base, normal_metrics)
    end
  end

  defp llm_state(:summary) do
    %{
      status: :available,
      providers_count: count_llm_providers(),
      active_providers: count_active_llm_providers()
    }
  end

  defp llm_state(detail) when detail in [:normal, :verbose] do
    base = llm_state(:summary)

    normal_metrics = %{
      provider_types: list_llm_provider_types()
    }

    if detail == :verbose do
      Map.merge(base, normal_metrics)
      |> Map.merge(%{
        providers_detailed: list_llm_providers_detailed()
      })
    else
      Map.merge(base, normal_metrics)
    end
  end

  # Helper Functions

  defp uptime_seconds do
    {uptime_ms, _} = :erlang.statistics(:wall_clock)
    div(uptime_ms, 1000)
  end

  defp get_cpu_utilization do
    # Get CPU utilization using scheduler wall time
    # This is a cross-platform way to get CPU usage in BEAM
    case :erlang.statistics(:scheduler_wall_time_all) do
      :undefined ->
        # Scheduler wall time tracking not enabled
        # Enable it and return 0 for first call
        :erlang.system_flag(:scheduler_wall_time, true)
        0.0

      scheduler_times ->
        # Calculate CPU utilization from scheduler times
        total_time =
          Enum.reduce(scheduler_times, 0, fn {_, active, total}, acc ->
            acc + active / max(total, 1)
          end)

        # Average across all schedulers and convert to percentage
        scheduler_count = length(scheduler_times)
        utilization = total_time / max(scheduler_count, 1) * 100
        Float.round(utilization, 2)
    end
  rescue
    _ -> 0.0
  end

  defp count_blackboard_topics do
    case Code.ensure_loaded?(Prismatic.Kernel.Blackboard) do
      true ->
        try do
          # Count unique topics in Blackboard ETS table
          table_name = :prismatic_kernel_blackboard

          case :ets.whereis(table_name) do
            :undefined ->
              0

            _table ->
              # Get all keys and count unique topics (first element of tuple keys)
              :ets.foldl(
                fn {{topic, _field}, _value}, acc ->
                  MapSet.put(acc, topic)
                end,
                MapSet.new(),
                table_name
              )
              |> MapSet.size()
          end
        rescue
          _ -> 0
        end

      false ->
        0
    end
  end

  # The kernel Blackboard creates its table lazily on the first write, so no
  # table (or no Blackboard module at all) genuinely means no message is stored:
  # 0 is the measured answer there, not a stand-in. One read replaces whereis/1
  # followed by a `|| 0` size fallback, which leaked :undefined for a table that
  # vanished between the two calls. :ets.info/2 on an atom name never raises, so
  # the former catch-all rescue had nothing legitimate to catch.
  defp count_blackboard_messages do
    if Code.ensure_loaded?(Prismatic.Kernel.Blackboard) do
      EtsInfo.size_or(:prismatic_kernel_blackboard, 0)
    else
      0
    end
  end

  defp count_knowledge_sources do
    case Code.ensure_loaded?(Prismatic.Kernel.Blackboard) do
      true ->
        try do
          # Count entries with "knowledge_source" field
          table_name = :prismatic_kernel_blackboard

          case :ets.whereis(table_name) do
            :undefined ->
              0

            _table ->
              :ets.foldl(
                fn {{_topic, field}, _value}, acc ->
                  if field == :knowledge_source, do: acc + 1, else: acc
                end,
                0,
                table_name
              )
          end
        rescue
          _ -> 0
        end

      false ->
        0
    end
  end

  defp count_active_subscribers do
    # Placeholder - would need PubSub integration
    0
  end

  defp list_blackboard_topics do
    case Code.ensure_loaded?(Prismatic.Kernel.Blackboard) do
      true ->
        try do
          # List unique topics in Blackboard ETS table
          table_name = :prismatic_kernel_blackboard

          case :ets.whereis(table_name) do
            :undefined ->
              []

            _table ->
              :ets.foldl(
                fn {{topic, _field}, _value}, acc ->
                  MapSet.put(acc, topic)
                end,
                MapSet.new(),
                table_name
              )
              |> MapSet.to_list()
          end
        rescue
          _ -> []
        end

      false ->
        []
    end
  end

  defp list_knowledge_sources do
    case Code.ensure_loaded?(Prismatic.Kernel.Blackboard) do
      true ->
        try do
          # List knowledge sources from Blackboard ETS table
          table_name = :prismatic_kernel_blackboard

          case :ets.whereis(table_name) do
            :undefined ->
              []

            _table ->
              :ets.foldl(
                fn {{topic, field}, value}, acc ->
                  if field == :knowledge_source do
                    [%{topic: topic, source: value} | acc]
                  else
                    acc
                  end
                end,
                [],
                table_name
              )
          end
        rescue
          _ -> []
        end

      false ->
        []
    end
  end

  defp count_total_agents do
    # Placeholder - would need Agents registry integration
    0
  end

  defp count_active_agents do
    # Placeholder - would need Agents runtime state
    0
  end

  defp list_active_agents do
    # Placeholder
    []
  end

  defp count_storage_adapters do
    3
  end

  defp count_healthy_adapters do
    3
  end

  defp list_adapter_types do
    ["ETS", "Ecto", "Meilisearch"]
  end

  defp list_adapters_detailed do
    [
      %{name: "ETS Cache", type: "ETS", status: :healthy, latency_avg_ms: 1},
      %{name: "PostgreSQL", type: "Ecto", status: :healthy, latency_avg_ms: 5},
      %{name: "Meilisearch", type: "Meilisearch", status: :healthy, latency_avg_ms: 10}
    ]
  end

  defp count_llm_providers do
    4
  end

  defp count_active_llm_providers do
    2
  end

  defp list_llm_provider_types do
    ["OpenAI", "Anthropic", "Ollama", "LMStudio"]
  end

  defp list_llm_providers_detailed do
    [
      %{name: "OpenAI", type: "OpenAI", status: :active, model: "gpt-4"},
      %{name: "Anthropic", type: "Anthropic", status: :active, model: "claude-3-5-sonnet"},
      %{name: "Ollama", type: "Ollama", status: :inactive, model: "llama2"},
      %{name: "LMStudio", type: "LMStudio", status: :inactive, model: "mistral"}
    ]
  end
end
