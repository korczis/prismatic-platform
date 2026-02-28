defmodule PrismaticOllama.Health do
  @moduledoc """
  Health and status checking for the Ollama service.

  Verifies connectivity and operational status of the local Ollama
  server, including version information and available model count.
  """

  alias PrismaticOllama.Telemetry

  @doc """
  Check the health of the Ollama service.

  Verifies that the Ollama server is reachable and responding by
  fetching version information and model count.

  ## Returns

    * `{:ok, health}` - Health status map with `:status`, `:version`, `:models_count`
    * `{:error, reason}` - Error tuple (never returned; unhealthy state is reported in the ok tuple)

  ## Examples

      iex> {:ok, health} = PrismaticOllama.Health.check()
      iex> health.status
      :healthy

      iex> {:ok, health} = PrismaticOllama.Health.check()
      iex> is_integer(health.models_count)
      true

  """
  @spec check() :: {:ok, map()}
  def check do
    Telemetry.emit([:prismatic_ollama, :health, :check])

    with {:ok, version_info} <- get_version(),
         {:ok, models_count} <- get_models_count() do
      {:ok,
       %{
         status: :healthy,
         version: version_info,
         models_count: models_count,
         base_url: base_url()
       }}
    else
      {:error, reason} ->
        {:ok,
         %{
           status: :unhealthy,
           error: inspect(reason),
           version: nil,
           models_count: 0,
           base_url: base_url()
         }}
    end
  end

  @doc """
  Get the Ollama server version.

  ## Returns

    * `{:ok, version}` - Version string
    * `{:error, reason}` - Error tuple

  ## Examples

      iex> {:ok, version} = PrismaticOllama.Health.version()
      iex> is_binary(version)
      true

  """
  @spec version() :: {:ok, String.t()} | {:error, term()}
  def version do
    get_version()
  end

  @spec get_version() :: {:ok, String.t()} | {:error, term()}
  defp get_version do
    case http_client().get("/api/version") do
      {:ok, %{"version" => v}} -> {:ok, v}
      {:ok, _} -> {:ok, "unknown"}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec get_models_count() :: {:ok, non_neg_integer()} | {:error, term()}
  defp get_models_count do
    case http_client().get("/api/tags") do
      {:ok, %{"models" => models}} -> {:ok, length(models)}
      {:ok, _} -> {:ok, 0}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec base_url() :: String.t()
  defp base_url do
    Application.get_env(:prismatic_ollama, :base_url, "http://localhost:11434")
  end

  @spec http_client() :: module()
  defp http_client do
    PrismaticOllama.HttpClient.client()
  end
end
