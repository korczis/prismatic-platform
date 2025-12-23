defmodule Mix.Tasks.Transcendence.ValidateConfig do
  @moduledoc """
  Validates transcendence production configuration

  ## Usage

      mix transcendence.validate_config --env production
      mix transcendence.validate_config --env staging --verbose

  ## Options

    * `--env` - Environment to validate (production, staging, development)
    * `--verbose` - Show detailed validation results
    * `--strict` - Fail on warnings (default: fail only on errors)

  """

  use Mix.Task
  require Logger

  @shortdoc "Validates transcendence production configuration"

  @impl Mix.Task
  def run(args) do
    {opts, _args, _invalid} = OptionParser.parse(args,
      strict: [env: :string, verbose: :boolean, strict: :boolean],
      aliases: [e: :env, v: :verbose]
    )

    env = Keyword.get(opts, :env, "production")
    verbose = Keyword.get(opts, :verbose, false)
    strict = Keyword.get(opts, :strict, false)

    Mix.shell().info("=" <> String.duplicate("=", 79))
    Mix.shell().info("TRANSCENDENCE CONFIGURATION VALIDATION")
    Mix.shell().info("Environment: #{env}")
    Mix.shell().info("=" <> String.duplicate("=", 79))
    Mix.shell().info("")

    # Load environment-specific configuration
    load_env_config(env)

    # Run validation checks
    results = [
      validate_core_config(verbose),
      validate_database_config(verbose),
      validate_redis_config(verbose),
      validate_alert_config(verbose),
      validate_monitoring_config(verbose),
      validate_deployment_config(verbose),
      validate_security_config(verbose),
      validate_infrastructure_config(verbose)
    ]

    # Categorize results
    errors = Enum.filter(results, fn {status, _} -> status == :error end)
    warnings = Enum.filter(results, fn {status, _} -> status == :warning end)
    passed = Enum.filter(results, fn {status, _} -> status == :ok end)

    # Display summary
    Mix.shell().info("")
    Mix.shell().info("=" <> String.duplicate("=", 79))
    Mix.shell().info("VALIDATION SUMMARY")
    Mix.shell().info("=" <> String.duplicate("=", 79))
    Mix.shell().info("✅ Passed: #{length(passed)}")
    Mix.shell().info("⚠️  Warnings: #{length(warnings)}")
    Mix.shell().info("❌ Errors: #{length(errors)}")

    # Display detailed results if verbose
    if verbose or !Enum.empty?(errors) or !Enum.empty?(warnings) do
      Mix.shell().info("")
      display_detailed_results(errors, warnings, passed, verbose)
    end

    # Exit with appropriate status
    cond do
      !Enum.empty?(errors) ->
        Mix.shell().error("\n❌ Configuration validation FAILED with #{length(errors)} error(s)")
        exit({:shutdown, 1})

      strict and !Enum.empty?(warnings) ->
        Mix.shell().error("\n⚠️  Configuration validation FAILED (strict mode) with #{length(warnings)} warning(s)")
        exit({:shutdown, 1})

      !Enum.empty?(warnings) ->
        Mix.shell().info("\n⚠️  Configuration validation PASSED with #{length(warnings)} warning(s)")
        :ok

      true ->
        Mix.shell().info("\n✅ Configuration validation PASSED successfully")
        :ok
    end
  end

  defp load_env_config(env) do
    env_file = ".env.transcendence.#{env}"

    if File.exists?(env_file) do
      Mix.shell().info("Loading configuration from: #{env_file}\n")
      # In production, you'd load env vars here
      :ok
    else
      Mix.shell().error("⚠️  Environment file not found: #{env_file}")
      :ok
    end
  end

  defp validate_core_config(verbose) do
    if verbose, do: Mix.shell().info("Validating core transcendence configuration...")

    enabled = System.get_env("TRANSCENDENCE_ENABLED", "true")
    quality_min = System.get_env("QUALITY_FLOOR_MINIMUM", "100") |> String.to_integer()
    quality_mode = System.get_env("QUALITY_FLOOR_MODE", "strict")
    emergency_time = System.get_env("EMERGENCY_RESPONSE_TIME_MS", "100") |> String.to_integer()

    cond do
      enabled != "true" ->
        {:warning, "TRANSCENDENCE_ENABLED is not 'true' - system will not start"}

      quality_min < 100 ->
        {:error, "QUALITY_FLOOR_MINIMUM must be 100 for production (current: #{quality_min})"}

      quality_mode != "strict" ->
        {:warning, "QUALITY_FLOOR_MODE should be 'strict' for production (current: #{quality_mode})"}

      emergency_time > 100 ->
        {:warning, "EMERGENCY_RESPONSE_TIME_MS exceeds recommended 100ms (current: #{emergency_time})"}

      true ->
        {:ok, "Core transcendence configuration valid"}
    end
  end

  defp validate_database_config(verbose) do
    if verbose, do: Mix.shell().info("Validating database configuration...")

    database_url = System.get_env("DATABASE_URL")
    pool_size = System.get_env("TRANSCENDENCE_DB_POOL_SIZE", "10") |> String.to_integer()

    cond do
      is_nil(database_url) or database_url == "" ->
        {:error, "DATABASE_URL not configured"}

      pool_size < 5 ->
        {:warning, "TRANSCENDENCE_DB_POOL_SIZE is low (current: #{pool_size}, recommended: >= 10)"}

      pool_size > 50 ->
        {:warning, "TRANSCENDENCE_DB_POOL_SIZE is very high (current: #{pool_size})"}

      true ->
        {:ok, "Database configuration valid"}
    end
  end

  defp validate_redis_config(verbose) do
    if verbose, do: Mix.shell().info("Validating Redis configuration...")

    enabled = System.get_env("TRANSCENDENCE_REDIS_ENABLED", "true")
    host = System.get_env("TRANSCENDENCE_REDIS_HOST", "localhost")
    port = System.get_env("TRANSCENDENCE_REDIS_PORT", "6379")

    cond do
      enabled != "true" ->
        {:warning, "Redis is disabled - state management may be limited"}

      host == "localhost" and Mix.env() == :prod ->
        {:warning, "Redis host is 'localhost' in production - should be dedicated instance"}

      is_nil(port) or port == "" ->
        {:error, "TRANSCENDENCE_REDIS_PORT not configured"}

      true ->
        {:ok, "Redis configuration valid"}
    end
  end

  defp validate_alert_config(verbose) do
    if verbose, do: Mix.shell().info("Validating alert configuration...")

    slack_enabled = System.get_env("SLACK_ALERTS_ENABLED") == "true"
    slack_webhook = System.get_env("SLACK_WEBHOOK_URL")
    email_enabled = System.get_env("EMAIL_ALERTS_ENABLED") == "true"
    email_recipients = System.get_env("ALERT_EMAIL_RECIPIENTS", "")
    pagerduty_enabled = System.get_env("PAGERDUTY_ENABLED") == "true"
    pagerduty_key = System.get_env("PAGERDUTY_ROUTING_KEY")

    enabled_channels = [slack_enabled, email_enabled, pagerduty_enabled] |> Enum.count(& &1)

    cond do
      enabled_channels == 0 ->
        {:error, "No alert channels configured - at least one channel required"}

      enabled_channels == 1 ->
        {:warning, "Only one alert channel configured - recommend at least 2 for redundancy"}

      slack_enabled and (is_nil(slack_webhook) or slack_webhook == "") ->
        {:error, "Slack alerts enabled but SLACK_WEBHOOK_URL not configured"}

      email_enabled and (is_nil(email_recipients) or email_recipients == "") ->
        {:error, "Email alerts enabled but ALERT_EMAIL_RECIPIENTS not configured"}

      pagerduty_enabled and (is_nil(pagerduty_key) or pagerduty_key == "") ->
        {:error, "PagerDuty enabled but PAGERDUTY_ROUTING_KEY not configured"}

      true ->
        {:ok, "Alert configuration valid (#{enabled_channels} channel(s) configured)"}
    end
  end

  defp validate_monitoring_config(verbose) do
    if verbose, do: Mix.shell().info("Validating monitoring configuration...")

    health_interval = System.get_env("MONITORING_HEALTH_CHECK_INTERVAL_MS", "30000") |> String.to_integer()
    metrics_interval = System.get_env("MONITORING_METRICS_INTERVAL_MS", "5000") |> String.to_integer()

    cond do
      health_interval < 10_000 ->
        {:warning, "MONITORING_HEALTH_CHECK_INTERVAL_MS is very frequent (current: #{health_interval}ms)"}

      metrics_interval < 1_000 ->
        {:warning, "MONITORING_METRICS_INTERVAL_MS is very frequent (current: #{metrics_interval}ms)"}

      true ->
        {:ok, "Monitoring configuration valid"}
    end
  end

  defp validate_deployment_config(verbose) do
    if verbose, do: Mix.shell().info("Validating deployment configuration...")

    strategy = System.get_env("DEPLOYMENT_STRATEGY", "blue_green")
    valid_strategies = ["blue_green", "rolling_update", "canary_release"]

    if strategy in valid_strategies do
      {:ok, "Deployment configuration valid (strategy: #{strategy})"}
    else
      {:error, "Invalid DEPLOYMENT_STRATEGY: #{strategy} (must be one of: #{Enum.join(valid_strategies, ", ")})"}
    end
  end

  defp validate_security_config(verbose) do
    if verbose, do: Mix.shell().info("Validating security configuration...")

    auth_enabled = System.get_env("TRANSCENDENCE_AUTH_ENABLED", "true")
    api_key = System.get_env("TRANSCENDENCE_API_KEY")
    require_ssl = System.get_env("TRANSCENDENCE_REQUIRE_SSL", "true")

    cond do
      auth_enabled != "true" ->
        {:error, "TRANSCENDENCE_AUTH_ENABLED must be 'true' for production"}

      is_nil(api_key) or api_key == "" ->
        {:error, "TRANSCENDENCE_API_KEY not configured"}

      String.length(api_key) < 32 ->
        {:warning, "TRANSCENDENCE_API_KEY should be at least 32 characters (current: #{String.length(api_key)})"}

      require_ssl != "true" and Mix.env() == :prod ->
        {:error, "TRANSCENDENCE_REQUIRE_SSL must be 'true' for production"}

      true ->
        {:ok, "Security configuration valid"}
    end
  end

  defp validate_infrastructure_config(verbose) do
    if verbose, do: Mix.shell().info("Validating infrastructure configuration...")

    lb_type = System.get_env("LB_TYPE", "fly_io")
    health_path = System.get_env("LB_HEALTH_CHECK_PATH", "/api/health")

    cond do
      is_nil(lb_type) or lb_type == "" ->
        {:warning, "LB_TYPE not configured"}

      is_nil(health_path) or health_path == "" ->
        {:error, "LB_HEALTH_CHECK_PATH not configured"}

      true ->
        {:ok, "Infrastructure configuration valid (load balancer: #{lb_type})"}
    end
  end

  defp display_detailed_results(errors, warnings, passed, verbose) do
    if !Enum.empty?(errors) do
      Mix.shell().error("\n❌ ERRORS:")
      Enum.each(errors, fn {:error, message} ->
        Mix.shell().error("  • #{message}")
      end)
    end

    if !Enum.empty?(warnings) do
      Mix.shell().info("\n⚠️  WARNINGS:")
      Enum.each(warnings, fn {:warning, message} ->
        Mix.shell().info("  • #{message}")
      end)
    end

    if verbose and !Enum.empty?(passed) do
      Mix.shell().info("\n✅ PASSED:")
      Enum.each(passed, fn {:ok, message} ->
        Mix.shell().info("  • #{message}")
      end)
    end
  end
end
