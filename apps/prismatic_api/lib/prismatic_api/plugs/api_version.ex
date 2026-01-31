defmodule PrismaticApi.Plugs.ApiVersion do
  @moduledoc """
  Plug for extracting and validating API version from request path.

  Extracts the version prefix from paths like `/api/v1/...` and assigns
  it to `conn.assigns.api_version`. Rejects requests with unsupported versions.

  ## Supported Versions

  - `v1` - Current stable API version (default)

  ## Configuration

  - `:supported_versions` - List of supported version strings (default: `["v1"]`)
  - `:default_version` - Default version if none provided (default: `"v1"`)

  ## Examples

      # In router pipeline:
      plug PrismaticApi.Plugs.ApiVersion

      # With custom options:
      plug PrismaticApi.Plugs.ApiVersion,
        supported_versions: ["v1", "v2"],
        default_version: "v1"
  """

  @behaviour Plug

  import Plug.Conn

  require Logger

  @default_supported_versions ["v1"]
  @default_version "v1"

  @type opts :: %{
          supported_versions: [String.t()],
          default_version: String.t()
        }

  @impl true
  @spec init(keyword()) :: opts()
  def init(opts) do
    %{
      supported_versions:
        Keyword.get(opts, :supported_versions, @default_supported_versions),
      default_version: Keyword.get(opts, :default_version, @default_version)
    }
  end

  @impl true
  @spec call(Plug.Conn.t(), opts()) :: Plug.Conn.t()
  def call(conn, opts) do
    case extract_version(conn) do
      {:ok, version} ->
        validate_and_assign_version(conn, version, opts)

      :no_version ->
        # Use default version
        assign(conn, :api_version, opts.default_version)
    end
  end

  @spec extract_version(Plug.Conn.t()) :: {:ok, String.t()} | :no_version
  defp extract_version(conn) do
    # Extract version from path segments
    # Expected format: /api/v1/... or /api/v2/...
    case conn.path_info do
      ["api", version | _rest] when is_binary(version) ->
        if String.starts_with?(version, "v") do
          {:ok, version}
        else
          :no_version
        end

      _ ->
        :no_version
    end
  end

  @spec validate_and_assign_version(Plug.Conn.t(), String.t(), opts()) :: Plug.Conn.t()
  defp validate_and_assign_version(conn, version, opts) do
    if version in opts.supported_versions do
      conn
      |> assign(:api_version, version)
      |> put_resp_header("x-api-version", version)
    else
      reject_unsupported_version(conn, version, opts.supported_versions)
    end
  end

  @spec reject_unsupported_version(Plug.Conn.t(), String.t(), [String.t()]) :: Plug.Conn.t()
  defp reject_unsupported_version(conn, version, supported_versions) do
    Logger.warning(
      "Unsupported API version requested: #{version}",
      requested_version: version,
      supported_versions: supported_versions,
      path: conn.request_path
    )

    error_response = %{
      ok: false,
      error: "Unsupported API version: #{version}",
      message: "The requested API version is not supported.",
      supported_versions: supported_versions,
      code: "UNSUPPORTED_API_VERSION"
    }

    conn
    |> put_resp_content_type("application/json")
    |> send_resp(400, Jason.encode!(error_response))
    |> halt()
  end
end
