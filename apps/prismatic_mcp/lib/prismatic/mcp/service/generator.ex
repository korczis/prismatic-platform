defmodule Prismatic.MCP.Service.Generator do
  @moduledoc """
  Generates portable, generic service configurations for macOS (launchd) and Linux (systemd).

  All paths are auto-detected at runtime - no hardcoded values.

  ## Usage

      # Generate launchd plist for macOS
      {:ok, plist} = Generator.generate_launchd()

      # Generate systemd service for Linux
      {:ok, service} = Generator.generate_systemd()

      # Install with custom options
      {:ok, path} = Generator.install_launchd(port: 4000, run_at_load: false)

  ## Environment Detection

  The generator automatically detects:
  - Elixir/Mix executable paths
  - Project working directory
  - User home directory
  - System PATH
  - Current MIX_ENV
  """

  require EEx
  require Logger

  @launchd_template_path "priv/launchd/com.prismatic.mcp.plist.eex"
  @systemd_template_path "priv/systemd/prismatic-mcp.service.eex"

  @type launchd_opts :: [
          label: String.t(),
          port: non_neg_integer() | nil,
          mix_env: String.t(),
          run_at_load: boolean(),
          keep_alive: boolean(),
          throttle_interval: non_neg_integer(),
          extra_env: [{String.t(), String.t()}],
          stdout_path: String.t(),
          stderr_path: String.t()
        ]

  @type systemd_opts :: [
          service_name: String.t(),
          port: non_neg_integer() | nil,
          mix_env: String.t(),
          restart: String.t(),
          restart_sec: non_neg_integer(),
          extra_env: [{String.t(), String.t()}]
        ]

  @doc """
  Detects runtime environment and returns a map of auto-detected values.
  """
  @spec detect_environment() :: %{
          elixir_path: String.t(),
          mix_path: String.t(),
          working_directory: String.t(),
          home: String.t(),
          path: String.t(),
          user: String.t(),
          mix_env: String.t()
        }
  def detect_environment do
    %{
      elixir_path: find_executable("elixir"),
      mix_path: find_executable("mix"),
      working_directory: find_project_root(),
      home: System.user_home!(),
      path: build_path(),
      user: System.get_env("USER") || System.get_env("USERNAME") || "nobody",
      mix_env: if(function_exported?(Mix, :env, 0), do: to_string(Mix.env()), else: "prod")
    }
  end

  @doc """
  Generates a launchd plist configuration from the EEx template.

  ## Options

    * `:label` - Service label (default: "com.prismatic.mcp")
    * `:port` - Port to listen on (default: nil - no socket)
    * `:mix_env` - Mix environment (default: auto-detected)
    * `:run_at_load` - Start on system boot (default: true)
    * `:keep_alive` - Restart if crashed (default: true)
    * `:throttle_interval` - Seconds between restart attempts (default: 30)
    * `:extra_env` - Additional environment variables as keyword list
    * `:stdout_path` - Path for stdout log (default: /tmp/com.prismatic.mcp.stdout)
    * `:stderr_path` - Path for stderr log (default: /tmp/com.prismatic.mcp.stderr)

  ## Examples

      {:ok, plist} = Generator.generate_launchd(port: 4000)
      {:ok, plist} = Generator.generate_launchd(extra_env: [GITHUB_TOKEN: "xxx"])

  """
  @spec generate_launchd(launchd_opts()) :: {:ok, String.t()} | {:error, term()}
  def generate_launchd(opts \\ []) do
    env = detect_environment()

    label = Keyword.get(opts, :label, "com.prismatic.mcp")

    assigns = %{
      label: label,
      elixir_path: env.elixir_path,
      working_directory: env.working_directory,
      home: env.home,
      path: env.path,
      mix_env: Keyword.get(opts, :mix_env, env.mix_env),
      port: Keyword.get(opts, :port, nil),
      run_at_load: Keyword.get(opts, :run_at_load, true),
      keep_alive: Keyword.get(opts, :keep_alive, true),
      throttle_interval: Keyword.get(opts, :throttle_interval, 30),
      extra_env: Keyword.get(opts, :extra_env, []) |> normalize_env(),
      stdout_path: Keyword.get(opts, :stdout_path, "/tmp/#{label}.stdout"),
      stderr_path: Keyword.get(opts, :stderr_path, "/tmp/#{label}.stderr")
    }

    template_path = get_template_path(@launchd_template_path)

    case File.read(template_path) do
      {:ok, template} ->
        result = EEx.eval_string(template, assigns: assigns)
        {:ok, result}

      {:error, reason} ->
        {:error, {:template_not_found, template_path, reason}}
    end
  end

  @doc """
  Generates a systemd service configuration from the EEx template.

  ## Options

    * `:service_name` - Service name (default: "prismatic-mcp")
    * `:port` - Port to listen on (default: nil)
    * `:mix_env` - Mix environment (default: auto-detected)
    * `:restart` - Restart policy (default: "on-failure")
    * `:restart_sec` - Seconds before restart (default: 5)
    * `:extra_env` - Additional environment variables

  """
  @spec generate_systemd(systemd_opts()) :: {:ok, String.t()} | {:error, term()}
  def generate_systemd(opts \\ []) do
    env = detect_environment()

    service_name = Keyword.get(opts, :service_name, "prismatic-mcp")

    assigns = %{
      service_name: service_name,
      description: "Prismatic MCP Daemon",
      elixir_path: env.elixir_path,
      working_directory: env.working_directory,
      user: env.user,
      home: env.home,
      path: env.path,
      mix_env: Keyword.get(opts, :mix_env, env.mix_env),
      port: Keyword.get(opts, :port, nil),
      restart: Keyword.get(opts, :restart, "on-failure"),
      restart_sec: Keyword.get(opts, :restart_sec, 5),
      extra_env: Keyword.get(opts, :extra_env, []) |> normalize_env()
    }

    template_path = get_template_path(@systemd_template_path)

    case File.read(template_path) do
      {:ok, template} ->
        result = EEx.eval_string(template, assigns: assigns)
        {:ok, result}

      {:error, reason} ->
        {:error, {:template_not_found, template_path, reason}}
    end
  end

  @doc """
  Installs the launchd service to ~/Library/LaunchAgents/.

  Returns the path to the installed plist file.
  """
  @spec install_launchd(launchd_opts()) :: {:ok, String.t()} | {:error, term()}
  def install_launchd(opts \\ []) do
    label = Keyword.get(opts, :label, "com.prismatic.mcp")
    target_dir = Path.join(System.user_home!(), "Library/LaunchAgents")
    target_path = Path.join(target_dir, "#{label}.plist")

    with :ok <- File.mkdir_p(target_dir),
         {:ok, content} <- generate_launchd(opts),
         :ok <- File.write(target_path, content) do
      Logger.info("Installed launchd service to #{target_path}")
      {:ok, target_path}
    end
  end

  @doc """
  Installs the systemd service to ~/.config/systemd/user/ (user service).

  Returns the path to the installed service file.
  """
  @spec install_systemd(systemd_opts()) :: {:ok, String.t()} | {:error, term()}
  def install_systemd(opts \\ []) do
    service_name = Keyword.get(opts, :service_name, "prismatic-mcp")
    target_dir = Path.join(System.user_home!(), ".config/systemd/user")
    target_path = Path.join(target_dir, "#{service_name}.service")

    with :ok <- File.mkdir_p(target_dir),
         {:ok, content} <- generate_systemd(opts),
         :ok <- File.write(target_path, content) do
      Logger.info("Installed systemd service to #{target_path}")
      {:ok, target_path}
    end
  end

  @doc """
  Loads and starts the launchd service.
  """
  @spec load_launchd(String.t()) :: :ok | {:error, term()}
  def load_launchd(label \\ "com.prismatic.mcp") do
    plist_path = Path.join([System.user_home!(), "Library/LaunchAgents", "#{label}.plist"])

    case System.cmd("launchctl", ["load", plist_path], stderr_to_stdout: true) do
      {_, 0} ->
        Logger.info("Loaded launchd service: #{label}")
        :ok

      {output, code} ->
        {:error, {:launchctl_failed, code, output}}
    end
  end

  @doc """
  Unloads and stops the launchd service.
  """
  @spec unload_launchd(String.t()) :: :ok | {:error, term()}
  def unload_launchd(label \\ "com.prismatic.mcp") do
    plist_path = Path.join([System.user_home!(), "Library/LaunchAgents", "#{label}.plist"])

    case System.cmd("launchctl", ["unload", plist_path], stderr_to_stdout: true) do
      {_, 0} ->
        Logger.info("Unloaded launchd service: #{label}")
        :ok

      {output, code} ->
        {:error, {:launchctl_failed, code, output}}
    end
  end

  @doc """
  Uninstalls the launchd service completely.
  """
  @spec uninstall_launchd(String.t()) :: :ok | {:error, term()}
  def uninstall_launchd(label \\ "com.prismatic.mcp") do
    plist_path = Path.join([System.user_home!(), "Library/LaunchAgents", "#{label}.plist"])

    # Try to unload first (ignore errors if not loaded)
    _ = unload_launchd(label)

    case File.rm(plist_path) do
      :ok ->
        Logger.info("Uninstalled launchd service: #{plist_path}")
        :ok

      {:error, :enoent} ->
        {:error, :not_installed}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Checks the status of a launchd service.
  """
  @spec launchd_status(String.t()) ::
          {:ok, :running | :stopped | :not_installed} | {:error, term()}
  def launchd_status(label \\ "com.prismatic.mcp") do
    plist_path = Path.join([System.user_home!(), "Library/LaunchAgents", "#{label}.plist"])

    if File.exists?(plist_path) do
      case System.cmd("launchctl", ["list"], stderr_to_stdout: true) do
        {output, 0} ->
          if String.contains?(output, label) do
            {:ok, :running}
          else
            {:ok, :stopped}
          end

        {_, _} ->
          {:ok, :stopped}
      end
    else
      {:ok, :not_installed}
    end
  end

  # Private helpers

  defp find_executable(name) do
    case System.find_executable(name) do
      nil ->
        # Try common locations
        common_paths = [
          "/usr/local/bin/#{name}",
          "/opt/homebrew/bin/#{name}",
          "/usr/bin/#{name}",
          Path.expand("~/.asdf/shims/#{name}"),
          Path.expand("~/.mise/shims/#{name}"),
          Path.expand("~/.local/bin/#{name}")
        ]

        Enum.find(common_paths, &File.exists?/1) || "/usr/local/bin/#{name}"

      path ->
        path
    end
  end

  defp find_project_root do
    cwd = File.cwd!()

    # Walk up to find mix.exs with umbrella config
    cwd
    |> Path.split()
    |> Enum.reduce_while(nil, fn _segment, _acc ->
      potential_root =
        cwd
        |> Path.split()
        |> Enum.take_while(&(&1 != "apps"))
        |> Path.join()

      if File.exists?(Path.join(potential_root, "mix.exs")) do
        {:halt, potential_root}
      else
        {:cont, cwd}
      end
    end)
    |> case do
      nil -> cwd
      root -> root
    end
  end

  defp build_path do
    # Include common paths for Elixir/Erlang tools
    base_paths = [
      "/usr/local/bin",
      "/opt/homebrew/bin",
      "/usr/bin",
      "/bin",
      "/usr/sbin",
      "/sbin"
    ]

    # Add asdf/mise shims if they exist
    home = System.user_home!()

    extra_paths =
      [
        Path.join(home, ".asdf/shims"),
        Path.join(home, ".mise/shims"),
        Path.join(home, ".local/bin")
      ]
      |> Enum.filter(&File.dir?/1)

    (extra_paths ++ base_paths)
    |> Enum.join(":")
  end

  defp normalize_env(env_list) when is_list(env_list) do
    Enum.map(env_list, fn
      {key, value} when is_atom(key) -> {to_string(key), to_string(value)}
      {key, value} -> {to_string(key), to_string(value)}
    end)
  end

  defp get_template_path(relative_path) do
    # Try multiple locations for the template
    app_dir = Application.app_dir(:prismatic_mcp, relative_path)

    if File.exists?(app_dir) do
      app_dir
    else
      # Fallback to source directory during development
      Path.join([File.cwd!(), "apps/prismatic_mcp", relative_path])
    end
  end
end
