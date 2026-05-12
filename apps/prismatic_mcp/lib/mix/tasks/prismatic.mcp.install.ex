defmodule Mix.Tasks.Prismatic.Mcp.Install do
  @moduledoc """
  Install the MCP server entry into the local project's `.mcp.json` so that
  Claude Code (and compatible MCP clients) can discover and launch it.

  This is a thin orchestrator that:

    1. Calls `Prismatic.MCP.ConfigGenerator.build/1` with user-supplied flags
       (mode, profile, token, base-url, cwd, service-name).
    2. Writes `.mcp.json` (or a custom `--output` path), backing up any
       existing file unless `--force` is passed.
    3. Optionally calls `mix mcp.daemon install-launchd` or
       `install-systemd` when `--service=launchd|systemd` is given.

  ## Usage

      mix prismatic.mcp.install                       # default: http, read_only, .mcp.json
      mix prismatic.mcp.install --mode stdio          # use stdio transport
      mix prismatic.mcp.install --profile full_access # allow mutating tools
      mix prismatic.mcp.install --service launchd     # also register macOS service
      mix prismatic.mcp.install --service systemd     # also register Linux service

  ## Options

  Inherits all flags from `mix prismatic.mcp.generate_config`. Additionally:

    * `--service` — `launchd`, `systemd`, or `none` (default: `none`)
    * `--no-doctor` — skip post-install doctor run
  """
  use Mix.Task

  alias Prismatic.MCP.ConfigGenerator

  @shortdoc "Install MCP config + (optional) OS service registration"

  @switches [
    mode: :string,
    profile: :string,
    base_url: :string,
    token: :string,
    cwd: :string,
    service_name: :string,
    output: :string,
    force: :boolean,
    service: :string,
    no_doctor: :boolean,
    env_pass: :string
  ]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    {opts, _, _} = OptionParser.parse(args, switches: @switches)

    config_opts = build_config_opts(opts)
    config = ConfigGenerator.build(config_opts)

    output = opts[:output] || Path.join(File.cwd!(), ".mcp.json")
    force? = opts[:force] || false

    case ConfigGenerator.write(config, output, force?) do
      {:ok, %{path: path, backup: backup}} ->
        report_write(path, backup, opts)

      {:error, reason} ->
        Mix.raise("Failed to write #{output}: #{inspect(reason)}")
    end

    install_os_service(opts[:service])

    unless opts[:no_doctor] do
      Mix.shell().info("")
      Mix.shell().info("Running post-install doctor...")
      Mix.Task.run("prismatic.mcp.doctor", [])
    end

    :ok
  end

  defp build_config_opts(opts) do
    [
      mode: parse_mode(opts[:mode]),
      profile: opts[:profile] || System.get_env("PRISMATIC_MCP_PROFILE") || "read_only",
      token: opts[:token] || System.get_env("PRISMATIC_MCP_TOKEN"),
      base_url: opts[:base_url] || derive_base_url(),
      cwd: opts[:cwd] || File.cwd!(),
      service_name: opts[:service_name] || "prismatic-mcp",
      env: parse_env_pass(opts[:env_pass])
    ]
  end

  defp report_write(path, nil, opts) do
    mode = parse_mode(opts[:mode])
    profile = opts[:profile] || "read_only"

    Mix.shell().info("""

    [mcp.install] Wrote #{path}
      mode    : #{mode}
      profile : #{profile}
      backup  : (none — was a new file)
    """)
  end

  defp report_write(path, backup, opts) do
    mode = parse_mode(opts[:mode])
    profile = opts[:profile] || "read_only"

    Mix.shell().info("""

    [mcp.install] Wrote #{path}
      mode    : #{mode}
      profile : #{profile}
      backup  : #{backup}
    """)
  end

  defp install_os_service(nil), do: :ok
  defp install_os_service(""), do: :ok
  defp install_os_service("none"), do: :ok

  defp install_os_service("launchd") do
    Mix.shell().info(
      "[mcp.install] Installing launchd service via `mix mcp.daemon install-launchd`..."
    )

    Mix.Task.run("mcp.daemon", ["install-launchd"])
  end

  defp install_os_service("systemd") do
    Mix.shell().info(
      "[mcp.install] Installing systemd unit via `mix mcp.daemon install-systemd`..."
    )

    Mix.Task.run("mcp.daemon", ["install-systemd"])
  end

  defp install_os_service(other) do
    Mix.raise("--service must be 'launchd', 'systemd', or 'none' (got #{inspect(other)})")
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
