defmodule PrismaticWeb.PluginKitLive do
  @moduledoc """
  Plugin Kit v0.3.0 showcase page.

  Demonstrates the complete plugin development framework with:
  - CLI tooling for scaffolding and development
  - Adapter templates for different data sources
  - Testing framework with mocks and fixtures
  - Validation and integration tools
  - Deployment and packaging automation

  The Plugin Kit enables developers to create custom intelligence adapters
  that integrate seamlessly with the Prismatic platform.
  """
  use PrismaticWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    socket =
      socket
      |> assign(:page_title, "Plugin Kit v0.3.0")
      |> assign(:cli_commands, build_cli_commands())
      |> assign(:adapter_templates, build_adapter_templates())
      |> assign(:selected_template, "osint")
      |> assign(:plugin_examples, build_plugin_examples())
      |> assign(:testing_features, build_testing_features())
      |> assign(:workflow_steps, build_workflow_steps())

    {:ok, socket}
  end

  @impl true
  def handle_event("select_template", %{"template" => template}, socket) do
    {:noreply, assign(socket, :selected_template, template)}
  end

  @impl true
  def handle_event("copy_command", %{"command" => _command}, socket) do
    {:noreply, put_flash(socket, :info, "Command copied to clipboard!")}
  end

  @impl true
  def handle_event("download_cli", _params, socket) do
    {:noreply, redirect(socket, external: "https://github.com/prismatic-platform/plugin-kit/releases/latest")}
  end

  @impl true
  def handle_event("browse_templates", _params, socket) do
    {:noreply, redirect(socket, to: "/plugin-kit/templates")}
  end

  @impl true
  def handle_event("try_generator", _params, socket) do
    {:noreply, redirect(socket, to: "/plugin-kit/generator")}
  end

  # Private functions

  defp build_cli_commands do
    [
      %{
        name: "init",
        command: "prismatic-plugin init my-plugin --template=osint",
        description: "Initialize a new plugin from template"
      },
      %{
        name: "dev",
        command: "prismatic-plugin dev --watch",
        description: "Start development server with hot reload"
      },
      %{
        name: "test",
        command: "prismatic-plugin test --coverage",
        description: "Run tests with coverage reporting"
      },
      %{
        name: "validate",
        command: "prismatic-plugin validate",
        description: "Validate plugin against platform requirements"
      },
      %{
        name: "build",
        command: "prismatic-plugin build --optimize",
        description: "Build plugin for production deployment"
      },
      %{
        name: "deploy",
        command: "prismatic-plugin deploy --env=staging",
        description: "Deploy plugin to platform environment"
      }
    ]
  end

  defp build_adapter_templates do
    [
      %{
        id: "osint",
        name: "OSINT Adapter",
        description: "Open Source Intelligence data collection",
        language: "Elixir",
        features: ["Rate limiting", "Data normalization", "Error handling", "Caching"],
        complexity: "Medium",
        examples: ["Social media APIs", "Public records", "News sources"],
        icon: "hero-eye",
        color: "blue"
      },
      %{
        id: "financial",
        name: "Financial Adapter",
        description: "Financial data and compliance information",
        language: "Elixir",
        features: ["SEC compliance", "Data validation", "Audit trails", "Encryption"],
        complexity: "High",
        examples: ["Company filings", "Market data", "Regulatory databases"],
        icon: "hero-banknotes",
        color: "green"
      },
      %{
        id: "technical",
        name: "Technical Adapter",
        description: "Technical infrastructure and security data",
        language: "Elixir",
        features: ["IP scanning", "Certificate monitoring", "Vulnerability detection"],
        complexity: "High",
        examples: ["Shodan", "VirusTotal", "Certificate transparency"],
        icon: "hero-server",
        color: "red"
      },
      %{
        id: "social",
        name: "Social Media Adapter",
        description: "Social media monitoring and analysis",
        language: "JavaScript",
        features: ["Real-time streams", "Sentiment analysis", "Content moderation"],
        complexity: "Medium",
        examples: ["Twitter API", "LinkedIn", "Public forums"],
        icon: "hero-user-group",
        color: "purple"
      },
      %{
        id: "legal",
        name: "Legal Adapter",
        description: "Legal databases and court records",
        language: "Python",
        features: ["Document parsing", "Entity extraction", "Compliance checks"],
        complexity: "High",
        examples: ["Court databases", "Legal filings", "Regulatory documents"],
        icon: "hero-scale",
        color: "amber"
      },
      %{
        id: "custom",
        name: "Custom Adapter",
        description: "Generic template for any data source",
        language: "Multi-language",
        features: ["Configurable", "Extensible", "Well-documented"],
        complexity: "Low",
        examples: ["REST APIs", "Databases", "File systems"],
        icon: "hero-puzzle-piece",
        color: "gray"
      }
    ]
  end

  defp build_plugin_examples do
    %{
      "osint" => %{
        init_command: "prismatic-plugin init my-osint-adapter --template=osint",
        code: """
        defmodule MyOsintAdapter do
          @moduledoc \"\"\"
          OSINT data collection adapter for social media monitoring.
          Implements the PrismaticPlugin.Adapter behaviour.
          \"\"\"

          use PrismaticPlugin.Adapter

          @impl PrismaticPlugin.Adapter
          def search(query, opts \\\\ []) do
            with {:ok, data} <- fetch_data(query),
                 {:ok, normalized} <- normalize_data(data) do
              {:ok, normalized}
            else
              {:error, reason} -> {:error, reason}
            end
          end

          @impl PrismaticPlugin.Adapter
          def stream(query, callback) when is_function(callback, 1) do
            # Real-time data streaming implementation
            start_stream(query, callback)
          end

          # Private implementation functions
          defp fetch_data(query) do
            # API calls with rate limiting and error handling
          end

          defp normalize_data(raw_data) do
            # Data transformation and validation
          end
        end\""",
                config: \"""
        # config/config.exs
        config :my_osint_adapter,
          api_key: {:system, "OSINT_API_KEY"},
          rate_limit: [
            requests_per_minute: 60,
            burst_size: 10
          ],
          retry_policy: [
            max_attempts: 3,
            backoff: :exponential
          ]\""",
                test: \"""
        defmodule MyOsintAdapterTest do
          use PrismaticPlugin.TestCase

          test "search returns normalized data" do
            mock_response = %{
              "results" => [
                %{"user" => "test", "content" => "test post"}
              ]
            }

            expect_http_call("/search", mock_response)

            {:ok, results} = MyOsintAdapter.search("test query")

            assert length(results) == 1
            assert %{source: "osint", data: _} = hd(results)
          end
        end\"""
              },
              "financial" => %{
                init_command: "prismatic-plugin init my-financial-adapter --template=financial",
                code: \"""
        defmodule MyFinancialAdapter do
          @moduledoc \"\"\"
          Financial data adapter with SEC compliance features.
          \"\"\"

          use PrismaticPlugin.Adapter
          use PrismaticPlugin.Compliance, :sec

          @impl PrismaticPlugin.Adapter
          def search(query, opts \\\\ []) do
            with {:ok, validated_query} <- validate_compliance(query),
                 {:ok, data} <- fetch_sec_data(validated_query),
                 {:ok, enriched} <- enrich_financial_data(data) do
              {:ok, enriched}
            end
          end

          # SEC compliance validation
          defp validate_compliance(query) do
            case PrismaticPlugin.Compliance.SEC.validate(query) do
              :ok -> {:ok, query}
              {:error, violations} -> {:error, {:compliance_error, violations}}
            end
          end

          # Secure financial data fetching
          defp fetch_sec_data(query) do
            # Implementation with audit trails
          end
        end\""",
                config: \"""
        # config/config.exs
        config :my_financial_adapter,
          sec_api_key: {:system, "SEC_API_KEY"},
          compliance_level: :strict,
          audit_trail: true,
          encryption: [
            algorithm: :aes_gcm,
            key_rotation_days: 30
          ]\""",
                test: \"""
        defmodule MyFinancialAdapterTest do
          use PrismaticPlugin.TestCase
          use PrismaticPlugin.ComplianceTestCase, :sec

          test "validates SEC compliance before data access" do
            invalid_query = %{insider_trading: true}

            assert {:error, {:compliance_error, _}} =
              MyFinancialAdapter.search(invalid_query)
          end

          test "maintains audit trail" do
            query = %{symbol: "AAPL"}
            {:ok, _results} = MyFinancialAdapter.search(query)

            assert_audit_logged(:financial_query, query)
          end
        end
        """
      }
    }
  end

  defp build_testing_features do
    [
      %{
        category: "Unit Testing",
        features: [
          "Comprehensive test templates",
          "Mock HTTP client",
          "Fixture management",
          "Property-based testing"
        ]
      },
      %{
        category: "Integration Testing",
        features: [
          "Platform compatibility tests",
          "End-to-end validation",
          "Performance benchmarks",
          "Resource usage monitoring"
        ]
      },
      %{
        category: "Compliance Testing",
        features: [
          "Security vulnerability scans",
          "Data privacy validation",
          "Rate limiting verification",
          "Error handling coverage"
        ]
      }
    ]
  end

  defp build_workflow_steps do
    [
      %{
        step: 1,
        title: "Initialize",
        description: "Create new plugin from template",
        command: "prismatic-plugin init",
        duration: "2 minutes"
      },
      %{
        step: 2,
        title: "Configure",
        description: "Set up API keys and parameters",
        command: "Edit config/config.exs",
        duration: "5 minutes"
      },
      %{
        step: 3,
        title: "Implement",
        description: "Write adapter logic and data processing",
        command: "Edit lib/my_adapter.ex",
        duration: "30-60 minutes"
      },
      %{
        step: 4,
        title: "Test",
        description: "Run comprehensive test suite",
        command: "prismatic-plugin test",
        duration: "5 minutes"
      },
      %{
        step: 5,
        title: "Validate",
        description: "Check platform compatibility",
        command: "prismatic-plugin validate",
        duration: "3 minutes"
      },
      %{
        step: 6,
        title: "Deploy",
        description: "Publish to platform",
        command: "prismatic-plugin deploy",
        duration: "10 minutes"
      }
    ]
  end
end
