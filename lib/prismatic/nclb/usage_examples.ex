# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Usage-example module — stdout demonstrates workflows.
defmodule Prismatic.NCLB.UsageExamples do
  @moduledoc """
  Comprehensive usage examples for the NCLB (No Claim Left Behind) system.

  These examples demonstrate how to integrate NCLB into various workflows
  and use cases across the Prismatic Platform.

  ## Quick Start

      # Start the NCLB system
      {:ok, _} = Prismatic.NCLB.Application.start(:normal, [])

      # Register a claim
      ClaimRegistry.register_claim(
        "my_agent_count",
        :capacity,
        :agent_count,
        "Number of active agents",
        50,
        ["Prismatic.NCLB.MetricCollectors.AgentCollector"]
      )

      # Validate the claim
      {:ok, result} = ValidationPipeline.validate_claim("my_agent_count")

  ## Advanced Usage

  See the examples below for more sophisticated integration patterns.
  """

  alias Prismatic.NCLB.{
    ClaimRegistry,
    DocUpdater,
    EvidenceCollector,
    PlatformMetrics,
    ValidationPipeline
  }

  @doc """
  Example 1: Setting up NCLB for a new application

  This shows how to integrate NCLB into a new Prismatic application.
  """
  def example_new_application_setup do
    # Step 1: Define your application's claims
    application_claims = [
      {
        "user_response_time",
        :performance,
        :response_time,
        "User API response time",
        "< 200ms",
        ["MyApp.PerformanceCollector"]
      },
      {
        "active_connections",
        :capacity,
        :connections,
        "Active user connections",
        1000,
        ["MyApp.ConnectionCollector"]
      },
      {
        "error_rate",
        :quality,
        :error_rate,
        "Application error rate",
        "< 0.1%",
        ["MyApp.ErrorCollector"]
      }
    ]

    # Step 2: Register all claims
    for {id, category, type, description, value, sources} <- application_claims do
      ClaimRegistry.register_claim(
        id,
        category,
        type,
        description,
        value,
        sources,
        criticality: :high,
        auto_update: true
      )
    end

    # Step 3: Set up periodic validation
    :timer.apply_interval(
      # 5 minutes
      300_000,
      ValidationPipeline,
      :run_pipeline,
      []
    )

    IO.puts("✅ NCLB setup complete for new application")
  end

  @doc """
  Example 2: Creating custom evidence collectors

  Shows how to implement domain-specific evidence collectors.
  """
  def example_custom_evidence_collector do
    defmodule MyApp.CustomCollector do
      @moduledoc false
      @behaviour Prismatic.NCLB.EvidenceCollector

      def collect_evidence(claim) do
        case claim.type do
          :api_performance ->
            # Collect from your monitoring system
            response_times = get_response_times_from_monitoring()

            %{
              source: :custom_monitoring,
              measured_value: calculate_average(response_times),
              confidence: 0.9,
              supports_claim: validate_performance_claim(claim, response_times)
            }

          :user_satisfaction ->
            # Collect from user feedback systems
            satisfaction_score = get_user_satisfaction_score()

            %{
              source: :user_feedback,
              measured_value: satisfaction_score,
              confidence: 0.7,
              supports_claim: satisfaction_score >= claim.claimed_value
            }

          _ ->
            {:error, "Unsupported claim type: #{claim.type}"}
        end
      end

      defp get_response_times_from_monitoring do
        # Implementation would connect to your monitoring system
        # For example: Prometheus, DataDog, New Relic, etc.
        # Mock data
        [120, 134, 98, 156, 87, 203, 145]
      end

      defp get_user_satisfaction_score do
        # Implementation would connect to user feedback system
        # For example: surveys, app store ratings, support tickets
        # Mock data (out of 5)
        4.2
      end

      defp calculate_average(values) do
        Enum.sum(values) / length(values)
      end

      defp validate_performance_claim(claim, response_times) do
        avg_time = calculate_average(response_times)

        case claim.claimed_value do
          "< " <> threshold_str ->
            threshold = String.to_integer(String.replace(threshold_str, "ms", ""))
            avg_time < threshold

          _ ->
            false
        end
      end
    end

    # Register claims that use your custom collector
    ClaimRegistry.register_claim(
      "api_performance",
      :performance,
      :api_performance,
      "API average response time under 150ms",
      "< 150ms",
      ["MyApp.CustomCollector"]
    )

    ClaimRegistry.register_claim(
      "user_satisfaction",
      :quality,
      :user_satisfaction,
      "User satisfaction score above 4.0",
      4.0,
      ["MyApp.CustomCollector"]
    )

    IO.puts("✅ Custom evidence collectors configured")
  end

  @doc """
  Example 3: CI/CD Integration

  Shows how to integrate NCLB into your CI/CD pipeline.
  """
  def example_cicd_integration do
    # This would typically be in your CI/CD script or git hooks

    # Pre-commit validation (fast checks only)
    defmodule PreCommitValidation do
      def run do
        critical_claims = [
          "compilation_warnings",
          "test_coverage",
          "code_quality_score"
        ]

        IO.puts("🔍 Running pre-commit NCLB validation...")

        results =
          Enum.map(critical_claims, fn claim_id ->
            case ValidationPipeline.validate_claim(claim_id) do
              {:ok, result} -> {claim_id, :success, result}
              {:error, reason} -> {claim_id, :error, reason}
            end
          end)

        failed_validations = Enum.filter(results, fn {_, status, _} -> status == :error end)

        if failed_validations == [] do
          IO.puts("✅ Pre-commit validation passed")
        else
          IO.puts("❌ Pre-commit validation failed:")

          for {claim_id, _, reason} <- failed_validations do
            IO.puts("  • #{claim_id}: #{reason}")
          end

          System.halt(1)
        end
      end
    end

    # Build pipeline validation (comprehensive checks)
    defmodule BuildPipelineValidation do
      @moduledoc false
      def run do
        IO.puts("🚀 Running build pipeline NCLB validation...")

        # Run complete validation pipeline
        ValidationPipeline.run_pipeline()

        # Wait for completion
        receive do
          {:pipeline_complete, results} ->
            if results.errors == [] do
              IO.puts("✅ Build pipeline validation passed")
              create_validation_report(results)
            else
              IO.puts("❌ Build pipeline validation failed")
              IO.puts("Errors: #{inspect(results.errors)}")
              System.halt(1)
            end
        after
          30_000 ->
            IO.puts("⏰ Validation timeout")
            System.halt(1)
        end
      end

      defp create_validation_report(results) do
        report = """
        # NCLB Validation Report

        **Claims Validated**: #{results.claims_validated}
        **Claims Auto-Corrected**: #{results.claims_corrected}
        **Documentation Updated**: #{results.docs_updated > 0}

        Generated at: #{DateTime.utc_now() |> DateTime.to_iso8601()}
        """

        File.write!("nclb-validation-report.md", report)
        IO.puts("📄 Validation report saved to nclb-validation-report.md")
      end
    end

    # Deploy validation (production readiness)
    defmodule DeployValidation do
      @moduledoc false
      def run do
        IO.puts("🎯 Running deployment NCLB validation...")

        production_claims = [
          "api_response_time",
          "system_uptime",
          "security_compliance",
          "performance_benchmarks"
        ]

        # Validate production-critical claims
        all_valid =
          Enum.all?(production_claims, fn claim_id ->
            case ClaimRegistry.get_claim(claim_id) do
              {:ok, claim} ->
                claim.validation_status == :valid

              {:error, _} ->
                false
            end
          end)

        if all_valid do
          IO.puts("✅ Production deployment validation passed")
        else
          IO.puts("❌ Production deployment validation failed")
          IO.puts("🚨 Deployment blocked - fix validation issues before deploying")
          System.halt(1)
        end
      end
    end

    IO.puts("🔧 CI/CD integration examples ready")
    IO.puts("Use PreCommitValidation.run() in git hooks")
    IO.puts("Use BuildPipelineValidation.run() in CI pipeline")
    IO.puts("Use DeployValidation.run() before production deployment")
  end

  @doc """
  Example 4: Documentation Automation

  Shows how to set up automatic documentation updates.
  """
  def example_documentation_automation do
    # Create dynamic templates for your documentation

    # Template for README.md
    readme_template = """
    # My Application

    ## Platform Statistics (Auto-Updated)

    - **Active Agents**: <%= get_in(metrics, [:agents, :total_agents]) || 0 %>
    - **Available Commands**: <%= get_in(metrics, [:commands, :total_commands]) || 0 %>
    - **Applications**: <%= get_in(metrics, [:platform, :apps, :total_count]) || 0 %>
    - **Lines of Code**: <%= get_in(metrics, [:platform, :loc, :formatted_total]) || "0" %>
    - **Quality Score**: <%= get_in(metrics, [:quality, :overall_score]) || 0 %>/100

    ## Performance Metrics (Live)

    - **API Response Time**: <%= get_in(metrics, [:performance, :api_avg_ms]) || "N/A" %>ms average
    - **Page Load Time**: <%= get_in(metrics, [:performance, :page_load_avg_ms]) || "N/A" %>ms average
    - **System Uptime**: <%= get_in(metrics, [:infrastructure, :uptime_percent]) || "N/A" %>%

    *Last updated: <%= DateTime.utc_now() |> DateTime.to_iso8601() %>*
    """

    # Template for API documentation
    api_docs_template = """
    # API Documentation

    ## Current API Status

    **Base URL**: `https://api.myapp.com/v1`

    **Performance SLA**:
    - Response time: < <%= get_claim_value("api_response_time_sla") %>ms (Current: <%= get_in(metrics, [:performance, :api_avg_ms]) %>ms)
    - Uptime: > <%= get_claim_value("api_uptime_sla") %>% (Current: <%= get_in(metrics, [:infrastructure, :api_uptime]) %>%)
    - Error rate: < <%= get_claim_value("api_error_rate_sla") %>% (Current: <%= get_in(metrics, [:quality, :api_error_rate]) %>%)

    ## Endpoints

    ### Health Check
    `GET /health`

    Returns current system health and performance metrics.

    **Example Response:**
    ```json
    {
      "status": "healthy",
      "response_time_ms": <%= get_in(metrics, [:performance, :api_avg_ms]) || 0 %>,
      "uptime_percent": <%= get_in(metrics, [:infrastructure, :uptime_percent]) || 0 %>,
      "version": "<%= Application.spec(:my_app, :vsn) %>"
    }
    ```
    """

    # Register documentation templates
    DocUpdater.create_template("README.md", readme_template)
    DocUpdater.create_template("API.md", api_docs_template)

    # Set up automated updates
    :timer.apply_interval(
      # 1 hour
      3_600_000,
      DocUpdater,
      :update_all_documents,
      []
    )

    # Create helper function for templates
    defmodule TemplateHelpers do
      @moduledoc false
      def get_claim_value(claim_id) do
        case ClaimRegistry.get_claim(claim_id) do
          {:ok, claim} -> claim.claimed_value
          {:error, _} -> "Unknown"
        end
      end
    end

    IO.puts("📚 Documentation automation configured")
    IO.puts("📝 Templates created for README.md and API.md")
    IO.puts("🕐 Automatic updates every hour")
  end

  @doc """
  Example 5: Monitoring and Alerting Integration

  Shows how to integrate NCLB with monitoring systems.
  """
  def example_monitoring_integration do
    # Set up real-time monitoring of claim validity
    defmodule NCLBMonitor do
      @moduledoc false
      use GenServer

      def start_link(opts) do
        GenServer.start_link(__MODULE__, opts, name: __MODULE__)
      end

      def init(_opts) do
        # Subscribe to NCLB events
        ValidationPipeline.subscribe()
        ClaimRegistry.subscribe()

        # Set up monitoring state
        state = %{
          alert_thresholds: %{
            validation_failures: 5,
            evidence_quality: 0.3,
            claim_staleness_hours: 24
          },
          alert_history: []
        }

        # Schedule periodic health checks
        # 5 minutes
        :timer.send_interval(300_000, self(), :health_check)

        {:ok, state}
      end

      def handle_info({:validation_complete, claim_id, result}, state) do
        case result.validation_result.status do
          :invalid ->
            send_alert("Claim validation failed: #{claim_id}", :high, state)

          :inconclusive ->
            if result.evidence_report.evidence_quality < state.alert_thresholds.evidence_quality do
              send_alert("Low evidence quality for claim: #{claim_id}", :medium, state)
            end

          _ ->
            :ok
        end

        {:noreply, state}
      end

      def handle_info(:health_check, state) do
        # Check overall system health
        summary = ClaimRegistry.get_validation_summary()

        issues = []

        # Check validation coverage
        issues =
          if summary.validation_coverage < 80 do
            ["Low validation coverage: #{summary.validation_coverage}%" | issues]
          else
            issues
          end

        # Check for stale claims
        stale_claims = ClaimRegistry.get_claims_by_status(:stale)

        issues =
          if stale_claims == [] do
            issues
          else
            ["#{length(stale_claims)} stale claims detected" | issues]
          end

        # Send alert if issues found
        if issues != [] do
          send_alert("NCLB health issues: #{Enum.join(issues, ", ")}", :low, state)
        end

        {:noreply, state}
      end

      defp send_alert(message, severity, _state) do
        # Integration with your alerting system
        # Examples: PagerDuty, Slack, email, SMS, etc.

        alert_data = %{
          message: message,
          severity: severity,
          timestamp: DateTime.utc_now(),
          source: "NCLB-Monitor",
          tags: ["nclb", "validation", "platform"]
        }

        # Send to multiple channels based on severity
        case severity do
          :high ->
            send_pagerduty_alert(alert_data)
            send_slack_alert(alert_data)
            send_email_alert(alert_data)

          :medium ->
            send_slack_alert(alert_data)
            send_email_alert(alert_data)

          :low ->
            send_slack_alert(alert_data)
        end

        IO.puts("🚨 Alert sent: #{message}")
      end

      defp send_pagerduty_alert(alert_data) do
        # PagerDuty integration
        IO.puts("📟 PagerDuty: #{alert_data.message}")
      end

      defp send_slack_alert(alert_data) do
        # Slack webhook integration
        IO.puts("💬 Slack: #{alert_data.message}")
      end

      defp send_email_alert(alert_data) do
        # Email notification
        IO.puts("📧 Email: #{alert_data.message}")
      end
    end

    # Prometheus metrics integration
    defmodule NCLBPrometheusMetrics do
      @moduledoc false
      # This would typically use :prometheus or :telemetry_poller

      def setup_metrics do
        # Counter for claim validations
        :prometheus_counter.declare(
          name: :nclb_claims_validated_total,
          help: "Total number of claims validated",
          labels: [:status, :category]
        )

        # Gauge for validation coverage
        :prometheus_gauge.declare(
          name: :nclb_validation_coverage_percent,
          help: "Current validation coverage percentage"
        )

        # Histogram for validation time
        :prometheus_histogram.declare(
          name: :nclb_validation_duration_seconds,
          help: "Time spent validating claims",
          buckets: [0.1, 0.5, 1.0, 2.5, 5.0, 10.0]
        )

        IO.puts("📊 Prometheus metrics configured")
      end

      def update_metrics do
        summary = ClaimRegistry.get_validation_summary()

        # Update validation coverage gauge
        :prometheus_gauge.set(
          :nclb_validation_coverage_percent,
          summary.validation_coverage
        )

        IO.puts("📈 Metrics updated")
      end
    end

    # Start monitoring
    {:ok, _} = NCLBMonitor.start_link([])
    NCLBPrometheusMetrics.setup_metrics()

    # Set up periodic metrics updates
    :timer.apply_interval(
      # 1 minute
      60_000,
      NCLBPrometheusMetrics,
      :update_metrics,
      []
    )

    IO.puts("🔍 Monitoring and alerting configured")
    IO.puts("🚨 Alerts will be sent for validation failures")
    IO.puts("📊 Prometheus metrics available at /metrics")
  end

  @doc """
  Example 6: Custom Mix Tasks for NCLB Operations

  Shows how to create project-specific NCLB management tasks.
  """
  def example_custom_mix_tasks do
    # This would typically be in lib/mix/tasks/

    defmodule Mix.Tasks.MyApp.Nclb.Setup do
      @moduledoc false
      @shortdoc "Set up NCLB for MyApp with domain-specific claims"

      use Mix.Task

      def run(args) do
        Mix.Task.run("app.start")

        IO.puts("🚀 Setting up NCLB for MyApp...")

        # Domain-specific claims for your application
        domain_claims = [
          # User experience claims
          {"user_login_time", :performance, :response_time, "User login under 2 seconds", "< 2000ms"},
          {"page_load_interactive", :performance, :response_time, "Page interactive under 3 seconds", "< 3000ms"},
          {"search_results_time", :performance, :response_time, "Search results under 1 second", "< 1000ms"},

          # Business logic claims
          {"order_processing_time", :performance, :processing_time, "Order processing under 30 seconds", "< 30000ms"},
          {"payment_success_rate", :quality, :success_rate, "Payment success rate above 99%", "> 99%"},
          {"inventory_accuracy", :quality, :accuracy, "Inventory accuracy above 99.5%", "> 99.5%"},

          # Infrastructure claims
          {"database_connection_pool", :capacity, :connections, "DB connection pool utilization under 80%", "< 80%"},
          {"redis_memory_usage", :capacity, :memory, "Redis memory usage under 4GB", "< 4GB"},
          {"cdn_cache_hit_rate", :performance, :cache_hit_rate, "CDN cache hit rate above 90%", "> 90%"},

          # Security claims
          {"ssl_cert_expiry", :security, :certificate, "SSL certificates valid for 30+ days", "> 30 days"},
          {"failed_login_attempts", :security, :rate_limiting, "Failed login rate under 0.1%", "< 0.1%"},
          {"api_rate_limiting", :security, :rate_limiting, "Rate limiting blocking 99%+ of attacks", "> 99%"}
        ]

        for {id, category, type, description, value} <- domain_claims do
          ClaimRegistry.register_claim(
            id,
            category,
            type,
            description,
            value,
            ["MyApp.DomainCollector"],
            criticality: determine_criticality(category, type),
            auto_update: should_auto_update?(category, type)
          )
        end

        IO.puts("✅ Registered #{length(domain_claims)} domain-specific claims")
        IO.puts("🔄 Starting initial validation...")

        ValidationPipeline.run_pipeline()

        IO.puts("📋 Use 'mix my_app.nclb.validate' to run validations")
        IO.puts("📊 Use 'mix my_app.nclb.report' to generate reports")
      end

      defp determine_criticality(:performance, _), do: :high
      defp determine_criticality(:security, _), do: :critical
      defp determine_criticality(:quality, _), do: :high
      defp determine_criticality(_, _), do: :medium

      defp should_auto_update?(:performance, _), do: true
      defp should_auto_update?(:capacity, _), do: true
      defp should_auto_update?(_, _), do: false
    end

    defmodule Mix.Tasks.MyApp.Nclb.Report do
      @moduledoc false
      @shortdoc "Generate comprehensive NCLB validation report"

      use Mix.Task

      def run(args) do
        Mix.Task.run("app.start")

        opts = parse_options(args)

        IO.puts("📊 Generating NCLB validation report...")

        # Get comprehensive data
        summary = ClaimRegistry.get_validation_summary()
        pipeline_stats = ValidationPipeline.get_pipeline_stats()
        {:ok, metrics} = PlatformMetrics.get_metrics()

        # Generate report
        report = generate_report(summary, pipeline_stats, metrics, opts)

        # Output report
        case opts[:format] do
          "json" ->
            output_json_report(report, opts)

          "html" ->
            output_html_report(report, opts)

          _ ->
            output_text_report(report, opts)
        end

        IO.puts("✅ Report generated successfully")
      end

      defp parse_options(args) do
        {opts, _, _} =
          OptionParser.parse(args,
            switches: [format: :string, output: :string, detailed: :boolean],
            aliases: [f: :format, o: :output, d: :detailed]
          )

        opts
      end

      defp generate_report(summary, pipeline_stats, metrics, opts) do
        %{
          timestamp: DateTime.utc_now(),
          summary: summary,
          pipeline_stats: pipeline_stats,
          metrics: metrics,
          detailed: opts[:detailed] || false,
          validation_details: if(opts[:detailed], do: get_detailed_validations())
        }
      end

      defp get_detailed_validations do
        # Get detailed validation results for each claim
        # This would query the validation history
        %{detailed_validations: "Implementation would go here"}
      end

      defp output_text_report(report, opts) do
        text = """
        # NCLB Validation Report

        Generated: #{DateTime.to_iso8601(report.timestamp)}

        ## Summary
        - Total Claims: #{report.summary.total_claims}
        - Valid: #{report.summary.valid}
        - Invalid: #{report.summary.invalid}
        - Pending: #{report.summary.pending}
        - Coverage: #{report.summary.validation_coverage}%

        ## Pipeline Performance
        - Total Validations: #{report.pipeline_stats.total_validations}
        - Success Rate: #{calculate_success_rate(report.pipeline_stats)}%
        - Auto-Corrections: #{report.pipeline_stats.claims_auto_corrected}

        ## Platform Metrics
        - Agents: #{get_in(report.metrics, [:agents, :total_agents]) || 0}
        - Commands: #{get_in(report.metrics, [:commands, :total_commands]) || 0}
        - Apps: #{get_in(report.metrics, [:platform, :apps, :total_count]) || 0}
        """

        output_path = opts[:output] || "nclb-report.txt"
        File.write!(output_path, text)
        IO.puts("📄 Text report saved to #{output_path}")
      end

      defp output_json_report(report, opts) do
        json = Jason.encode!(report, pretty: true)
        output_path = opts[:output] || "nclb-report.json"
        File.write!(output_path, json)
        IO.puts("📄 JSON report saved to #{output_path}")
      end

      defp output_html_report(report, opts) do
        # HTML report generation would go here
        html = """
        <!DOCTYPE html>
        <html>
        <head><title>NCLB Report</title></head>
        <body>
        <h1>NCLB Validation Report</h1>
        <p>Generated: #{DateTime.to_iso8601(report.timestamp)}</p>
        <!-- Report content would go here -->
        </body>
        </html>
        """

        output_path = opts[:output] || "nclb-report.html"
        File.write!(output_path, html)
        IO.puts("📄 HTML report saved to #{output_path}")
      end

      defp calculate_success_rate(stats) do
        if stats.total_validations > 0 do
          Float.round(stats.successful_validations / stats.total_validations * 100, 1)
        else
          0.0
        end
      end
    end

    IO.puts("🔧 Custom Mix tasks ready:")
    IO.puts("  mix my_app.nclb.setup     # Set up domain-specific claims")
    IO.puts("  mix my_app.nclb.report    # Generate comprehensive report")
  end

  @doc """
  Example 7: Complete Production Deployment

  Shows a complete setup for production deployment.
  """
  def example_production_deployment do
    # Production configuration
    production_config = %{
      # More frequent collection in production for real-time monitoring
      # 30 seconds
      collection_interval_ms: 30_000,

      # Less frequent documentation updates to avoid noise
      # 1 hour
      update_interval_ms: 3_600_000,

      # Moderate pipeline frequency for continuous validation
      # 5 minutes
      pipeline_interval_ms: 300_000,

      # Increased concurrency for production load
      max_concurrent_validations: 10,

      # Enable all production features
      enable_telemetry: true,
      enable_external_integrations: true,
      enable_health_monitoring: true,
      prometheus_enabled: true,
      webhook_url: "https://hooks.slack.com/services/your/webhook/url"
    }

    # Start NCLB with production configuration
    {:ok, _} = Prismatic.NCLB.Application.start(:normal, production_config)

    # Set up production-specific claims
    production_claims = [
      # SLA claims
      {"api_sla_response_time", :performance, :response_time, "API SLA: 99th percentile < 500ms", "< 500ms"},
      {"api_sla_uptime", :infrastructure, :uptime, "API SLA: 99.9% uptime", "> 99.9%"},
      {"api_sla_error_rate", :quality, :error_rate, "API SLA: Error rate < 0.1%", "< 0.1%"},

      # Security compliance
      {"security_cert_validity", :security, :certificate, "SSL certificates valid > 30 days", "> 30 days"},
      {"security_vuln_scan", :security, :vulnerability, "No critical vulnerabilities", "0"},
      {"security_access_logs", :security, :logging, "Security access logs retained 90+ days", "> 90 days"},

      # Business metrics
      {"transaction_processing", :performance, :throughput, "Process 1000+ transactions/minute", "> 1000/min"},
      {"data_backup_status", :infrastructure, :backup, "Daily backups completed successfully", "100%"},
      {"monitoring_coverage", :infrastructure, :monitoring, "99%+ of services monitored", "> 99%"}
    ]

    for {id, category, type, description, value} <- production_claims do
      ClaimRegistry.register_claim(
        id,
        category,
        type,
        description,
        value,
        ["ProductionCollector"],
        criticality: :critical,
        # Manual review for production claims
        auto_update: false
      )
    end

    # Set up production monitoring
    setup_production_monitoring()

    # Set up automated reporting
    setup_automated_reporting()

    IO.puts("🚀 Production NCLB deployment complete")
    IO.puts("📊 Monitoring active with real-time validation")
    IO.puts("🚨 Alerts configured for SLA violations")
    IO.puts("📈 Prometheus metrics available at /metrics")
  end

  defp setup_production_monitoring do
    # This would set up comprehensive monitoring
    IO.puts("🔍 Production monitoring configured")
  end

  defp setup_automated_reporting do
    # Set up daily/weekly/monthly automated reports
    IO.puts("📊 Automated reporting configured")
  end

  @doc """
  Display all examples with usage instructions
  """
  def show_all_examples do
    examples = [
      {"New Application Setup", &example_new_application_setup/0},
      {"Custom Evidence Collector", &example_custom_evidence_collector/0},
      {"CI/CD Integration", &example_cicd_integration/0},
      {"Documentation Automation", &example_documentation_automation/0},
      {"Monitoring Integration", &example_monitoring_integration/0},
      {"Custom Mix Tasks", &example_custom_mix_tasks/0},
      {"Production Deployment", &example_production_deployment/0}
    ]

    IO.puts("\n🎯 NCLB (No Claim Left Behind) Usage Examples")
    "=" |> String.duplicate(50) |> IO.puts()

    Enum.each(examples, fn {name, _func} ->
      IO.puts("#{length(examples) - Enum.find_index(examples, &(&1 == {name, _func}))}. #{name}")
    end)

    IO.puts("\nTo run an example:")
    IO.puts("  Prismatic.NCLB.UsageExamples.example_new_application_setup()")
    IO.puts("  # or any other example function")

    IO.puts("\nFor complete documentation:")
    IO.puts("  mix nclb --help")
    IO.puts("  mix docs")

    :ok
  end
end
