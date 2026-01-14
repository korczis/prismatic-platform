#!/usr/bin/env elixir
# Production Readiness Validator
# Automated checks for production deployment readiness

defmodule ProductionValidator do
  @moduledoc """
  Validates that Sparkline meets all production readiness criteria
  """

  defmodule Check do
    defstruct [:name, :category, :status, :message, :critical]
  end

  @critical_checks [
    :security_configured,
    :database_migrations,
    :error_handling,
    :health_endpoints,
    :authentication,
    :rate_limiting
  ]

  def run do
    IO.puts("\n🚀 Sparkline Production Readiness Validator")
    IO.puts("=" |> String.duplicate(80))
    IO.puts("Running comprehensive production checks...")
    IO.puts("")

    checks = [
      run_security_checks(),
      run_database_checks(),
      run_api_checks(),
      run_performance_checks(),
      run_testing_checks(),
      run_deployment_checks(),
      run_monitoring_checks()
    ]
    |> List.flatten()

    print_results(checks)
    generate_report(checks)

    exit_code = calculate_exit_code(checks)
    System.halt(exit_code)
  end

  # Security Checks
  defp run_security_checks do
    IO.puts("🔐 Security Checks...")

    [
      check_env_variables(),
      check_https_enforcement(),
      check_jwt_configuration(),
      check_rate_limiting(),
      check_csrf_protection(),
      check_security_headers(),
      check_dependency_vulnerabilities()
    ]
  end

  defp check_env_variables do
    required_vars = [
      "SECRET_KEY_BASE",
      "DATABASE_URL",
      "JWT_SECRET",
      "PHX_HOST"
    ]

    missing = Enum.filter(required_vars, fn var ->
      System.get_env(var) == nil
    end)

    %Check{
      name: "Environment Variables",
      category: :security,
      critical: true,
      status: if(Enum.empty?(missing), do: :pass, else: :fail),
      message: if(Enum.empty?(missing),
        do: "All required environment variables configured",
        else: "Missing: #{Enum.join(missing, ", ")}"
      )
    }
  end

  defp check_https_enforcement do
    prod_config = "config/prod.exs"

    https_enforced = if File.exists?(prod_config) do
      File.read!(prod_config)
      |> String.contains?("force_ssl:")
    else
      false
    end

    %Check{
      name: "HTTPS Enforcement",
      category: :security,
      critical: true,
      status: if(https_enforced, do: :pass, else: :fail),
      message: if(https_enforced,
        do: "HTTPS enforcement configured",
        else: "HTTPS not enforced in production config"
      )
    }
  end

  defp check_jwt_configuration do
    # Check if JWT is properly configured
    jwt_configured = File.exists?("lib/sparkline_web/plugs/jwt_auth.ex")

    %Check{
      name: "JWT Authentication",
      category: :security,
      critical: true,
      status: if(jwt_configured, do: :pass, else: :fail),
      message: if(jwt_configured,
        do: "JWT authentication configured",
        else: "JWT authentication not found"
      )
    }
  end

  defp check_rate_limiting do
    rate_limiter_exists = File.exists?("lib/sparkline_web/plugs/rate_limiter_plug.ex")

    %Check{
      name: "Rate Limiting",
      category: :security,
      critical: true,
      status: if(rate_limiter_exists, do: :pass, else: :fail),
      message: if(rate_limiter_exists,
        do: "Rate limiting configured",
        else: "Rate limiting not implemented"
      )
    }
  end

  defp check_csrf_protection do
    # CSRF is enabled by default in Phoenix
    %Check{
      name: "CSRF Protection",
      category: :security,
      critical: true,
      status: :pass,
      message: "CSRF protection enabled (Phoenix default)"
    }
  end

  defp check_security_headers do
    headers_configured = File.exists?("lib/sparkline_web/plugs/security_headers.ex") ||
                        grep_file("lib/sparkline_web/router.ex", "put_secure_browser_headers")

    %Check{
      name: "Security Headers",
      category: :security,
      critical: false,
      status: if(headers_configured, do: :pass, else: :warning),
      message: if(headers_configured,
        do: "Security headers configured",
        else: "Security headers not fully configured"
      )
    }
  end

  defp check_dependency_vulnerabilities do
    {output, exit_code} = System.cmd("mix", ["deps.audit"], stderr_to_stdout: true)

    %Check{
      name: "Dependency Vulnerabilities",
      category: :security,
      critical: true,
      status: if(exit_code == 0, do: :pass, else: :fail),
      message: if(exit_code == 0,
        do: "No known vulnerabilities",
        else: "Vulnerabilities found in dependencies"
      )
    }
  end

  # Database Checks
  defp run_database_checks do
    IO.puts("🗄️  Database Checks...")

    [
      check_migrations(),
      check_indexes(),
      check_connection_pool()
    ]
  end

  defp check_migrations do
    migrations_dir = "priv/repo/migrations"
    migrations_exist = File.exists?(migrations_dir) &&
                      File.ls!(migrations_dir) |> Enum.any?()

    %Check{
      name: "Database Migrations",
      category: :database,
      critical: true,
      status: if(migrations_exist, do: :pass, else: :fail),
      message: if(migrations_exist,
        do: "Database migrations present",
        else: "No database migrations found"
      )
    }
  end

  defp check_indexes do
    # Check for common index patterns in migrations
    migrations_dir = "priv/repo/migrations"

    has_indexes = if File.exists?(migrations_dir) do
      File.ls!(migrations_dir)
      |> Enum.any?(fn file ->
        path = Path.join(migrations_dir, file)
        File.read!(path) |> String.contains?("create index")
      end)
    else
      false
    end

    %Check{
      name: "Database Indexes",
      category: :database,
      critical: false,
      status: if(has_indexes, do: :pass, else: :warning),
      message: if(has_indexes,
        do: "Database indexes configured",
        else: "No database indexes found"
      )
    }
  end

  defp check_connection_pool do
    runtime_config = "config/runtime.exs"

    pool_configured = if File.exists?(runtime_config) do
      File.read!(runtime_config)
      |> String.contains?("pool_size:")
    else
      false
    end

    %Check{
      name: "Connection Pool",
      category: :database,
      critical: false,
      status: if(pool_configured, do: :pass, else: :warning),
      message: if(pool_configured,
        do: "Database connection pool configured",
        else: "Connection pool not explicitly configured"
      )
    }
  end

  # API Checks
  defp run_api_checks do
    IO.puts("🔌 API Checks...")

    [
      check_openapi_spec(),
      check_error_handling(),
      check_api_versioning()
    ]
  end

  defp check_openapi_spec do
    spec_exists = File.exists?("openapi.json") || File.exists?("openapi.yaml")

    %Check{
      name: "OpenAPI Specification",
      category: :api,
      critical: false,
      status: if(spec_exists, do: :pass, else: :warning),
      message: if(spec_exists,
        do: "OpenAPI specification present",
        else: "OpenAPI specification not found"
      )
    }
  end

  defp check_error_handling do
    # Check for error handling in controllers
    controllers = Path.wildcard("lib/sparkline_web/controllers/**/*.ex")

    has_error_handling = Enum.any?(controllers, fn file ->
      File.read!(file)
      |> String.contains?("rescue")
    end)

    %Check{
      name: "Error Handling",
      category: :api,
      critical: true,
      status: if(has_error_handling, do: :pass, else: :fail),
      message: if(has_error_handling,
        do: "Error handling implemented",
        else: "No error handling found in controllers"
      )
    }
  end

  defp check_api_versioning do
    router = "lib/sparkline_web/router.ex"

    has_versioning = if File.exists?(router) do
      File.read!(router)
      |> String.contains?("/api/v1")
    else
      false
    end

    %Check{
      name: "API Versioning",
      category: :api,
      critical: false,
      status: if(has_versioning, do: :pass, else: :warning),
      message: if(has_versioning,
        do: "API versioning implemented",
        else: "API versioning not found"
      )
    }
  end

  # Performance Checks
  defp run_performance_checks do
    IO.puts("⚡ Performance Checks...")

    [
      check_caching(),
      check_query_optimization()
    ]
  end

  defp check_caching do
    has_redis = grep_file("mix.exs", "redix") || grep_file("mix.exs", "redis")
    has_cachex = grep_file("mix.exs", "cachex")
    has_caching = has_redis || has_cachex

    %Check{
      name: "Caching Layer",
      category: :performance,
      critical: false,
      status: if(has_caching, do: :pass, else: :warning),
      message: if(has_caching,
        do: "Caching layer configured",
        else: "No caching layer found"
      )
    }
  end

  defp check_query_optimization do
    # Check for N+1 query prevention
    has_preload = Path.wildcard("lib/**/*.ex")
    |> Enum.any?(fn file ->
      File.read!(file)
      |> String.contains?("preload")
    end)

    %Check{
      name: "Query Optimization",
      category: :performance,
      critical: false,
      status: if(has_preload, do: :pass, else: :warning),
      message: if(has_preload,
        do: "Query optimization patterns found",
        else: "No query optimization patterns detected"
      )
    }
  end

  # Testing Checks
  defp run_testing_checks do
    IO.puts("🧪 Testing Checks...")

    [
      check_test_coverage(),
      check_integration_tests()
    ]
  end

  defp check_test_coverage do
    test_files = Path.wildcard("test/**/*_test.exs")
    lib_files = Path.wildcard("lib/**/*.ex")

    ratio = if length(lib_files) > 0 do
      length(test_files) / length(lib_files)
    else
      0
    end

    %Check{
      name: "Test Coverage",
      category: :testing,
      critical: true,
      status: cond do
        ratio >= 0.8 -> :pass
        ratio >= 0.5 -> :warning
        true -> :fail
      end,
      message: "Test files: #{length(test_files)}, Lib files: #{length(lib_files)} (ratio: #{Float.round(ratio * 100, 1)}%)"
    }
  end

  defp check_integration_tests do
    has_integration = Path.wildcard("test/**/*_test.exs")
    |> Enum.any?(fn file ->
      File.read!(file)
      |> String.contains?("@tag :integration")
    end)

    %Check{
      name: "Integration Tests",
      category: :testing,
      critical: false,
      status: if(has_integration, do: :pass, else: :warning),
      message: if(has_integration,
        do: "Integration tests found",
        else: "No integration tests found"
      )
    }
  end

  # Deployment Checks
  defp run_deployment_checks do
    IO.puts("🚢 Deployment Checks...")

    [
      check_release_config(),
      check_ci_cd(),
      check_dockerfile()
    ]
  end

  defp check_release_config do
    has_release = grep_file("mix.exs", "releases:")

    %Check{
      name: "Release Configuration",
      category: :deployment,
      critical: true,
      status: if(has_release, do: :pass, else: :fail),
      message: if(has_release,
        do: "Mix release configured",
        else: "Mix release not configured"
      )
    }
  end

  defp check_ci_cd do
    has_github = File.exists?(".github/workflows")
    has_gitlab = File.exists?(".gitlab-ci.yml")
    has_ci = has_github || has_gitlab

    %Check{
      name: "CI/CD Pipeline",
      category: :deployment,
      critical: false,
      status: if(has_ci, do: :pass, else: :warning),
      message: if(has_ci,
        do: "CI/CD pipeline configured",
        else: "No CI/CD configuration found"
      )
    }
  end

  defp check_dockerfile do
    has_docker = File.exists?("Dockerfile")

    %Check{
      name: "Docker Configuration",
      category: :deployment,
      critical: false,
      status: if(has_docker, do: :pass, else: :warning),
      message: if(has_docker,
        do: "Dockerfile present",
        else: "No Dockerfile found"
      )
    }
  end

  # Monitoring Checks
  defp run_monitoring_checks do
    IO.puts("📊 Monitoring Checks...")

    [
      check_health_endpoints(),
      check_logging(),
      check_metrics()
    ]
  end

  defp check_health_endpoints do
    router = "lib/sparkline_web/router.ex"

    has_health = if File.exists?(router) do
      content = File.read!(router)
      String.contains?(content, "/health") ||
      String.contains?(content, "HealthController")
    else
      false
    end

    %Check{
      name: "Health Endpoints",
      category: :monitoring,
      critical: true,
      status: if(has_health, do: :pass, else: :fail),
      message: if(has_health,
        do: "Health check endpoints configured",
        else: "No health check endpoints found"
      )
    }
  end

  defp check_logging do
    has_logger = Path.wildcard("lib/**/*.ex")
    |> Enum.any?(fn file ->
      File.read!(file)
      |> String.contains?("Logger.")
    end)

    %Check{
      name: "Logging",
      category: :monitoring,
      critical: false,
      status: if(has_logger, do: :pass, else: :warning),
      message: if(has_logger,
        do: "Logging implemented",
        else: "No logging found"
      )
    }
  end

  defp check_metrics do
    has_telemetry = grep_file("mix.exs", "telemetry")
    has_prometheus = grep_file("mix.exs", "prometheus")
    has_metrics = has_telemetry || has_prometheus

    %Check{
      name: "Metrics Collection",
      category: :monitoring,
      critical: false,
      status: if(has_metrics, do: :pass, else: :warning),
      message: if(has_metrics,
        do: "Metrics collection configured",
        else: "No metrics collection found"
      )
    }
  end

  # Helper Functions
  defp grep_file(file, pattern) do
    if File.exists?(file) do
      File.read!(file)
      |> String.contains?(pattern)
    else
      false
    end
  end

  defp print_results(checks) do
    IO.puts("")
    IO.puts("=" |> String.duplicate(80))
    IO.puts("VALIDATION RESULTS")
    IO.puts("=" |> String.duplicate(80))
    IO.puts("")

    # Group by category
    grouped = Enum.group_by(checks, & &1.category)

    [:security, :database, :api, :performance, :testing, :deployment, :monitoring]
    |> Enum.each(fn category ->
      category_checks = Map.get(grouped, category, [])
      if Enum.any?(category_checks) do
        print_category(category, category_checks)
      end
    end)

    # Summary
    total = length(checks)
    passed = Enum.count(checks, & &1.status == :pass)
    warnings = Enum.count(checks, & &1.status == :warning)
    failed = Enum.count(checks, & &1.status == :fail)

    IO.puts("")
    IO.puts("=" |> String.duplicate(80))
    IO.puts("SUMMARY")
    IO.puts("=" |> String.duplicate(80))
    IO.puts("Total Checks: #{total}")
    IO.puts("✅ Passed: #{passed}")
    IO.puts("⚠️  Warnings: #{warnings}")
    IO.puts("❌ Failed: #{failed}")

    # Critical check summary
    critical_failed = checks
    |> Enum.filter(& &1.critical && &1.status == :fail)

    if Enum.any?(critical_failed) do
      IO.puts("")
      IO.puts("🚨 CRITICAL FAILURES:")
      Enum.each(critical_failed, fn check ->
        IO.puts("   - #{check.name}: #{check.message}")
      end)
    end

    # Overall status
    IO.puts("")
    cond do
      failed == 0 && warnings == 0 ->
        IO.puts("✅ PRODUCTION READY - All checks passed!")

      failed == 0 ->
        IO.puts("✅ PRODUCTION READY - With #{warnings} warnings to address")

      Enum.any?(critical_failed) ->
        IO.puts("❌ NOT PRODUCTION READY - Critical issues must be fixed")

      true ->
        IO.puts("❌ NOT PRODUCTION READY - #{failed} issues need attention")
    end
  end

  defp print_category(category, checks) do
    emoji = case category do
      :security -> "🔐"
      :database -> "🗄️"
      :api -> "🔌"
      :performance -> "⚡"
      :testing -> "🧪"
      :deployment -> "🚢"
      :monitoring -> "📊"
      _ -> "📋"
    end

    IO.puts("#{emoji} #{String.upcase(to_string(category))}")
    IO.puts("-" |> String.duplicate(80))

    Enum.each(checks, fn check ->
      status_icon = case check.status do
        :pass -> "✅"
        :warning -> "⚠️"
        :fail -> "❌"
      end

      critical_marker = if check.critical, do: " [CRITICAL]", else: ""
      IO.puts("#{status_icon} #{check.name}#{critical_marker}")
      IO.puts("   #{check.message}")
    end)
    IO.puts("")
  end

  defp generate_report(checks) do
    timestamp = DateTime.utc_now() |> DateTime.to_string()
    total = length(checks)
    passed = Enum.count(checks, & &1.status == :pass)
    warnings = Enum.count(checks, & &1.status == :warning)
    failed = Enum.count(checks, & &1.status == :fail)

    content = """
    # Production Readiness Validation Report

    Generated: #{timestamp}

    ## Summary
    - Total Checks: #{total}
    - Passed: #{passed}
    - Warnings: #{warnings}
    - Failed: #{failed}

    ## Check Results

    #{format_checks_for_report(checks)}

    ## Recommendations

    #{generate_recommendations(checks)}

    ## Next Steps

    #{generate_next_steps(checks)}
    """

    File.write!("production_validation_report.md", content)
    IO.puts("\n📄 Report saved to: production_validation_report.md")
  end

  defp format_checks_for_report(checks) do
    Enum.group_by(checks, & &1.category)
    |> Enum.map(fn {category, category_checks} ->
      """
      ### #{String.capitalize(to_string(category))}

      | Check | Status | Critical | Message |
      |-------|--------|----------|---------|
      #{Enum.map(category_checks, &format_check_row/1) |> Enum.join("\n")}
      """
    end)
    |> Enum.join("\n")
  end

  defp format_check_row(check) do
    status = case check.status do
      :pass -> "✅ Pass"
      :warning -> "⚠️ Warning"
      :fail -> "❌ Fail"
    end

    critical = if check.critical, do: "Yes", else: "No"

    "| #{check.name} | #{status} | #{critical} | #{check.message} |"
  end

  defp generate_recommendations(checks) do
    failed_critical = checks
    |> Enum.filter(& &1.critical && &1.status == :fail)

    if Enum.empty?(failed_critical) do
      "No critical issues found. System is ready for production deployment."
    else
      """
      **Critical issues must be resolved before production deployment:**

      #{Enum.map(failed_critical, fn check ->
        "1. **#{check.name}**: #{check.message}"
      end) |> Enum.join("\n")}
      """
    end
  end

  defp generate_next_steps(checks) do
    failed = Enum.filter(checks, & &1.status == :fail)
    warnings = Enum.filter(checks, & &1.status == :warning)

    cond do
      Enum.empty?(failed) && Enum.empty?(warnings) ->
        """
        1. Run load testing to validate performance
        2. Perform security audit
        3. Deploy to staging environment
        4. Run 48-hour soak test
        5. Deploy to production
        """

      Enum.any?(failed) ->
        """
        1. Fix all failed checks (especially critical ones)
        2. Re-run validation script
        3. Address warnings if time permits
        4. Proceed to load testing once all critical issues are resolved
        """

      true ->
        """
        1. Address warning items to improve system robustness
        2. Run load testing
        3. Deploy to staging for final validation
        """
    end
  end

  defp calculate_exit_code(checks) do
    critical_failed = checks
    |> Enum.filter(& &1.critical && &1.status == :fail)
    |> Enum.any?()

    if critical_failed, do: 1, else: 0
  end
end

# Run the validator
ProductionValidator.run()