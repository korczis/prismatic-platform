defmodule Mix.Tasks.Prismatic.Mcp.GenerateConfig do
  @moduledoc """
  Generate an `mcp.json` client config for Claude Code and compatible MCP
  clients. Delegates to `Prismatic.MCP.ConfigGenerator`.

  ## Usage

      mix prismatic.mcp.generate_config [options]

  ## Options

    * `--mode` — `stdio` or `http` (default: `http`)
    * `--profile` — `read_only` or `full_access` (default: `read_only`)
    * `--base-url` — base URL for HTTP mode (default: `http://127.0.0.1:4004`)
    * `--token` — bearer token for HTTP mode (default: `$PRISMATIC_MCP_TOKEN`)
    * `--cwd` — working directory for stdio mode (default: current dir)
    * `--service-name` — server name in `mcpServers` (default: `prismatic-mcp`)
    * `--output` — target path (default: `.mcp.json` in current dir)
    * `--force` — overwrite without backup
    * `--stdout` — print to stdout instead of writing a file
    * `--env-pass` — comma-separated env var names to inject under `"env"` (stdio only)

  ## Examples

      mix prismatic.mcp.generate_config --mode stdio --output .mcp.json
      mix prismatic.mcp.generate_config --mode http --base-url http://127.0.0.1:4004 --token abc123
      mix prismatic.mcp.generate_config --stdout
  """
  use Mix.Task

  alias Prismatic.MCP.ConfigGenerator

  @shortdoc "Generate mcp.json for Claude Code / MCP clients"

  @switches [
    mode: :string,
    profile: :string,
    base_url: :string,
    token: :string,
    cwd: :string,
    service_name: :string,
    output: :string,
    force: :boolean,
    stdout: :boolean,
    env_pass: :string
  ]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)
    config = build_config(opts)

    if opts[:stdout] do
      emit_stdout(config)
    else
      emit_to_file(config, opts)
    end

    :ok
  end

  defp build_config(opts) do
    ConfigGenerator.build(
      mode: parse_mode(opts[:mode]),
      profile: opts[:profile] || System.get_env("PRISMATIC_MCP_PROFILE") || "read_only",
      base_url: opts[:base_url] || derive_base_url(),
      token: opts[:token] || System.get_env("PRISMATIC_MCP_TOKEN"),
      cwd: opts[:cwd] || File.cwd!(),
      service_name: opts[:service_name] || "prismatic-mcp",
      env: parse_env_pass(opts[:env_pass])
    )
  end

  defp emit_stdout(config) do
    {:ok, json} = ConfigGenerator.to_json(config)
    IO.puts(json)
  end

  defp emit_to_file(config, opts) do
    output = opts[:output] || Path.join(File.cwd!(), ".mcp.json")
    force? = opts[:force] || false
    mode = parse_mode(opts[:mode])
    profile = opts[:profile] || "read_only"

    case ConfigGenerator.write(config, output, force?) do
      {:ok, %{path: path, backup: nil}} ->
        Mix.shell().info("[mcp] wrote #{path} (mode=#{mode}, profile=#{profile})")

      {:ok, %{path: path, backup: backup}} ->
        Mix.shell().info(
          "[mcp] wrote #{path} (mode=#{mode}, profile=#{profile}); previous backed up to #{backup}"
        )

      {:error, reason} ->
        Mix.raise("Failed to write #{output}: #{inspect(reason)}")
    end
  end

  defp parse_mode("stdio"), do: :stdio
  defp parse_mode("http"), do: :http
  defp parse_mode(nil), do: :http

  defp parse_mode(other) do
    Mix.raise("--mode must be 'stdio' or 'http', got: #{inspect(other)}")
  end

  defp parse_env_pass(nil), do: %{}
  defp parse_env_pass(""), do: %{}

  defp parse_env_pass(csv) when is_binary(csv) do
    csv
    |> String.split(",", trim: true)
    |> Enum.map(&String.trim/1)
    |> Enum.reduce(%{}, fn name, acc ->
      case System.get_env(name) do
        nil -> acc
        "" -> acc
        value -> Map.put(acc, name, value)
      end
    end)
  end

  defp derive_base_url do
    port = System.get_env("PRISMATIC_MCP_PORT") || System.get_env("API_PORT") || "4004"
    bind = System.get_env("PRISMATIC_MCP_BIND") || "127.0.0.1"
    "http://#{bind}:#{port}"
  end
end
