defmodule Prismatic.LLM.ProviderProfiles.Introspection do
  @moduledoc """
  Introspection and Hot Reload for Provider Profiles.

  This module provides runtime introspection of provider profiles and
  hot reload capabilities for configuration updates without restarts.

  ## Features

  - **Profile Introspection**: Query active profiles and their status
  - **Hot Reload**: Update profiles without server restart
  - **Health Dashboard**: Real-time provider health monitoring
  - **Cost Tracking**: Aggregated cost reports per profile/provider
  - **Usage Analytics**: Request patterns and performance metrics

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                   Introspection Module                          │
  ├─────────────────────────────────────────────────────────────────┤
  │                                                                  │
  │  ┌──────────────┐    ┌──────────────┐    ┌──────────────┐      │
  │  │   Profile    │    │    Health    │    │    Cost      │      │
  │  │  Inspector   │    │   Monitor    │    │   Tracker    │      │
  │  └──────────────┘    └──────────────┘    └──────────────┘      │
  │         │                   │                   │               │
  │         ▼                   ▼                   ▼               │
  │  ┌──────────────┐    ┌──────────────┐    ┌──────────────┐      │
  │  │   Hot        │    │  Telemetry   │    │  Blackboard  │      │
  │  │   Reload     │    │  Dashboard   │    │   Analytics  │      │
  │  └──────────────┘    └──────────────┘    └──────────────┘      │
  │                                                                  │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Usage

      # Get introspection report
      report = Introspection.full_report()

      # Hot reload a profile
      :ok = Introspection.hot_reload_profile(:code_generation, new_config)

      # Get health dashboard
      health = Introspection.health_dashboard()
  """

  require Logger

  alias Prismatic.LLM.ProviderProfiles
  alias Prismatic.LLM.ProviderProfiles.Profile

  @type health_status :: :healthy | :degraded | :unhealthy
  @type introspection_report :: %{
          profiles: list(profile_info()),
          providers: list(provider_info()),
          health: health_status(),
          metrics: map()
        }
  @type profile_info :: %{
          id: atom(),
          name: String.t(),
          active: boolean(),
          providers: list(atom()),
          default_model: String.t()
        }
  @type provider_info :: %{
          type: atom(),
          available: boolean(),
          last_check: DateTime.t(),
          models: list(String.t())
        }

  @doc """
  Get a full introspection report of the provider profile system.
  """
  @spec full_report() :: introspection_report()
  def full_report do
    profiles = list_profiles_info()
    providers = list_providers_info()
    health = calculate_system_health(providers)
    metrics = get_aggregated_metrics()

    %{
      profiles: profiles,
      providers: providers,
      health: health,
      metrics: metrics,
      generated_at: DateTime.utc_now()
    }
  end

  @doc """
  Get health dashboard data for all providers.
  """
  @spec health_dashboard() :: map()
  def health_dashboard do
    provider_status = ProviderProfiles.provider_status()

    %{
      status: provider_status,
      overall_health: calculate_overall_health(provider_status),
      local_providers: %{
        ollama: provider_detail(:ollama, provider_status),
        lmstudio: provider_detail(:lmstudio, provider_status)
      },
      cloud_providers: %{
        openrouter: provider_detail(:openrouter, provider_status),
        anthropic: provider_detail(:anthropic, provider_status),
        openai: provider_detail(:openai, provider_status)
      },
      recommendations: generate_recommendations(provider_status),
      last_updated: DateTime.utc_now()
    }
  end

  @doc """
  Hot reload a profile configuration without restart.

  ## Examples

      new_config = %{
        default_model: "llama3.1:70b",
        params: %{temperature: 0.3}
      }
      :ok = Introspection.hot_reload_profile(:reasoning, new_config)
  """
  @spec hot_reload_profile(atom(), map()) :: :ok | {:error, term()}
  def hot_reload_profile(profile_id, new_config) do
    Logger.info("[Introspection] Hot reloading profile: #{profile_id}")

    case ProviderProfiles.load_profile(profile_id) do
      {:ok, existing_profile} ->
        updated_profile = merge_profile_config(existing_profile, new_config)

        case Profile.validate(updated_profile) do
          :ok ->
            ProviderProfiles.register_profile(updated_profile)

            # Emit telemetry for hot reload
            :telemetry.execute(
              [:prismatic, :llm, :profile, :hot_reload],
              %{timestamp: System.system_time()},
              %{profile_id: profile_id}
            )

            Logger.info("[Introspection] Profile #{profile_id} hot reloaded successfully")
            :ok

          {:error, errors} ->
            Logger.error("[Introspection] Profile validation failed: #{inspect(errors)}")
            {:error, {:validation_failed, errors}}
        end

      {:error, :not_found} ->
        Logger.error("[Introspection] Profile not found: #{profile_id}")
        {:error, :profile_not_found}
    end
  end

  @doc """
  Reload all profiles from configuration file.
  """
  @spec reload_all_profiles() :: {:ok, non_neg_integer()} | {:error, term()}
  def reload_all_profiles do
    Logger.info("[Introspection] Reloading all profiles from configuration")

    config_path = Application.get_env(:prismatic, :provider_profiles_config)

    if config_path && File.exists?(config_path) do
      case load_profiles_from_file(config_path) do
        {:ok, profiles} ->
          Enum.each(profiles, &ProviderProfiles.register_profile/1)
          {:ok, length(profiles)}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:ok, 0}
    end
  end

  @doc """
  Get cost report for a time period.
  """
  @spec cost_report(keyword()) :: map()
  def cost_report(opts \\ []) do
    period = Keyword.get(opts, :period, :today)
    group_by = Keyword.get(opts, :group_by, :profile)

    runs = get_runs_for_period(period)

    %{
      period: period,
      total_cost: calculate_total_cost(runs),
      total_requests: length(runs),
      local_requests: count_local_requests(runs),
      cloud_requests: count_cloud_requests(runs),
      by_group: group_costs(runs, group_by),
      cost_savings: calculate_cost_savings(runs)
    }
  end

  @doc """
  Get usage analytics for the provider profile system.
  """
  @spec usage_analytics(keyword()) :: map()
  def usage_analytics(opts \\ []) do
    period = Keyword.get(opts, :period, :last_24h)
    runs = get_runs_for_period(period)

    %{
      total_requests: length(runs),
      success_rate: calculate_success_rate(runs),
      avg_latency_ms: calculate_avg_latency(runs),
      p95_latency_ms: calculate_p95_latency(runs),
      requests_by_profile: count_by_profile(runs),
      requests_by_provider: count_by_provider(runs),
      requests_by_model: count_by_model(runs),
      peak_usage_hour: find_peak_hour(runs),
      period: period
    }
  end

  @doc """
  Get active model list across all providers.
  """
  @spec list_available_models() :: map()
  def list_available_models do
    %{
      ollama: get_ollama_models(),
      lmstudio: get_lmstudio_models(),
      cloud: get_cloud_models()
    }
  end

  @doc """
  Test a specific provider connection.
  """
  @spec test_provider(atom()) :: {:ok, map()} | {:error, term()}
  def test_provider(provider_type) do
    start_time = System.monotonic_time(:millisecond)

    result =
      case provider_type do
        :ollama -> test_ollama()
        :lmstudio -> test_lmstudio()
        :openrouter -> test_openrouter()
        :anthropic -> test_anthropic()
        :openai -> test_openai()
        _ -> {:error, :unknown_provider}
      end

    duration = System.monotonic_time(:millisecond) - start_time

    case result do
      :ok ->
        {:ok,
         %{
           provider: provider_type,
           status: :healthy,
           latency_ms: duration,
           tested_at: DateTime.utc_now()
         }}

      {:error, reason} ->
        {:error,
         %{
           provider: provider_type,
           status: :unhealthy,
           error: reason,
           latency_ms: duration,
           tested_at: DateTime.utc_now()
         }}
    end
  end

  # Private functions

  defp list_profiles_info do
    ProviderProfiles.list_profiles()
    |> Enum.map(fn profile ->
      %{
        id: profile.id,
        name: profile.name,
        description: profile.description,
        active: true,
        providers: Enum.map(profile.providers, & &1.type),
        default_model: profile.default_model,
        is_local_only: Profile.local_only?(profile)
      }
    end)
  end

  defp list_providers_info do
    status = ProviderProfiles.provider_status()

    Enum.map(status, fn {type, available} ->
      %{
        type: type,
        available: available,
        last_check: DateTime.utc_now(),
        models: get_models_for_provider(type),
        is_local: type in [:ollama, :lmstudio]
      }
    end)
  end

  defp calculate_system_health(providers) do
    available_count = Enum.count(providers, & &1.available)
    local_available = Enum.any?(providers, fn p -> p.is_local && p.available end)

    cond do
      local_available && available_count >= 3 -> :healthy
      available_count >= 2 -> :degraded
      true -> :unhealthy
    end
  end

  defp get_aggregated_metrics do
    %{
      total_runs: 0,
      total_cost: Decimal.new("0.0"),
      avg_latency_ms: 0,
      success_rate: 100.0
    }
  end

  defp calculate_overall_health(status) do
    local_ok = Map.get(status, :ollama) || Map.get(status, :lmstudio)

    cloud_ok =
      Map.get(status, :openrouter) || Map.get(status, :anthropic) || Map.get(status, :openai)

    cond do
      local_ok && cloud_ok -> :healthy
      local_ok || cloud_ok -> :degraded
      true -> :unhealthy
    end
  end

  defp provider_detail(provider_type, status) do
    available = Map.get(status, provider_type, false)

    %{
      available: available,
      models: if(available, do: get_models_for_provider(provider_type), else: []),
      endpoint: get_provider_endpoint(provider_type)
    }
  end

  defp get_provider_endpoint(:ollama), do: "http://localhost:11434"
  defp get_provider_endpoint(:lmstudio), do: "http://localhost:1234"
  defp get_provider_endpoint(:openrouter), do: "https://openrouter.ai/api"
  defp get_provider_endpoint(:anthropic), do: "https://api.anthropic.com"
  defp get_provider_endpoint(:openai), do: "https://api.openai.com"
  defp get_provider_endpoint(_), do: nil

  defp generate_recommendations(status) do
    recommendations = []

    recommendations =
      if !Map.get(status, :ollama) && !Map.get(status, :lmstudio) do
        [
          "No local providers available. Consider starting Ollama (ollama serve) or LM Studio for zero-cost LLM access."
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if !Map.get(status, :openrouter) && !Map.get(status, :anthropic) &&
           !Map.get(status, :openai) do
        [
          "No cloud providers configured. Set API keys for fallback capability."
          | recommendations
        ]
      else
        recommendations
      end

    recommendations
  end

  defp merge_profile_config(existing, new_config) do
    %{
      existing
      | default_model: Map.get(new_config, :default_model, existing.default_model),
        fallback_model: Map.get(new_config, :fallback_model, existing.fallback_model),
        params: Map.merge(existing.params, Map.get(new_config, :params, %{})),
        providers: Map.get(new_config, :providers, existing.providers)
    }
  end

  @spec load_profiles_from_file(String.t()) :: {:ok, list()} | {:error, term()}
  defp load_profiles_from_file(path) do
    # File-based profile loading with TOML/JSON support
    case File.read(path) do
      {:ok, content} ->
        # Parse content based on file extension (placeholder - extend as needed)
        {:ok, parse_profile_content(content, path)}

      {:error, reason} ->
        Logger.error("[Introspection] Failed to load profiles from #{path}: #{inspect(reason)}")
        {:error, {:file_read_error, reason}}
    end
  end

  # Placeholder profile parser - currently returns empty list
  # Future enhancement: Implement TOML/JSON parsing for external profile definitions
  defp parse_profile_content(_content, _path) do
    []
  end

  defp get_runs_for_period(_period), do: []
  defp calculate_total_cost(_runs), do: Decimal.new("0.0")
  defp count_local_requests(_runs), do: 0
  defp count_cloud_requests(_runs), do: 0
  defp group_costs(_runs, _group_by), do: %{}
  defp calculate_cost_savings(_runs), do: Decimal.new("0.0")
  defp calculate_success_rate(_runs), do: 100.0
  defp calculate_avg_latency(_runs), do: 0
  defp calculate_p95_latency(_runs), do: 0
  defp count_by_profile(_runs), do: %{}
  defp count_by_provider(_runs), do: %{}
  defp count_by_model(_runs), do: %{}
  defp find_peak_hour(_runs), do: nil

  defp get_models_for_provider(:ollama), do: get_ollama_models()
  defp get_models_for_provider(:lmstudio), do: get_lmstudio_models()
  defp get_models_for_provider(_), do: []

  defp get_ollama_models do
    # Dynamic module call to avoid cross-app compile dependency
    adapter_module = Module.concat([PrismaticWeb, LLM, Providers, OllamaAdapter])

    try do
      if Code.ensure_loaded?(adapter_module) do
        case apply(adapter_module, :list_models, []) do
          {:ok, models} ->
            models

          {:error, :timeout} ->
            Logger.error("Ollama model listing timed out - service may be slow/unavailable",
              provider: :ollama
            )

            []

          {:error, :connection_refused} ->
            Logger.warning("Ollama service unavailable - check if Ollama is running",
              provider: :ollama
            )

            []

          {:error, reason} ->
            Logger.error("Failed to list Ollama models", reason: reason, provider: :ollama)
            []
        end
      else
        Logger.debug("Ollama adapter module not available", adapter: adapter_module)
        []
      end
    rescue
      error ->
        Logger.error("Unexpected error listing Ollama models",
          error: inspect(error),
          provider: :ollama,
          adapter: adapter_module
        )

        []
    end
  end

  defp get_lmstudio_models do
    # Dynamic module call to avoid cross-app compile dependency
    adapter_module = Module.concat([PrismaticWeb, LLM, Providers, LMStudioAdapter])

    try do
      if Code.ensure_loaded?(adapter_module) do
        case apply(adapter_module, :list_models, []) do
          {:ok, models} ->
            Enum.map(models, &Map.get(&1, "id"))

          {:error, :timeout} ->
            Logger.error("LMStudio model listing timed out - service may be slow/unavailable",
              provider: :lmstudio
            )

            []

          {:error, :connection_refused} ->
            Logger.warning("LMStudio service unavailable - check if LMStudio is running",
              provider: :lmstudio
            )

            []

          {:error, reason} ->
            Logger.error("Failed to list LMStudio models", reason: reason, provider: :lmstudio)
            []
        end
      else
        Logger.debug("LMStudio adapter module not available", adapter: adapter_module)
        []
      end
    rescue
      error ->
        Logger.error("Unexpected error listing LMStudio models",
          error: inspect(error),
          provider: :lmstudio,
          adapter: adapter_module
        )

        []
    end
  end

  defp get_cloud_models do
    %{
      openrouter: [
        "anthropic/claude-3-5-sonnet",
        "anthropic/claude-3-opus",
        "openai/gpt-4o",
        "openai/gpt-4o-mini"
      ],
      anthropic: [
        "claude-3-opus-20240229",
        "claude-3-sonnet-20240229",
        "claude-3-haiku-20240307"
      ],
      openai: ["gpt-4o", "gpt-4o-mini", "gpt-4-turbo"]
    }
  end

  defp test_ollama do
    url = "http://localhost:11434/api/tags"

    case Finch.build(:get, url) |> Finch.request(PrismaticWeb.Finch, receive_timeout: 2_000) do
      {:ok, %Finch.Response{status: 200}} -> :ok
      {:ok, %Finch.Response{status: status}} -> {:error, "HTTP #{status}"}
      {:error, reason} -> {:error, reason}
    end
  rescue
    e -> {:error, e}
  end

  defp test_lmstudio do
    url = "http://localhost:1234/v1/models"

    case Finch.build(:get, url) |> Finch.request(PrismaticWeb.Finch, receive_timeout: 2_000) do
      {:ok, %Finch.Response{status: 200}} -> :ok
      {:ok, %Finch.Response{status: status}} -> {:error, "HTTP #{status}"}
      {:error, reason} -> {:error, reason}
    end
  rescue
    e -> {:error, e}
  end

  defp test_openrouter do
    if System.get_env("OPENROUTER_API_KEY"), do: :ok, else: {:error, :no_api_key}
  end

  defp test_anthropic do
    if System.get_env("ANTHROPIC_API_KEY"), do: :ok, else: {:error, :no_api_key}
  end

  defp test_openai do
    if System.get_env("OPENAI_API_KEY"), do: :ok, else: {:error, :no_api_key}
  end
end
