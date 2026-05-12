defmodule Prismatic.MCP.ConfigGenerator do
  @moduledoc """
  Build mcp.json fragments for MCP-aware clients (Claude Code, Cursor, etc.).

  This is the single source of truth for both:
    - the HTTP endpoint at `GET /mcp.json` (served by
      `PrismaticApi.Controllers.McpController.mcp_json/2`)
    - the file generator behind `mix prismatic.mcp.generate_config`

  Supported transports: stdio and http.
  Supported profiles: read_only (default) and full_access.
  """

  @default_service_name "prismatic-mcp"
  @default_base_url "http://127.0.0.1:4004"
  @default_profile "read_only"

  @type mode :: :stdio | :http
  @type profile :: String.t()

  @type build_opts :: [
          mode: mode(),
          service_name: String.t(),
          profile: profile(),
          base_url: String.t(),
          token: String.t() | nil,
          cwd: String.t() | nil,
          env: %{optional(String.t()) => String.t()}
        ]

  @doc """
  Build the full mcp.json config map for one server entry.

  Returns a map shaped like `%{"mcpServers" => %{name => entry}}` where
  `entry` is the canonical Claude Code MCP server descriptor for the chosen
  transport mode.
  """
  @spec build(build_opts()) :: map()
  def build(opts \\ []) do
    mode = Keyword.get(opts, :mode, :http)
    name = Keyword.get(opts, :service_name, @default_service_name)
    profile = normalize_profile(Keyword.get(opts, :profile, @default_profile))

    entry =
      case mode do
        :stdio -> stdio_entry(opts)
        :http -> http_entry(opts)
      end
      |> Map.put("profile", profile)

    %{"mcpServers" => %{name => entry}}
  end

  @doc """
  Serialize the config to pretty JSON. Returns `{:ok, iodata}` or
  `{:error, term}` from `Jason.encode/2`.
  """
  @spec to_json(map()) :: {:ok, iodata()} | {:error, term()}
  def to_json(config) when is_map(config) do
    Jason.encode(config, pretty: true)
  end

  @doc """
  Write the config to `path`. If the target exists and `force?` is false,
  back up the existing file to `<path>.bak.<UNIX_TS>` first.

  Returns `{:ok, %{path: ..., backup: nil | path}}` on success.
  """
  @spec write(map(), Path.t(), boolean()) :: {:ok, map()} | {:error, term()}
  def write(config, path, force?)
      when is_map(config) and is_binary(path) and is_boolean(force?) do
    backup = if not force? and File.exists?(path), do: backup_file(path), else: nil

    with {:ok, json} <- to_json(config),
         :ok <- File.mkdir_p(Path.dirname(path)),
         :ok <- File.write(path, [json, "\n"]) do
      {:ok, %{path: path, backup: backup}}
    end
  end

  ## ─── helpers ──────────────────────────────────────────────────────────

  defp stdio_entry(opts) do
    cwd = Keyword.get(opts, :cwd) || File.cwd!()
    env = Keyword.get(opts, :env, %{})

    entry = %{
      "command" => "mix",
      "args" => ["mcp.stdio"],
      "cwd" => cwd,
      "transport" => "stdio"
    }

    if map_size(env) > 0, do: Map.put(entry, "env", env), else: entry
  end

  defp http_entry(opts) do
    base = Keyword.get(opts, :base_url, @default_base_url)
    token = Keyword.get(opts, :token)

    entry = %{
      "transport" => "http",
      "baseUrl" => base,
      "endpoints" => %{
        "describe" => "/api/mcp/describe",
        "health" => "/api/mcp/health",
        "jsonrpc" => "/api/mcp/jsonrpc",
        "tools" => "/api/mcp/tools"
      }
    }

    case token do
      nil ->
        entry

      "" ->
        entry

      _value ->
        Map.put(entry, "auth", %{
          "type" => "bearer",
          "header" => "Authorization",
          "token" => token
        })
    end
  end

  defp backup_file(path) do
    backup_path = "#{path}.bak.#{System.system_time(:second)}"
    File.cp!(path, backup_path)
    backup_path
  end

  defp normalize_profile("full_access"), do: "full_access"
  defp normalize_profile(:full_access), do: "full_access"
  defp normalize_profile(_), do: "read_only"
end
