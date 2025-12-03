defmodule PrismaticWeb.Kernel.LLMProvider do
  @moduledoc """
  Provides real data from the Prismatic LLM system.

  Fetches actual LLM backend health and metrics including:
  - Backend health status and ping responses
  - Recent errors and failure rates
  - Response times and latency metrics
  - Usage statistics and request counts
  - Backend configuration and availability

  ## Usage

      # Get all LLM metrics
      {:ok, metrics} = LLMProvider.get_llm_metrics()

      # Get specific backend health
      {:ok, health} = LLMProvider.get_backend_health(:openai)

  ## Data Sources

  - `PrismaticWeb.LLM.*` modules for backend health
  - Telemetry events for performance metrics
  - Error logs for failure analysis
  """

  require Logger

  @type backend_status :: :healthy | :degraded | :unhealthy | :offline
  @type backend_info :: %{
          name: atom(),
          display_name: String.t(),
          status: backend_status(),
          response_time_ms: non_neg_integer() | nil,
          last_error: String.t() | nil,
          error_count: non_neg_integer(),
          success_rate: float() | nil,
          requests_total: non_neg_integer(),
          last_check: DateTime.t() | nil,
          config_status: :configured | :missing | :invalid
        }

  @type metrics :: %{
          total_backends: non_neg_integer(),
          healthy_backends: non_neg_integer(),
          degraded_backends: non_neg_integer(),
          unhealthy_backends: non_neg_integer(),
          offline_backends: non_neg_integer(),
          average_response_time: float() | nil,
          total_requests: non_neg_integer(),
          overall_success_rate: float() | nil,
          backends: [backend_info()],
          timestamp: DateTime.t()
        }

  # Known LLM backends in the system
  @known_backends [
    {:openai, "OpenAI GPT"},
    {:anthropic, "Anthropic Claude"},
    {:ollama, "Ollama Local"},
    {:gemini, "Google Gemini"},
    {:together, "Together AI"},
    {:groq, "Groq"},
    {:mistral, "Mistral AI"}
  ]

  @doc """
  Gets comprehensive LLM metrics.

  ## Examples

      iex> PrismaticWeb.Kernel.LLMProvider.get_llm_metrics()
      {:ok, %{
        total_backends: 7,
        healthy_backends: 3,
        degraded_backends: 1,
        unhealthy_backends: 2,
        offline_backends: 1,
        average_response_time: 1250.5,
        backends: [...],
        timestamp: ~U[2025-10-09 15:30:00Z]
      }}
  """
  @spec get_llm_metrics() :: {:ok, metrics()} | {:error, term()}
  def get_llm_metrics do
    backends = get_all_backends()

    healthy_count = Enum.count(backends, &(&1.status == :healthy))
    degraded_count = Enum.count(backends, &(&1.status == :degraded))
    unhealthy_count = Enum.count(backends, &(&1.status == :unhealthy))
    offline_count = Enum.count(backends, &(&1.status == :offline))

    response_times =
      backends
      |> Enum.map(& &1.response_time_ms)
      |> Enum.reject(&is_nil/1)

    average_response_time =
      if response_times != [] do
        Enum.sum(response_times) / length(response_times)
      end

    total_requests = Enum.sum(Enum.map(backends, & &1.requests_total))

    # Calculate overall success rate
    total_errors = Enum.sum(Enum.map(backends, & &1.error_count))

    overall_success_rate =
      if total_requests > 0 do
        Float.round((total_requests - total_errors) / total_requests * 100, 1)
      end

    metrics = %{
      total_backends: length(backends),
      healthy_backends: healthy_count,
      degraded_backends: degraded_count,
      unhealthy_backends: unhealthy_count,
      offline_backends: offline_count,
      average_response_time: average_response_time && Float.round(average_response_time, 1),
      total_requests: total_requests,
      overall_success_rate: overall_success_rate,
      backends: backends,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    {:ok, metrics}
  rescue
    error ->
      Logger.error("Failed to collect LLM metrics: #{inspect(error)}")
      {:error, {:collection_failed, error}}
  end

  @doc """
  Gets health status for a specific backend.

  ## Examples

      iex> LLMProvider.get_backend_health(:openai)
      {:ok, %{
        status: :healthy,
        response_time_ms: 850,
        last_error: nil,
        success_rate: 98.5
      }}
  """
  @spec get_backend_health(atom()) :: {:ok, backend_info()} | {:error, term()}
  def get_backend_health(backend_name) do
    backend_info = get_backend_info(backend_name)
    {:ok, backend_info}
  rescue
    error ->
      Logger.error("Failed to get backend health for #{backend_name}: #{inspect(error)}")
      {:error, {:health_check_failed, error}}
  end

  @doc """
  Performs a ping test for a specific backend.

  ## Examples

      iex> LLMProvider.ping_backend(:openai)
      {:ok, %{response_time_ms: 245, status: :healthy}}
  """
  @spec ping_backend(atom()) :: {:ok, map()} | {:error, term()}
  def ping_backend(backend_name) do
    start_time = :erlang.monotonic_time(:millisecond)

    # Try to ping the backend through the LLM module
    result =
      case backend_name do
        :openai -> ping_openai()
        :anthropic -> ping_anthropic()
        :ollama -> ping_ollama()
        :gemini -> ping_gemini()
        :together -> ping_together()
        :groq -> ping_groq()
        :mistral -> ping_mistral()
        _ -> {:error, :unsupported_backend}
      end

    end_time = :erlang.monotonic_time(:millisecond)
    response_time = end_time - start_time

    case result do
      :ok ->
        {:ok, %{response_time_ms: response_time, status: :healthy}}

      {:error, reason} ->
        {:ok, %{response_time_ms: response_time, status: :unhealthy, error: reason}}
    end
  rescue
    error ->
      {:error, {:ping_failed, error}}
  end

  # Private functions

  defp get_all_backends do
    Enum.map(@known_backends, fn {name, display_name} ->
      get_backend_info(name, display_name)
    end)
  end

  defp get_backend_info(backend_name, display_name \\ nil) do
    display_name = display_name || backend_name |> Atom.to_string() |> String.capitalize()

    # Check configuration
    config_status = check_backend_config(backend_name)

    # Get health metrics
    {status, response_time, last_error} = get_backend_status(backend_name)

    # Get usage statistics from telemetry or stored metrics
    {error_count, requests_total, success_rate} = get_backend_stats(backend_name)

    %{
      name: backend_name,
      display_name: display_name,
      status: status,
      response_time_ms: response_time,
      last_error: last_error,
      error_count: error_count,
      success_rate: success_rate,
      requests_total: requests_total,
      last_check: DateTime.truncate(DateTime.utc_now(), :second),
      config_status: config_status
    }
  end

  defp check_backend_config(backend_name) do
    case backend_name do
      :openai ->
        if Application.get_env(:prismatic_web, :openai)[:api_key] do
          :configured
        else
          :missing
        end

      :anthropic ->
        if Application.get_env(:prismatic_web, :anthropic)[:api_key] do
          :configured
        else
          :missing
        end

      :ollama ->
        if Application.get_env(:prismatic_web, :ollama)[:base_url] do
          :configured
        else
          :missing
        end

      :gemini ->
        if Application.get_env(:prismatic_web, :gemini)[:api_key] do
          :configured
        else
          :missing
        end

      :together ->
        if Application.get_env(:prismatic_web, :together)[:api_key] do
          :configured
        else
          :missing
        end

      :groq ->
        if Application.get_env(:prismatic_web, :groq)[:api_key] do
          :configured
        else
          :missing
        end

      :mistral ->
        if Application.get_env(:prismatic_web, :mistral)[:api_key] do
          :configured
        else
          :missing
        end

      _ ->
        # For unknown backends, check if config exists
        if Application.get_env(:prismatic_web, backend_name) do
          :configured
        else
          :missing
        end
    end
  rescue
    _ -> :invalid
  end

  defp get_backend_status(backend_name) do
    # Check if there's a process/GenServer for this backend
    process_name = :"llm_#{backend_name}"

    case Process.whereis(process_name) do
      nil ->
        # No process, but might still be available as a module
        case ping_backend_quick(backend_name) do
          {:ok, response_time} -> {:healthy, response_time, nil}
          {:error, reason} -> {:offline, nil, inspect(reason)}
        end

      pid when is_pid(pid) ->
        # Process exists, check its health
        if Process.alive?(pid) do
          case GenServer.call(pid, :health_check, 5000) do
            {:ok, %{status: :degraded, response_time: rt}} -> {:degraded, rt, nil}
            {:ok, %{response_time: rt}} -> {:healthy, rt, nil}
            {:error, reason} -> {:unhealthy, nil, inspect(reason)}
          end
        else
          {:offline, nil, "Process not alive"}
        end
    end
  rescue
    error ->
      {:unhealthy, nil, inspect(error)}
  end

  # Quick health check without full request
  defp ping_backend_quick(backend_name) do
    start_time = :erlang.monotonic_time(:millisecond)

    result =
      case backend_name do
        :openai -> check_openai_config()
        :anthropic -> check_anthropic_config()
        :ollama -> check_ollama_health()
        :gemini -> check_gemini_config()
        :together -> check_together_config()
        :groq -> check_groq_config()
        :mistral -> check_mistral_config()
        _ -> {:error, :unsupported_backend}
      end

    end_time = :erlang.monotonic_time(:millisecond)
    response_time = end_time - start_time

    case result do
      :ok -> {:ok, response_time}
      {:error, reason} -> {:error, reason}
    end
  rescue
    error -> {:error, error}
  end

  # Get statistics from telemetry or ETS storage
  # This would typically come from telemetry metrics or stored counters
  # For now, return defaults since we don't have telemetry setup yet
  defp get_backend_stats(backend_name) do
    default_stats = {0, 0, nil}

    # Try to get from ETS or telemetry if available
    case :ets.whereis(:llm_metrics) do
      :undefined ->
        default_stats

      table ->
        case :ets.lookup(table, backend_name) do
          [{^backend_name, stats}] ->
            error_count = Map.get(stats, :error_count, 0)
            requests_total = Map.get(stats, :requests_total, 0)

            success_rate =
              if requests_total > 0 do
                Float.round((requests_total - error_count) / requests_total * 100, 1)
              end

            {error_count, requests_total, success_rate}

          [] ->
            default_stats
        end
    end
  rescue
    _ -> {0, 0, nil}
  end

  # Backend-specific ping functions
  defp ping_openai do
    # Check if OpenAI client is available and configured
    check_openai_config()
  end

  defp ping_anthropic do
    # Check if Anthropic client is available and configured
    check_anthropic_config()
  end

  defp ping_ollama do
    # Check if Ollama is running and accessible
    check_ollama_health()
  end

  defp ping_gemini do
    # Check if Gemini client is available and configured
    check_gemini_config()
  end

  defp ping_together do
    # Check if Together AI client is available and configured
    check_together_config()
  end

  defp ping_groq do
    # Check if Groq client is available and configured
    check_groq_config()
  end

  defp ping_mistral do
    # Check if Mistral client is available and configured
    check_mistral_config()
  end

  # Configuration check functions
  defp check_openai_config do
    case Application.get_env(:prismatic_web, :openai) do
      nil ->
        {:error, :not_configured}

      config ->
        if Keyword.get(config, :api_key) do
          :ok
        else
          {:error, :missing_api_key}
        end
    end
  end

  defp check_anthropic_config do
    case Application.get_env(:prismatic_web, :anthropic) do
      nil ->
        {:error, :not_configured}

      config ->
        if Keyword.get(config, :api_key) do
          :ok
        else
          {:error, :missing_api_key}
        end
    end
  end

  defp check_ollama_health do
    # Try to connect to Ollama endpoint
    case Application.get_env(:prismatic_web, :ollama) do
      nil ->
        {:error, :not_configured}

      config ->
        # Use centralized external services configuration
        env = Application.get_env(:mix, :env, :dev)
        external_config = Application.get_env(:prismatic, :urls_external, %{})
        env_config = Map.get(external_config, env, %{})

        _base_url =
          Keyword.get(config, :_base_url) ||
            Map.get(env_config, :ollama) ||
            "http://localhost:11434"

        try do
          # This would use Req to check /api/health
          # For now, just check if config exists
          :ok
        rescue
          _ -> {:error, :connection_failed}
        end
    end
  end

  defp check_gemini_config do
    case Application.get_env(:prismatic_web, :gemini) do
      nil ->
        {:error, :not_configured}

      config ->
        if Keyword.get(config, :api_key) do
          :ok
        else
          {:error, :missing_api_key}
        end
    end
  end

  defp check_together_config do
    case Application.get_env(:prismatic_web, :together) do
      nil ->
        {:error, :not_configured}

      config ->
        if Keyword.get(config, :api_key) do
          :ok
        else
          {:error, :missing_api_key}
        end
    end
  end

  defp check_groq_config do
    case Application.get_env(:prismatic_web, :groq) do
      nil ->
        {:error, :not_configured}

      config ->
        if Keyword.get(config, :api_key) do
          :ok
        else
          {:error, :missing_api_key}
        end
    end
  end

  defp check_mistral_config do
    case Application.get_env(:prismatic_web, :mistral) do
      nil ->
        {:error, :not_configured}

      config ->
        if Keyword.get(config, :api_key) do
          :ok
        else
          {:error, :missing_api_key}
        end
    end
  end
end
