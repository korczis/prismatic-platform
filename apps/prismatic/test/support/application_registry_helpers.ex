defmodule PrismaticTest.ApplicationRegistryHelpers do
  @moduledoc """
  Test helpers for ApplicationRegistry testing.

  Provides utilities for:
  - Creating test applications
  - Setting up registry state
  - Waiting for async operations
  - Asserting on health states
  - Performance benchmarking
  """

  import ExUnit.Assertions

  alias Prismatic.{ApplicationRegistry, HealthMonitor}

  @doc """
  Creates test application configuration map.

  ## Options

  - `:name` - Application name (atom)
  - `:version` - Version string (default: "1.0.0")
  - `:health_status` - Health status to return (default: :healthy)
  - `:dependencies` - List of dependency atoms
  - `:category` - Application category
  - `:metadata` - Runtime metadata map

  ## Examples

      config = create_test_app_config(
        name: :my_test_app,
        health_status: :healthy,
        dependencies: [:database]
      )
  """
  def create_test_app_config(opts \\ []) do
    %{
      name: Keyword.get(opts, :name, :test_app),
      version: Keyword.get(opts, :version, "1.0.0"),
      description: Keyword.get(opts, :description, "Test application"),
      category: Keyword.get(opts, :category, :test),
      dependencies: Keyword.get(opts, :dependencies, []),
      tags: Keyword.get(opts, :tags, ["test"]),
      health_status: Keyword.get(opts, :health_status, :healthy),
      metadata: Keyword.get(opts, :metadata, %{}),
      telemetry_events: Keyword.get(opts, :telemetry_events, [])
    }
  end

  @doc """
  Simple wrapper to register application modules.

  ## Example

      register_test_apps([MyApp1, MyApp2])
  """
  def register_test_apps(app_modules) when is_list(app_modules) do
    Enum.map(app_modules, fn app_module ->
      :ok = ApplicationRegistry.register(app_module)
      metadata = app_module.registration_metadata()
      {metadata.name, app_module}
    end)
  end

  @doc """
  Waits for health check to complete with timeout.

  ## Example

      wait_for_health_check(timeout: 500)
  """
  def wait_for_health_check(opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 1000)

    receive do
      {:health_check_complete, summary} -> {:ok, summary}
    after
      timeout -> {:error, :timeout}
    end
  end

  @doc """
  Waits for application health to reach specific status.

  ## Example

      wait_for_health_status(:my_app, :healthy, timeout: 2000)
  """
  def wait_for_health_status(app_name, expected_status, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 2000)
    check_interval = Keyword.get(opts, :check_interval, 50)

    deadline = System.monotonic_time(:millisecond) + timeout

    wait_for_status_loop(app_name, expected_status, deadline, check_interval)
  end

  defp wait_for_status_loop(app_name, expected_status, deadline, check_interval) do
    case ApplicationRegistry.get_application(app_name) do
      {:ok, app_data} ->
        if app_data.health_status.status == expected_status do
          {:ok, app_data}
        else
          if System.monotonic_time(:millisecond) < deadline do
            receive do
              {:cancel_operation} -> {:error, :operation_cancelled}
            after
              check_interval -> :ok
            end

            wait_for_status_loop(app_name, expected_status, deadline, check_interval)
          else
            {:error, :timeout, app_data.health_status.status}
          end
        end

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @doc """
  Waits for PubSub message matching pattern.

  ## Example

      wait_for_message({:application_registered, :my_app, _}, timeout: 500)
  """
  def wait_for_message(pattern, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 1000)

    receive do
      message ->
        if match_pattern?(message, pattern) do
          {:ok, message}
        else
          wait_for_message(pattern, opts)
        end
    after
      timeout -> {:error, :timeout}
    end
  end

  defp match_pattern?(value, pattern) do
    case pattern do
      {tag, app, _} when is_atom(tag) and is_atom(app) ->
        match?({^tag, ^app, _}, value)

      pattern ->
        value == pattern
    end
  end

  @doc """
  Asserts that an application is registered and has expected state.

  ## Example

      assert_application_registered(:my_app,
        version: "1.0.0",
        health_status: :healthy
      )
  """
  def assert_application_registered(app_name, opts \\ []) do
    assert ApplicationRegistry.registered?(app_name),
           "Expected #{app_name} to be registered"

    {:ok, app_data} = ApplicationRegistry.get_application(app_name)

    if version = Keyword.get(opts, :version) do
      assert app_data.metadata.version == version,
             "Expected version #{version}, got #{app_data.metadata.version}"
    end

    if health_status = Keyword.get(opts, :health_status) do
      assert app_data.health_status.status == health_status,
             "Expected health #{health_status}, got #{app_data.health_status.status}"
    end

    if module = Keyword.get(opts, :module) do
      assert app_data.module == module,
             "Expected module #{module}, got #{app_data.module}"
    end

    app_data
  end

  @doc """
  Flushes all messages from the process mailbox.

  Useful for clearing queued PubSub messages between tests.

  ## Example

      flush_mailbox()
  """
  def flush_mailbox do
    receive do
      _ -> flush_mailbox()
    after
      0 -> :ok
    end
  end

  @doc """
  Benchmarks an operation and returns execution time.

  ## Example

      {time_us, result} = benchmark(fn ->
        ApplicationRegistry.get_application(:my_app)
      end)
  """
  def benchmark(fun) do
    :timer.tc(fun)
  end

  @doc """
  Runs multiple health check cycles and waits for completion.

  ## Example

      run_health_checks(5, delay: 100)
  """
  def run_health_checks(count, opts \\ []) do
    delay = Keyword.get(opts, :delay, 0)

    for _ <- 1..count do
      HealthMonitor.trigger_health_check()

      if delay > 0 do
        receive do
          {:cancel_operation} -> {:error, :operation_cancelled}
        after
          delay -> :ok
        end
      end

      case wait_for_health_check(timeout: 1000) do
        {:ok, summary} -> summary
        {:error, :timeout} -> raise "Health check timeout"
      end
    end
  end

  @doc """
  Sets up a complete test environment with multiple applications.

  Returns map with created applications.

  ## Example

      env = setup_test_environment(apps: [MyApp1, MyApp2])
  """
  def setup_test_environment(opts \\ []) do
    apps = Keyword.get(opts, :apps, [])
    start_health_monitor = Keyword.get(opts, :start_health_monitor, true)

    # Register applications
    registered_apps =
      if length(apps) > 0 do
        register_test_apps(apps)
      else
        []
      end

    # Run initial health check if monitor enabled
    if start_health_monitor and length(registered_apps) > 0 do
      HealthMonitor.trigger_health_check()
      wait_for_health_check()
    end

    %{
      applications: Map.new(registered_apps)
    }
  end

  @doc """
  Tears down test environment by unregistering all applications.

  ## Example

      teardown_test_environment(env)
  """
  def teardown_test_environment(env) do
    Enum.each(env.applications, fn {app_name, _module} ->
      ApplicationRegistry.unregister(app_name)
    end)
  end

  @doc """
  Simulates application failure by making health checks fail.

  ## Example

      simulate_app_failure(:my_app, failure_count: 5)
  """
  def simulate_app_failure(app_name, opts \\ []) do
    failure_count = Keyword.get(opts, :failure_count, 3)

    for _ <- 1..failure_count do
      ApplicationRegistry.increment_failure_count(app_name)
    end

    ApplicationRegistry.update_health(app_name, :unhealthy, %{simulated: true})
  end

  @doc """
  Simulates application recovery.

  ## Example

      simulate_app_recovery(:my_app)
  """
  def simulate_app_recovery(app_name) do
    ApplicationRegistry.reset_failure_count(app_name)
    ApplicationRegistry.update_health(app_name, :healthy, %{recovered: true})
  end

  @doc """
  Gets aggregated statistics in a structured format.

  ## Example

      stats = get_detailed_statistics()
      assert stats.healthy_percentage > 0.8
  """
  def get_detailed_statistics do
    {:ok, stats} = ApplicationRegistry.get_statistics()
    {:ok, health_status} = HealthMonitor.get_health_status()
    {:ok, monitor_stats} = HealthMonitor.get_statistics()

    total = stats.total_applications
    healthy_pct = if total > 0, do: stats.healthy / total, else: 0.0

    %{
      registry: stats,
      health: health_status,
      monitor: monitor_stats,
      healthy_percentage: healthy_pct,
      total_applications: total
    }
  end

  @doc """
  Creates a controlled health check function for testing.

  Returns a tuple of {health_check_fn, control_fn} where control_fn
  can be used to change the health status.

  ## Example

      {health_fn, control_fn} = controlled_health_check()

      # Use in test app
      create_test_app(name: :app, health_check: health_fn)

      # Later, change health status
      control_fn.(:unhealthy)
  """
  def controlled_health_check(initial_status \\ :healthy) do
    agent_name = :"health_control_#{:erlang.unique_integer([:positive])}"

    {:ok, _} =
      Agent.start_link(fn -> initial_status end, name: agent_name)

    health_check_fn = fn ->
      status = Agent.get(agent_name, & &1)

      case status do
        :healthy -> {:ok, %{status: :healthy}}
        :degraded -> {:ok, %{status: :degraded}}
        :unhealthy -> {:error, "Unhealthy"}
        {:error, reason} -> {:error, reason}
      end
    end

    control_fn = fn new_status ->
      Agent.update(agent_name, fn _ -> new_status end)
    end

    {health_check_fn, control_fn}
  end

  @doc """
  Asserts that telemetry event was emitted.

  ## Example

      assert_telemetry_event(
        [:prismatic, :application_registry, :registered],
        %{app: :my_app}
      )
  """
  def assert_telemetry_event(event_name, expected_metadata \\ %{}, timeout \\ 1000) do
    receive do
      {:telemetry_event, ^event_name, _measurements, metadata} ->
        Enum.each(expected_metadata, fn {key, expected_value} ->
          assert Map.get(metadata, key) == expected_value,
                 "Expected #{key} = #{inspect(expected_value)}, got #{inspect(Map.get(metadata, key))}"
        end)

        :ok
    after
      timeout ->
        raise "Expected telemetry event #{inspect(event_name)} not received within #{timeout}ms"
    end
  end

  @doc """
  Subscribes to both application registry and health monitor events.

  ## Example

      subscribe_all_events()
  """
  def subscribe_all_events do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "application_registry")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "health_monitor")
    :ok
  end

  @doc """
  Unsubscribes from all events.

  ## Example

      unsubscribe_all_events()
  """
  def unsubscribe_all_events do
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "application_registry")
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "health_monitor")
    :ok
  end
end
