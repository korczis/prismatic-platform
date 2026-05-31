defmodule Mix.Tasks.Livebook do
  @shortdoc "Launch Livebook connected to running Prismatic instances"
  @moduledoc """
  Launch Livebook with connection to running Prismatic instances.

  ## Usage

      # Launch Livebook connected to local Prismatic (default)
      mix livebook

      # Launch connected to local Prismatic with specific node name
      mix livebook --local

      # Launch connected to remote Prismatic on prismatic-platform.com
      mix livebook --remote

      # Launch standalone Livebook (no node connection)
      mix livebook --standalone

      # Launch with custom node name and cookie
      mix livebook --node prismatic@custom.domain --cookie mycookie

  ## Examples

      # Connect to local development instance
      mix livebook --local

      # Connect to production instance (requires VPN/access)
      mix livebook --remote

      # Standalone for notebook development
      mix livebook --standalone

  ## Configuration

  This task automatically handles:
  - Node name discovery and connection
  - Cookie management for security
  - Port allocation (avoids conflicts)
  - Proper distributed Erlang setup

  ## Livebooks Directory

  Your livebooks are stored in `livebooks/` directory:
  - `livebooks/development/` - Development and connection guides
  - `livebooks/features/` - Feature-specific notebooks
  - `livebooks/osint/` - OSINT analysis notebooks

  The task automatically sets the default notebook directory to `livebooks/`.
  """

  use Mix.Task

  @impl Mix.Task
  def run(args) do
    {parsed, _args, _invalid} = OptionParser.parse(args,
      switches: [
        local: :boolean,
        remote: :boolean,
        standalone: :boolean,
        node: :string,
        cookie: :string,
        port: :integer,
        help: :boolean
      ],
      aliases: [
        l: :local,
        r: :remote,
        s: :standalone,
        n: :node,
        c: :cookie,
        p: :port,
        h: :help
      ]
    )

    if parsed[:help] do
      show_help()
      return
    end

    config = determine_config(parsed)

    Mix.shell().info("🚀 Starting Livebook with configuration:")
    Mix.shell().info("   Mode: #{config.mode}")
    Mix.shell().info("   Port: #{config.port}")
    if config.node_name do
      Mix.shell().info("   Node: #{config.node_name}")
      Mix.shell().info("   Cookie: #{String.slice(to_string(config.cookie), 0, 8)}...")
    end
    Mix.shell().info("   Notebooks: #{config.notebooks_path}")
    Mix.shell().info("")

    # Ensure livebooks directory exists
    File.mkdir_p!(config.notebooks_path)

    # Launch Livebook
    launch_livebook(config)
  end

  defp determine_config(parsed) do
    cond do
      parsed[:standalone] ->
        %{
          mode: :standalone,
          port: parsed[:port] || find_available_port(8080),
          node_name: nil,
          cookie: nil,
          notebooks_path: "livebooks"
        }

      parsed[:remote] ->
        %{
          mode: :remote,
          port: parsed[:port] || find_available_port(8080),
          node_name: parsed[:node] || "prismatic@prismatic-platform.com",
          cookie: parsed[:cookie] || get_remote_cookie(),
          notebooks_path: "livebooks"
        }

      parsed[:node] && parsed[:cookie] ->
        %{
          mode: :custom,
          port: parsed[:port] || find_available_port(8080),
          node_name: parsed[:node],
          cookie: parsed[:cookie],
          notebooks_path: "livebooks"
        }

      true -> # Default to local
        %{
          mode: :local,
          port: parsed[:port] || find_available_port(8080),
          node_name: parsed[:node] || discover_local_node(),
          cookie: parsed[:cookie] || get_local_cookie(),
          notebooks_path: "livebooks"
        }
    end
  end

  defp discover_local_node do
    # Try to discover running Prismatic node
    hostname = System.get_env("HOSTNAME") || :inet.gethostname() |> elem(1) |> to_string()

    candidates = [
      "prismatic@#{hostname}",
      "prismatic@localhost",
      "prismatic@127.0.0.1"
    ]

    # If Phoenix is running, try to connect to its node
    case System.cmd("pgrep", ["-f", "prismatic"], stderr_to_stdout: true) do
      {_output, 0} ->
        # Prismatic process found, use first candidate
        Enum.at(candidates, 0)
      _ ->
        # No running process, use localhost
        "prismatic@localhost"
    end
  end

  defp get_local_cookie do
    # Try to get cookie from various sources
    cond do
      System.get_env("RELEASE_COOKIE") ->
        System.get_env("RELEASE_COOKIE")

      System.get_env("ELIXIR_COOKIE") ->
        System.get_env("ELIXIR_COOKIE")

      File.exists?(".erlang.cookie") ->
        File.read!(".erlang.cookie") |> String.trim()

      true ->
        "development_cookie_#{:erlang.phash2(System.get_env("USER", "prismatic"))}"
    end
  end

  defp get_remote_cookie do
    # For remote connections, try environment or prompt user
    case System.get_env("PRISMATIC_REMOTE_COOKIE") do
      nil ->
        Mix.shell().error("❌ Remote cookie not found!")
        Mix.shell().info("Set PRISMATIC_REMOTE_COOKIE environment variable or use --cookie option")
        Mix.shell().info("Example: export PRISMATIC_REMOTE_COOKIE=your_production_cookie")
        exit({:shutdown, 1})

      cookie -> cookie
    end
  end

  defp find_available_port(start_port) do
    case :gen_tcp.listen(start_port, []) do
      {:ok, socket} ->
        :gen_tcp.close(socket)
        start_port

      {:error, :eaddrinuse} ->
        find_available_port(start_port + 1)
    end
  end

  defp launch_livebook(config) do
    # Build Livebook command
    cmd_args = build_livebook_args(config)

    Mix.shell().info("💫 Launching Livebook...")
    Mix.shell().info("   Command: livebook server #{Enum.join(cmd_args, " ")}")
    Mix.shell().info("")
    Mix.shell().info("📚 Opening browser to http://localhost:#{config.port}")
    Mix.shell().info("📂 Default notebook directory: #{config.notebooks_path}/")
    Mix.shell().info("")

    if config.node_name do
      Mix.shell().info("🔗 Connection Info:")
      Mix.shell().info("   To connect manually, use:")
      Mix.shell().info("   Node.connect(:\"#{config.node_name}\")")
      Mix.shell().info("")
    end

    # Launch Livebook server
    case System.cmd("livebook", ["server" | cmd_args],
      into: IO.stream(:stdio, :line),
      stderr_to_stdout: true
    ) do
      {_, 0} -> :ok
      {_, code} ->
        Mix.shell().error("❌ Livebook failed with exit code #{code}")
        Mix.shell().info("💡 Make sure Livebook is installed: mix escript.install hex livebook")
        exit({:shutdown, code})
    end
  end

  defp build_livebook_args(config) do
    base_args = [
      "--port", to_string(config.port),
      "--home", config.notebooks_path,
      "--open"
    ]

    case config.node_name do
      nil -> base_args
      node_name ->
        base_args ++ [
          "--name", to_string(node_name),
          "--cookie", to_string(config.cookie)
        ]
    end
  end

  defp show_help do
    Mix.shell().info("""
    📚 Prismatic Livebook Launcher

    Launch Livebook connected to running Prismatic instances.

    ## QUICK START

        mix livebook              # Connect to local Prismatic
        mix livebook --remote     # Connect to prismatic-platform.com
        mix livebook --standalone # No connection (notebook development)

    ## OPTIONS

        --local, -l          Connect to local Prismatic instance (default)
        --remote, -r         Connect to prismatic-platform.com
        --standalone, -s     Launch without node connection
        --node, -n NODE      Custom node name (e.g. prismatic@custom.domain)
        --cookie, -c COOKIE  Custom cookie for authentication
        --port, -p PORT      Custom port (default: auto-detect from 8080)
        --help, -h           Show this help

    ## ENVIRONMENT VARIABLES

        PRISMATIC_REMOTE_COOKIE   Cookie for remote connections
        RELEASE_COOKIE            Release cookie (used if available)
        ELIXIR_COOKIE            Elixir development cookie

    ## EXAMPLES

        # Local development
        mix livebook --local

        # Production connection (requires access)
        export PRISMATIC_REMOTE_COOKIE=prod_cookie_here
        mix livebook --remote

        # Custom connection
        mix livebook --node myapp@server.com --cookie secret123

        # Standalone for notebook development
        mix livebook --standalone

    ## NOTEBOOK DIRECTORIES

        livebooks/development/    Connection guides and dev tools
        livebooks/features/       Feature-specific analysis
        livebooks/osint/         OSINT intelligence notebooks

    ## TROUBLESHOOTING

    If Livebook is not installed:
        mix escript.install hex livebook

    If connection fails:
        - Check if Prismatic is running
        - Verify node name matches
        - Ensure cookie is correct
        - Check network connectivity for remote connections

    📖 See livebooks/development/prismatic-connect.livemd for detailed connection guide.
    """)
  end
end
