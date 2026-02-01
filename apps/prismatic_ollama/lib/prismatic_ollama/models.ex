defmodule PrismaticOllama.Models do
  @moduledoc """
  Model management operations for Ollama.

  Provides functions to list, inspect, and pull local Ollama models.
  """

  alias PrismaticOllama.Telemetry

  @doc """
  List all available Ollama models.

  ## Returns

    * `{:ok, models}` - List of model info maps with `:name`, `:size`, `:modified_at`
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, models} = PrismaticOllama.Models.list()
      iex> is_list(models)
      true

      iex> {:ok, [model | _]} = PrismaticOllama.Models.list()
      iex> is_binary(model.name)
      true

  """
  @spec list() :: {:ok, [map()]} | {:error, term()}
  def list do
    Telemetry.emit([:prismatic_ollama, :models, :list])

    case http_client().get("/api/tags") do
      {:ok, %{"models" => models}} ->
        parsed = Enum.map(models, &parse_model/1)
        {:ok, parsed}

      {:ok, unexpected} ->
        {:error, {:unexpected_response, unexpected}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get detailed information about a specific model.

  ## Parameters

    * `model_name` - Model identifier (e.g., "qwen2.5-coder:7b")

  ## Returns

    * `{:ok, info}` - Model detail map with `:modelfile`, `:parameters`, `:template`
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, info} = PrismaticOllama.Models.info("test-model")
      iex> is_binary(info.modelfile)
      true

  """
  @spec info(String.t()) :: {:ok, map()} | {:error, term()}
  def info(model_name) when is_binary(model_name) do
    case http_client().post("/api/show", %{name: model_name}) do
      {:ok, response} ->
        {:ok,
         %{
           modelfile: Map.get(response, "modelfile", ""),
           parameters: Map.get(response, "parameters", ""),
           template: Map.get(response, "template", ""),
           details: Map.get(response, "details", %{}),
           model_info: Map.get(response, "model_info", %{})
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Pull a model from the Ollama registry.

  ## Parameters

    * `model_name` - Model to pull (e.g., "llama3:8b")

  ## Returns

    * `{:ok, result}` - Map with `:status` and `:model`
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, result} = PrismaticOllama.Models.pull("test-model")
      iex> result.status
      "success"

  """
  @spec pull(String.t()) :: {:ok, map()} | {:error, term()}
  def pull(model_name) when is_binary(model_name) do
    case http_client().post("/api/pull", %{name: model_name, stream: false}) do
      {:ok, %{"status" => status}} ->
        {:ok, %{status: status, model: model_name}}

      {:ok, unexpected} ->
        {:error, {:unexpected_response, unexpected}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Parse a raw model map from the Ollama API into a structured map.

  ## Parameters

    * `model` - Raw model map from the API response

  ## Returns

  A structured map with `:name`, `:size`, `:digest`, `:modified_at`, and `:details`.

  ## Examples

      iex> raw = %{"name" => "llama3:8b", "size" => 4_000_000, "digest" => "abc123", "modified_at" => "2025-01-01T00:00:00Z", "details" => %{}}
      iex> parsed = PrismaticOllama.Models.parse_model(raw)
      iex> parsed.name
      "llama3:8b"

      iex> PrismaticOllama.Models.parse_model(%{}).name
      "unknown"

  """
  @spec parse_model(map()) :: map()
  def parse_model(model) do
    %{
      name: Map.get(model, "name", "unknown"),
      size: Map.get(model, "size", 0),
      digest: Map.get(model, "digest", ""),
      modified_at: Map.get(model, "modified_at", ""),
      details: Map.get(model, "details", %{})
    }
  end

  @spec http_client() :: module()
  defp http_client do
    PrismaticOllama.HttpClient.client()
  end
end
