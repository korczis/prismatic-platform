defmodule PrismaticWeb.LLM.CLI.Config do
  @moduledoc """
  Configuration management for LLM CLI chat.

  Handles loading, saving, and managing configuration for the CLI tool,
  including backend selection, model preferences, and session settings.

  ## Configuration File

  Default location: `~/.prismatic/llm-cli.json`

  ## Configuration Structure

  ```json
  {
    "default_backend": "ollama",
    "backends": {
      "ollama": {
        "host": "http://127.0.0.1:11434",
        "model": "llama3.1:8b"
      },
      "lmstudio": {
        "host": "http://127.0.0.1:1234",
        "model": null
      },
      "openrouter": {
        "model": "meta-llama/llama-3.1-8b-instruct"
      }
    },
    "temperature": 0.7,
    "stream": true,
    "system_prompt": "You are a helpful AI assistant."
  }
  ```

  ## Environment Variable Override

  Environment variables take precedence over config file:
  - `LLM_BACKEND` - Override default backend
  - `OLLAMA_HOST` - Override Ollama host
  - `OLLAMA_MODEL` - Override Ollama model
  - `LMSTUDIO_HOST` - Override LM Studio host
  - `LMSTUDIO_MODEL` - Override LM Studio model
  - `OPENROUTER_API_KEY` - OpenRouter API key (required for OpenRouter)
  - `OPENROUTER_MODEL` - Override OpenRouter model
  """

  @config_dir Path.expand("~/.prismatic")
  @config_file Path.join(@config_dir, "llm-cli.json")

  @type config :: %{
          default_backend: atom(),
          backends: %{atom() => map()},
          temperature: float(),
          stream: boolean(),
          system_prompt: String.t() | nil
        }

  @doc """
  Load configuration from file and environment variables.

  Returns merged configuration with environment overrides applied.
  """
  @spec load() :: config()
  def load do
    file_config = load_from_file()
    apply_env_overrides(file_config)
  end

  @doc """
  Save configuration to file.
  """
  @spec save(config()) :: :ok | {:error, term()}
  def save(config) do
    ensure_config_dir()

    json = Jason.encode!(config, pretty: true)

    case File.write(@config_file, json) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Get the default configuration.
  """
  @spec default() :: config()
  def default do
    %{
      default_backend: :auto,
      backends: %{
        ollama: %{
          host: "http://127.0.0.1:11434",
          model: "llama3.1:8b"
        },
        lmstudio: %{
          host: "http://127.0.0.1:1234",
          model: nil
        },
        openrouter: %{
          model: "meta-llama/llama-3.1-8b-instruct"
        }
      },
      temperature: 0.7,
      stream: true,
      system_prompt: nil
    }
  end

  @doc """
  Get configuration for a specific backend.
  """
  @spec get_backend_config(config(), atom()) :: map()
  def get_backend_config(config, backend) do
    Map.get(config.backends, backend, %{})
  end

  @doc """
  Update a backend configuration.
  """
  @spec update_backend(config(), atom(), map()) :: config()
  def update_backend(config, backend, backend_config) do
    backends = Map.put(config.backends, backend, backend_config)
    %{config | backends: backends}
  end

  @doc """
  Get the configuration file path.
  """
  @spec config_path() :: String.t()
  def config_path, do: @config_file

  @doc """
  Check if configuration file exists.
  """
  @spec config_exists?() :: boolean()
  def config_exists?, do: File.exists?(@config_file)

  @doc """
  Initialize default configuration file if it doesn't exist.
  """
  @spec init_if_needed() :: :ok | {:error, term()}
  def init_if_needed do
    if config_exists?() do
      :ok
    else
      save(default())
    end
  end

  # Private Functions

  defp load_from_file do
    case File.read(@config_file) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} -> parse_config(data)
          {:error, _} -> default()
        end

      {:error, _} ->
        default()
    end
  end

  defp parse_config(data) when is_map(data) do
    %{
      default_backend: parse_backend(data["default_backend"]),
      backends: parse_backends(data["backends"]),
      temperature: data["temperature"] || 0.7,
      stream: data["stream"] != false,
      system_prompt: data["system_prompt"]
    }
  end

  defp parse_config(_), do: default()

  defp parse_backend("ollama"), do: :ollama
  defp parse_backend("lmstudio"), do: :lmstudio
  defp parse_backend("openrouter"), do: :openrouter
  defp parse_backend("auto"), do: :auto
  defp parse_backend(_), do: :auto

  defp parse_backends(nil), do: default().backends

  defp parse_backends(data) when is_map(data) do
    %{
      ollama: parse_backend_config(data["ollama"], :ollama),
      lmstudio: parse_backend_config(data["lmstudio"], :lmstudio),
      openrouter: parse_backend_config(data["openrouter"], :openrouter)
    }
  end

  defp parse_backends(_), do: default().backends

  defp parse_backend_config(nil, backend), do: default().backends[backend]

  defp parse_backend_config(data, _backend) when is_map(data) do
    %{
      host: data["host"],
      model: data["model"]
    }
  end

  defp parse_backend_config(_, backend), do: default().backends[backend]

  defp apply_env_overrides(config) do
    config
    |> apply_backend_override()
    |> apply_ollama_overrides()
    |> apply_lmstudio_overrides()
    |> apply_openrouter_overrides()
  end

  defp apply_backend_override(config) do
    case System.get_env("LLM_BACKEND") do
      nil -> config
      backend -> %{config | default_backend: parse_backend(backend)}
    end
  end

  defp apply_ollama_overrides(config) do
    ollama_config = get_backend_config(config, :ollama)

    ollama_config =
      case System.get_env("OLLAMA_HOST") do
        nil -> ollama_config
        host -> Map.put(ollama_config, :host, host)
      end

    ollama_config =
      case System.get_env("OLLAMA_MODEL") do
        nil -> ollama_config
        model -> Map.put(ollama_config, :model, model)
      end

    update_backend(config, :ollama, ollama_config)
  end

  defp apply_lmstudio_overrides(config) do
    lmstudio_config = get_backend_config(config, :lmstudio)

    lmstudio_config =
      case System.get_env("LMSTUDIO_HOST") do
        nil -> lmstudio_config
        host -> Map.put(lmstudio_config, :host, host)
      end

    lmstudio_config =
      case System.get_env("LMSTUDIO_MODEL") do
        nil -> lmstudio_config
        model -> Map.put(lmstudio_config, :model, model)
      end

    update_backend(config, :lmstudio, lmstudio_config)
  end

  defp apply_openrouter_overrides(config) do
    openrouter_config = get_backend_config(config, :openrouter)

    openrouter_config =
      case System.get_env("OPENROUTER_MODEL") do
        nil -> openrouter_config
        model -> Map.put(openrouter_config, :model, model)
      end

    update_backend(config, :openrouter, openrouter_config)
  end

  defp ensure_config_dir do
    File.mkdir_p(@config_dir)
  end
end
