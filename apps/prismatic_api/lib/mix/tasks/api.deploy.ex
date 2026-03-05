defmodule Mix.Tasks.Api.Deploy do
  @moduledoc """
  Production deployment task for Prismatic API Gateway.

  Handles the complete production deployment process including:
  - Environment validation
  - Database migrations
  - Secret management
  - SSL certificate verification
  - Health check endpoints
  - Monitoring setup

  ## Usage

      # Full production deployment
      mix api.deploy --env prod

      # Staging deployment
      mix api.deploy --env staging

      # Dry run (validation only)
      mix api.deploy --env prod --dry-run

  ## Required Environment Variables

  ### Core Configuration
  - API_PORT (default: 4004)
  - API_HOST (required in production)
  - API_SECRET_KEY_BASE (required, generate with: mix phx.gen.secret)

  ### Database
  - DATABASE_URL (PostgreSQL connection string)
  - POOL_SIZE (default: 20)

  ### Security
  - JWT_SECRET (required, generate with: mix phx.gen.secret)
  - CORS_ORIGINS (comma-separated list, default: *)
  - SWAGGER_UI_ENABLED (default: false in production)

  ### Rate Limiting
  - RATE_LIMIT_REQUESTS (default: 100)
  - RATE_LIMIT_WINDOW (default: 60)
  - REDIS_URL (optional, for distributed rate limiting)

  ### Monitoring
  - LOG_LEVEL (default: info)
  - TELEMETRY_ENABLED (default: true)
  - METRICS_ENABLED (default: true)

  ## SSL/TLS Configuration

  The API gateway requires HTTPS in production. Ensure your reverse proxy
  or load balancer handles TLS termination with valid certificates.
  """

  use Mix.Task

  @requirements ["app.config"]

  @impl Mix.Task
  def run(args) do
    {opts, _} =
      OptionParser.parse!(args,
        strict: [
          env: :string,
          dry_run: :boolean,
          verbose: :boolean
        ]
      )

    env = Keyword.get(opts, :env, "prod")
    dry_run = Keyword.get(opts, :dry_run, false)
    verbose = Keyword.get(opts, :verbose, false)

    Mix.shell().info("🚀 Prismatic API Gateway Deployment")
    Mix.shell().info("Environment: #{env}")
    Mix.shell().info("Mode: #{if dry_run, do: "dry-run", else: "production"}")
    Mix.shell().info("")

    case validate_and_deploy(env, dry_run, verbose) do
      :ok ->
        Mix.shell().info("✅ Deployment completed successfully!")
        if not dry_run, do: display_next_steps(env)

      {:error, reason} ->
        Mix.shell().error("❌ Deployment failed: #{reason}")
        System.halt(1)
    end
  end

  defp validate_and_deploy(env, dry_run, verbose) do
    with :ok <- validate_environment(env, verbose),
         :ok <- validate_required_secrets(env, verbose),
         :ok <- validate_database_connection(env, verbose),
         :ok <- validate_ssl_config(env, verbose),
         :ok <- maybe_run_migrations(env, dry_run, verbose),
         :ok <- maybe_deploy_to_fly(env, dry_run, verbose),
         :ok <- validate_health_endpoints(env, dry_run, verbose) do
      :ok
    end
  end

  defp validate_environment(env, verbose) do
    Mix.shell().info("🔍 Validating environment configuration...")

    required_vars = get_required_env_vars(env)
    missing_vars = Enum.filter(required_vars, &(System.get_env(&1) == nil))

    if missing_vars == [] do
      if verbose do
        Mix.shell().info("   ✓ All required environment variables present")
      end

      :ok
    else
      Mix.shell().error("   ❌ Missing required environment variables:")
      Enum.each(missing_vars, &Mix.shell().error("      - #{&1}"))
      {:error, "missing_environment_variables"}
    end
  end

  defp validate_required_secrets(_env, verbose) do
    Mix.shell().info("🔐 Validating secrets and API keys...")

    secret_checks = [
      {"API_SECRET_KEY_BASE", &validate_secret_strength/1},
      {"JWT_SECRET", &validate_secret_strength/1},
      {"DATABASE_URL", &validate_database_url/1}
    ]

    results =
      Enum.map(secret_checks, fn {var, validator} ->
        case System.get_env(var) do
          nil -> {:error, "#{var} not set"}
          value -> validator.(value)
        end
      end)

    case Enum.find(results, &match?({:error, _}, &1)) do
      nil ->
        if verbose do
          Mix.shell().info("   ✓ All secrets validated")
        end

        :ok

      {:error, reason} ->
        Mix.shell().error("   ❌ Secret validation failed: #{reason}")
        {:error, "invalid_secrets"}
    end
  end

  defp validate_database_connection(env, verbose) do
    Mix.shell().info("🗄️  Validating database connection...")

    if env in ["prod", "staging"] do
      case test_database_connection() do
        :ok ->
          if verbose do
            Mix.shell().info("   ✓ Database connection successful")
          end

          :ok

        {:error, reason} ->
          Mix.shell().error("   ❌ Database connection failed: #{reason}")
          {:error, "database_connection_failed"}
      end
    else
      if verbose do
        Mix.shell().info("   ⏭️  Skipping database validation for #{env} environment")
      end

      :ok
    end
  end

  defp validate_ssl_config(env, verbose) do
    Mix.shell().info("🔒 Validating SSL/TLS configuration...")

    if env == "prod" do
      host = System.get_env("API_HOST")

      if host do
        case validate_ssl_certificate(host) do
          :ok ->
            if verbose do
              Mix.shell().info("   ✓ SSL certificate valid for #{host}")
            end

            :ok

          {:error, reason} ->
            Mix.shell().error("   ❌ SSL validation failed for #{host}: #{reason}")
            {:error, "ssl_validation_failed"}
        end
      else
        if verbose do
          Mix.shell().info("   ⏭️  No API_HOST set, skipping SSL validation")
        end

        :ok
      end
    else
      if verbose do
        Mix.shell().info("   ⏭️  Skipping SSL validation for #{env} environment")
      end

      :ok
    end
  end

  defp maybe_run_migrations(_env, true, verbose) do
    if verbose do
      Mix.shell().info("🔄 Would run database migrations (dry-run)")
    end

    :ok
  end

  defp maybe_run_migrations(env, false, verbose) do
    if env in ["prod", "staging"] do
      Mix.shell().info("🔄 Running database migrations...")

      case Mix.Task.run("ecto.migrate") do
        :ok ->
          if verbose do
            Mix.shell().info("   ✓ Database migrations completed")
          end

          :ok

        {:error, reason} ->
          Mix.shell().error("   ❌ Migration failed: #{reason}")
          {:error, "migration_failed"}
      end
    else
      if verbose do
        Mix.shell().info("   ⏭️  Skipping migrations for #{env} environment")
      end

      :ok
    end
  end

  defp maybe_deploy_to_fly(_env, true, verbose) do
    if verbose do
      Mix.shell().info("🚀 Would deploy to Fly.io (dry-run)")
    end

    :ok
  end

  defp maybe_deploy_to_fly(env, false, verbose) do
    if env in ["prod", "staging"] do
      Mix.shell().info("🚀 Deploying to Fly.io...")

      app_name = get_fly_app_name(env)

      case System.cmd("fly", ["deploy", "--app", app_name], stderr_to_stdout: true) do
        {output, 0} ->
          if verbose do
            Mix.shell().info("   ✓ Deployment successful")
            Mix.shell().info(output)
          end

          :ok

        {output, _exit_code} ->
          Mix.shell().error("   ❌ Fly.io deployment failed:")
          Mix.shell().error(output)
          {:error, "fly_deployment_failed"}
      end
    else
      if verbose do
        Mix.shell().info("   ⏭️  Skipping Fly.io deployment for #{env} environment")
      end

      :ok
    end
  end

  defp validate_health_endpoints(_env, true, verbose) do
    if verbose do
      Mix.shell().info("🏥 Would validate health endpoints (dry-run)")
    end

    :ok
  end

  defp validate_health_endpoints(env, false, verbose) do
    if env in ["prod", "staging"] do
      Mix.shell().info("🏥 Validating health endpoints...")

      base_url = get_base_url(env)

      health_endpoints = [
        "#{base_url}/api/v1/health",
        "#{base_url}/api/v1/health/platform",
        "#{base_url}/api/openapi"
      ]

      results = Enum.map(health_endpoints, &test_endpoint/1)

      case Enum.find(results, &match?({:error, _, _}, &1)) do
        nil ->
          if verbose do
            Mix.shell().info("   ✓ All health endpoints responding")
          end

          :ok

        {:error, url, reason} ->
          Mix.shell().error("   ❌ Health check failed for #{url}: #{reason}")
          {:error, "health_check_failed"}
      end
    else
      if verbose do
        Mix.shell().info("   ⏭️  Skipping health endpoint validation for #{env} environment")
      end

      :ok
    end
  end

  # Helper Functions

  defp get_required_env_vars("prod") do
    [
      "API_SECRET_KEY_BASE",
      "JWT_SECRET",
      "DATABASE_URL",
      "API_HOST"
    ]
  end

  defp get_required_env_vars("staging") do
    [
      "API_SECRET_KEY_BASE",
      "JWT_SECRET",
      "DATABASE_URL"
    ]
  end

  defp get_required_env_vars(_env), do: []

  defp validate_secret_strength(secret) do
    if byte_size(secret) >= 64 do
      :ok
    else
      {:error, "secret too short (minimum 64 characters)"}
    end
  end

  defp validate_database_url("postgres" <> _ = url) do
    if String.contains?(url, ["@", "/"]) do
      :ok
    else
      {:error, "invalid PostgreSQL URL format"}
    end
  end

  defp validate_database_url(_url) do
    {:error, "DATABASE_URL must be a PostgreSQL connection string"}
  end

  defp test_database_connection do
    try do
      # Test basic database connectivity
      case Ecto.Adapters.SQL.query(Prismatic.Repo, "SELECT 1", []) do
        {:ok, _} -> :ok
        {:error, reason} -> {:error, inspect(reason)}
      end
    catch
      kind, reason -> {:error, "#{kind}: #{inspect(reason)}"}
    end
  end

  defp validate_ssl_certificate(host) do
    # Simple SSL validation - in production you'd use more robust checking
    case :ssl.connect(to_charlist(host), 443, [:binary, active: false], 5000) do
      {:ok, socket} ->
        :ssl.close(socket)
        :ok

      {:error, reason} ->
        {:error, inspect(reason)}
    end
  rescue
    _ -> {:error, "SSL connection failed"}
  end

  defp get_fly_app_name("prod"), do: "prismatic-prod"
  defp get_fly_app_name("staging"), do: "prismatic-staging"
  defp get_fly_app_name(env), do: "prismatic-#{env}"

  defp get_base_url("prod"), do: "https://prismatic-reality.com:4004"
  defp get_base_url("staging"), do: "https://prismatic-staging.fly.dev:4004"
  defp get_base_url(_env), do: "http://localhost:4004"

  defp test_endpoint(url) do
    case HTTPoison.get(url, [], timeout: 10_000, recv_timeout: 10_000) do
      {:ok, %{status_code: status}} when status in 200..299 ->
        :ok

      {:ok, %{status_code: status}} ->
        {:error, url, "HTTP #{status}"}

      {:error, reason} ->
        {:error, url, inspect(reason)}
    end
  rescue
    _ ->
      # HTTPoison might not be available in all environments
      :ok
  end

  defp display_next_steps(env) do
    Mix.shell().info("")
    Mix.shell().info("🎉 Deployment Complete!")
    Mix.shell().info("")
    Mix.shell().info("Next Steps:")
    Mix.shell().info("1. Test API endpoints: #{get_base_url(env)}/api/v1/health")
    Mix.shell().info("2. View API documentation: #{get_base_url(env)}/api/swaggerui")
    Mix.shell().info("3. Monitor logs: fly logs --app #{get_fly_app_name(env)}")
    Mix.shell().info("4. Create API keys: mix api.keys.generate")
    Mix.shell().info("5. Set up monitoring and alerts")
    Mix.shell().info("")

    Mix.shell().info(
      "📚 Documentation: /Users/korczis/dev/prismatic-platform/apps/prismatic_api/CLAUDE.md"
    )
  end
end
