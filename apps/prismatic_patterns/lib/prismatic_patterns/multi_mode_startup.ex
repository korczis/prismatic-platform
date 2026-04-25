# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPatterns.MultiModeStartup do
  @moduledoc """
  Multi-Mode Startup Pattern - Environment-aware application startup.

  Provides different supervision tree configurations based on runtime mode.
  Observed in PrismaticWeb.Application with 4 runtime modes.

  ## Supported Modes

  - `:full` - All services and features enabled
  - `:minimal` - Only core services, no optional features
  - `:ui_preview` - UI components only, no background services
  - `:hawkeye_mode` - Security monitoring focused
  - `:test` - Test-specific configuration
  - `:development` - Development with debugging enabled

  ## Usage

  ```elixir
  defmodule MyApp.Application do
    use Application

    def start(_type, _args) do
      mode = get_startup_mode()
      children = PrismaticPatterns.MultiModeStartup.children_for_mode(mode)

      opts = [strategy: :one_for_one, name: MyApp.Supervisor]
      Supervisor.start_link(children, opts)
    end

    defp get_startup_mode do
      Application.get_env(:my_app, :startup_mode, :full)
    end
  end
  ```

  ## Configuration

  ```elixir
  # config/config.exs
  config :my_app, :startup_mode, :full

  # config/test.exs
  config :my_app, :startup_mode, :minimal
  ```
  """

  require Logger

  @type startup_mode ::
          :full | :minimal | :ui_preview | :hawkeye_mode | :test | :development | atom()

  @type child_spec :: Supervisor.child_spec() | module() | {module(), term()}

  @doc """
  Returns children list for the specified startup mode.
  """
  @spec children_for_mode(startup_mode()) :: [child_spec()]
  def children_for_mode(mode) when is_atom(mode) do
    Logger.info("Starting application in #{mode} mode")

    base_children = base_children()

    case mode do
      :full -> base_children ++ full_mode_children()
      :minimal -> base_children ++ minimal_mode_children()
      :ui_preview -> base_children ++ ui_preview_children()
      :hawkeye_mode -> base_children ++ hawkeye_mode_children()
      :test -> base_children ++ test_mode_children()
      :development -> base_children ++ development_mode_children()
      custom_mode -> base_children ++ custom_mode_children(custom_mode)
    end
  end

  @doc """
  Returns children for a specific mode with custom configuration.
  """
  @spec children_for_mode(startup_mode(), keyword()) :: [child_spec()]
  def children_for_mode(mode, opts) when is_atom(mode) and is_list(opts) do
    base_children = Keyword.get(opts, :base_children, base_children())
    additional_children = Keyword.get(opts, :additional_children, [])

    mode_children = mode_specific_children(mode, opts)

    base_children ++ mode_children ++ additional_children
  end

  @doc """
  Validates that all required services for a mode are available.
  """
  @spec validate_mode_requirements(startup_mode()) :: :ok | {:error, [atom()]}
  def validate_mode_requirements(mode) do
    required_modules = required_modules_for_mode(mode)
    missing_modules = Enum.filter(required_modules, &(not Code.ensure_loaded?(&1)))

    case missing_modules do
      [] -> :ok
      missing -> {:error, missing}
    end
  end

  @doc """
  Dynamically adds children to supervision tree based on runtime conditions.
  """
  @spec conditional_children(startup_mode(), keyword()) :: [child_spec()]
  def conditional_children(mode, conditions) do
    children_for_mode(mode)
    |> Enum.filter(&should_start_child?(&1, conditions))
  end

  # Base children - always started regardless of mode
  defp base_children do
    [
      # Core infrastructure
      {Task.Supervisor, name: :pattern_task_supervisor},
      # Telemetry
      {:telemetry_poller,
       measurements: [{__MODULE__, :dispatch_metrics, []}], period: 10_000, name: :pattern_poller}
    ]
  end

  # Mode-specific children implementations

  defp full_mode_children do
    [
      # Background services
      background_worker_supervisor(),
      # External integrations
      external_service_supervisor(),
      # Monitoring and telemetry
      monitoring_supervisor(),
      # Cache layers
      cache_supervisor()
    ]
  end

  defp minimal_mode_children do
    [
      # Only essential services
      essential_service_supervisor()
    ]
  end

  defp ui_preview_children do
    [
      # UI-related services only
      ui_service_supervisor(),
      # Asset management
      asset_manager()
    ]
  end

  defp hawkeye_mode_children do
    [
      # Security monitoring
      security_monitor_supervisor(),
      # Threat detection
      threat_detection_supervisor(),
      # Compliance monitoring
      compliance_supervisor()
    ]
  end

  defp test_mode_children do
    [
      # Test-specific services
      test_helper_supervisor(),
      # Mock services
      mock_service_supervisor()
    ]
  end

  defp development_mode_children do
    [
      # Development tools
      dev_tools_supervisor(),
      # Hot reload support
      reload_supervisor(),
      # Debug services
      debug_supervisor()
    ]
  end

  defp custom_mode_children(mode) do
    Logger.warning("Unknown startup mode: #{mode}, using minimal configuration")
    minimal_mode_children()
  end

  defp mode_specific_children(mode, opts) do
    case mode do
      :full -> Keyword.get(opts, :full_children, full_mode_children())
      :minimal -> Keyword.get(opts, :minimal_children, minimal_mode_children())
      :ui_preview -> Keyword.get(opts, :ui_children, ui_preview_children())
      :hawkeye_mode -> Keyword.get(opts, :hawkeye_children, hawkeye_mode_children())
      :test -> Keyword.get(opts, :test_children, test_mode_children())
      :development -> Keyword.get(opts, :dev_children, development_mode_children())
      _ -> []
    end
  end

  defp required_modules_for_mode(:full) do
    [Task.Supervisor, :telemetry_poller]
  end

  defp required_modules_for_mode(:minimal) do
    [Task.Supervisor]
  end

  defp required_modules_for_mode(_mode) do
    [Task.Supervisor]
  end

  defp should_start_child?({module, _opts}, conditions) when is_atom(module) do
    should_start_child?(module, conditions)
  end

  defp should_start_child?(module, conditions) when is_atom(module) do
    required_env = Keyword.get(conditions, :required_env, [])
    forbidden_env = Keyword.get(conditions, :forbidden_env, [])

    env_allowed =
      Enum.all?(required_env, fn var -> System.get_env(var) != nil end) and
        Enum.all?(forbidden_env, fn var -> System.get_env(var) == nil end)

    module_available = Code.ensure_loaded?(module)

    env_allowed and module_available
  end

  # Placeholder supervisors - implement based on actual needs

  defp background_worker_supervisor do
    {Task.Supervisor, name: :background_worker_supervisor}
  end

  defp external_service_supervisor do
    {Task.Supervisor, name: :external_service_supervisor}
  end

  defp monitoring_supervisor do
    {Task.Supervisor, name: :monitoring_supervisor}
  end

  defp cache_supervisor do
    {Task.Supervisor, name: :cache_supervisor}
  end

  defp essential_service_supervisor do
    {Task.Supervisor, name: :essential_service_supervisor}
  end

  defp ui_service_supervisor do
    {Task.Supervisor, name: :ui_service_supervisor}
  end

  defp asset_manager do
    {Task.Supervisor, name: :asset_manager}
  end

  defp security_monitor_supervisor do
    {Task.Supervisor, name: :security_monitor_supervisor}
  end

  defp threat_detection_supervisor do
    {Task.Supervisor, name: :threat_detection_supervisor}
  end

  defp compliance_supervisor do
    {Task.Supervisor, name: :compliance_supervisor}
  end

  defp test_helper_supervisor do
    {Task.Supervisor, name: :test_helper_supervisor}
  end

  defp mock_service_supervisor do # REAL:DEMO_OK - demo/simulation data generator
    {Task.Supervisor, name: :mock_service_supervisor}
  end

  defp dev_tools_supervisor do
    {Task.Supervisor, name: :dev_tools_supervisor}
  end

  defp reload_supervisor do
    {Task.Supervisor, name: :reload_supervisor}
  end

  defp debug_supervisor do
    {Task.Supervisor, name: :debug_supervisor}
  end

  # Telemetry dispatch for monitoring
  def dispatch_metrics do
    :telemetry.execute(
      [:prismatic_patterns, :multi_mode_startup, :metrics],
      %{active_children: count_active_children()},
      %{mode: get_current_mode()}
    )
  end

  defp count_active_children do
    case Process.whereis(:pattern_task_supervisor) do
      nil -> 0
      pid -> length(Supervisor.which_children(pid))
    end
  end

  defp get_current_mode do
    Application.get_env(:prismatic_patterns, :startup_mode, :unknown)
  end
end
