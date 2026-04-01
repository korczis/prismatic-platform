defmodule Prismatic.LLM.Config do
  @moduledoc """
  Unified configuration for the LLM subsystem.

  Reads from application environment and system environment variables,
  providing a single source of truth for provider endpoints, models,
  timeouts, and routing policy.

  ## Environment Variables

  | Variable | Default | Purpose |
  |----------|---------|---------|
  | `ANTHROPIC_API_KEY` | _(none)_ | Anthropic Claude API key |
  | `OPENAI_API_KEY` | _(none)_ | OpenAI API key |
  | `OLLAMA_BASE_URL` | `http://localhost:11434` | Ollama endpoint |
  | `OLLAMA_DEFAULT_MODEL` | `qwen3:8b` | Default Ollama model |
  | `LMSTUDIO_BASE_URL` | `http://localhost:1234` | LM Studio endpoint |
  | `LLMCPP_BASE_URL` | `http://localhost:8080` | llama.cpp server endpoint |
  | `LLM_DEFAULT_PROVIDER` | `ollama` | Default provider |
  | `LLM_LOCAL_FIRST` | `true` | Enable local-first routing |
  | `LLM_DISABLE_REMOTE` | `false` | Disable all remote providers |
  | `LLM_PRIVACY_MODE` | `false` | Force local-only for privacy |

  ## Application Config

      config :prismatic, Prismatic.LLM.Config,
        default_provider: :ollama,
        local_first: true,
        disable_remote: false,
        privacy_mode: false,
        timeout_ms: 120_000,
        providers: %{
          ollama: %{base_url: "http://localhost:11434", default_model: "qwen3:8b"},
          llm_cpp: %{base_url: "http://localhost:8080"},
          anthropic: %{api_key: "sk-ant-..."},
          openai: %{api_key: "sk-..."}
        }
  """

  @type t :: %__MODULE__{
          default_provider: atom(),
          default_model: String.t() | nil,
          local_first: boolean(),
          disable_remote: boolean(),
          privacy_mode: boolean(),
          timeout_ms: pos_integer(),
          provider_priorities: [atom()],
          providers: %{atom() => map()}
        }

  defstruct default_provider: :ollama,
            default_model: nil,
            local_first: true,
            disable_remote: false,
            privacy_mode: false,
            timeout_ms: 120_000,
            provider_priorities: [:ollama, :llm_cpp, :lm_studio, :anthropic, :openai],
            providers: %{}

  @doc "Load the current configuration from application env and system env."
  @spec load() :: t()
  def load do
    app_config = Application.get_env(:prismatic, __MODULE__, [])

    %__MODULE__{
      default_provider:
        get_config(app_config, :default_provider, "LLM_DEFAULT_PROVIDER", :ollama, &parse_atom/1),
      default_model: get_config(app_config, :default_model, "LLM_DEFAULT_MODEL", nil),
      local_first: get_config(app_config, :local_first, "LLM_LOCAL_FIRST", true, &parse_bool/1),
      disable_remote:
        get_config(app_config, :disable_remote, "LLM_DISABLE_REMOTE", false, &parse_bool/1),
      privacy_mode:
        get_config(app_config, :privacy_mode, "LLM_PRIVACY_MODE", false, &parse_bool/1),
      timeout_ms: get_config(app_config, :timeout_ms, "LLM_TIMEOUT_MS", 120_000, &parse_int/1),
      provider_priorities:
        Keyword.get(
          app_config,
          :provider_priorities,
          [:ollama, :llm_cpp, :lm_studio, :anthropic, :openai]
        ),
      providers: load_providers(app_config)
    }
  end

  @doc "Get provider-specific configuration."
  @spec provider_config(t(), atom()) :: map()
  def provider_config(%__MODULE__{providers: providers}, provider_id) do
    Map.get(providers, provider_id, %{})
  end

  @doc "Check if a specific provider is enabled in the current config."
  @spec provider_enabled?(t(), atom()) :: boolean()
  def provider_enabled?(%__MODULE__{disable_remote: true}, provider)
      when provider in [:anthropic, :openai],
      do: false

  def provider_enabled?(_, _), do: true

  @doc "Get the effective provider priority list based on config."
  @spec effective_priorities(t()) :: [atom()]
  def effective_priorities(%__MODULE__{} = config) do
    config.provider_priorities
    |> Enum.filter(&provider_enabled?(config, &1))
  end

  # --- Private ---

  defp load_providers(app_config) do
    base = Keyword.get(app_config, :providers, %{})

    %{
      ollama:
        Map.merge(
          %{
            base_url: System.get_env("OLLAMA_BASE_URL", "http://localhost:11434"),
            default_model: System.get_env("OLLAMA_DEFAULT_MODEL", "qwen3:8b"),
            timeout_ms: parse_int(System.get_env("OLLAMA_TIMEOUT", "120000"))
          },
          Map.get(base, :ollama, %{})
        ),
      llm_cpp:
        Map.merge(
          %{
            base_url: System.get_env("LLMCPP_BASE_URL", "http://localhost:8080"),
            timeout_ms: 120_000
          },
          Map.get(base, :llm_cpp, %{})
        ),
      lm_studio:
        Map.merge(
          %{
            base_url: System.get_env("LMSTUDIO_BASE_URL", "http://localhost:1234"),
            timeout_ms: 120_000
          },
          Map.get(base, :lm_studio, %{})
        ),
      anthropic:
        Map.merge(
          %{
            api_key: System.get_env("ANTHROPIC_API_KEY"),
            default_model: "claude-sonnet-4-20250514",
            timeout_ms: 60_000
          },
          Map.get(base, :anthropic, %{})
        ),
      openai:
        Map.merge(
          %{
            api_key: System.get_env("OPENAI_API_KEY"),
            default_model: "gpt-4o",
            timeout_ms: 60_000
          },
          Map.get(base, :openai, %{})
        )
    }
  end

  defp get_config(app_config, key, env_var, default, parser \\ nil) do
    case Keyword.get(app_config, key) do
      nil ->
        case System.get_env(env_var) do
          nil -> default
          val when is_function(parser) -> parser.(val)
          val -> val
        end

      val ->
        val
    end
  end

  defp parse_bool("true"), do: true
  defp parse_bool("1"), do: true
  defp parse_bool(_), do: false

  defp parse_int(val) when is_binary(val) do
    case Integer.parse(val) do
      {n, _} -> n
      :error -> 0
    end
  end

  defp parse_int(val) when is_integer(val), do: val
  defp parse_int(_), do: 0

  defp parse_atom(val) when is_binary(val), do: String.to_existing_atom(val)
  defp parse_atom(val) when is_atom(val), do: val
end
