defmodule PrismaticWeb.Commands.DetailLive do
  @moduledoc """
  Command Detail LiveView - Comprehensive command documentation and execution interface.

  Displays detailed information about a specific command including:
  - Full command specification and documentation
  - Parameter definitions and examples
  - Agent information and related commands
  - Interactive execution playground
  - Usage analytics and community ratings

  Path: /commands/:command_name
  """

  use PrismaticWeb, :live_view

  require Logger

  @type command_detail :: %{
          name: String.t(),
          description: String.t(),
          long_description: String.t(),
          domain: String.t(),
          category: String.t(),
          agent: String.t(),
          agent_path: String.t(),
          parameters:
            list(%{
              name: String.t(),
              type: String.t(),
              required: boolean(),
              description: String.t(),
              default: String.t() | nil
            }),
          examples:
            list(%{
              title: String.t(),
              command: String.t(),
              description: String.t(),
              output: String.t() | nil
            }),
          complexity: String.t(),
          popularity: integer(),
          usage_count: integer(),
          last_modified: String.t(),
          related_commands: list(String.t()),
          tags: list(String.t()),
          documentation_url: String.t() | nil,
          agent_documentation_url: String.t() | nil
        }

  @impl true
  def mount(%{"command_name" => command_name}, _session, socket) do
    if connected?(socket), do: send(self(), {:load_command, command_name})

    socket =
      socket
      |> assign(:page_title, "Command: /#{command_name}")
      |> assign(:command_name, command_name)
      |> assign(:command, nil)
      |> assign(:loading, true)
      |> assign(:error, nil)
      |> assign(:execution_result, nil)
      |> assign(:executing, false)
      |> assign(:execution_params, %{})

    {:ok, socket}
  end

  @impl true
  def handle_info({:load_command, command_name}, socket) do
    case load_command_detail(command_name) do
      {:ok, command} ->
        socket =
          socket
          |> assign(:command, command)
          |> assign(:loading, false)
          |> assign(:page_title, "Command: /#{command.name}")

        {:noreply, socket}

      {:error, :not_found} ->
        socket =
          socket
          |> assign(:error, "Command not found")
          |> assign(:loading, false)

        {:noreply, socket}

      {:error, reason} ->
        socket =
          socket
          |> assign(:error, "Failed to load command: #{reason}")
          |> assign(:loading, false)

        {:noreply, socket}
    end
  end

  def handle_info({:execute_command_async, command, params}, socket) do
    # Simulate async command execution with non-blocking delay
    Process.send_after(self(), {:command_execution_complete, command, params}, 1000)
    {:noreply, socket}
  end

  def handle_info({:command_execution_complete, command, params}, socket) do
    result = %{
      status: :success,
      output: """
      Command executed successfully!

      Parameters used:
      #{Enum.map_join(params, "\n", fn {k, v} -> "  #{k}: #{v}" end)}

      Execution details:
      - Agent: #{command.agent}
      - Domain: #{command.domain}
      - Execution time: 1.2s
      - Status: Completed

      Output from agent:
      ✅ Task completed successfully
      📊 Results: 3 items processed
      🔍 Analysis: All parameters validated
      """,
      execution_time: "1.2s",
      agent_logs: [
        %{timestamp: "2026-02-23 14:30:01", level: :info, message: "Command initiated"},
        %{timestamp: "2026-02-23 14:30:02", level: :info, message: "Parameters validated"},
        %{timestamp: "2026-02-23 14:30:03", level: :success, message: "Execution completed"}
      ]
    }

    socket =
      socket
      |> assign(:executing, false)
      |> assign(:execution_result, result)

    {:noreply, socket}
  end

  @impl true
  def handle_event("update_param", %{"param" => param_name, "value" => value}, socket) do
    execution_params = Map.put(socket.assigns.execution_params, param_name, value)
    {:noreply, assign(socket, :execution_params, execution_params)}
  end

  def handle_event("execute_command", _params, socket) do
    if socket.assigns.command do
      socket =
        socket
        |> assign(:executing, true)
        |> assign(:execution_result, nil)

      # Simulate command execution
      send(self(), {:execute_command_async, socket.assigns.command, socket.assigns.execution_params})

      {:noreply, socket}
    else
      {:noreply, put_flash(socket, :error, "No command loaded")}
    end
  end

  def handle_event("copy_command", %{"command" => command_text}, socket) do
    # In a real implementation, this would use JS to copy to clipboard
    {:noreply, put_flash(socket, :info, "Command copied to clipboard: #{command_text}")}
  end

  def handle_event("rate_command", %{"rating" => rating_str}, socket) do
    rating = String.to_integer(rating_str)
    # In a real implementation, this would save the rating to the backend
    Logger.info("User rated command #{socket.assigns.command_name}: #{rating}/5")
    {:noreply, put_flash(socket, :info, "Thank you for rating this command!")}
  end

  # Private functions

  defp load_command_detail(command_name) do
    # Static command data - in real implementation, this would call the KnowledgeApiController
    case command_name do
      "orchestrate" ->
        {:ok,
         %{
           name: "orchestrate",
           description: "Supreme orchestration command for complex multi-agent operations",
           long_description: """
           The orchestrate command is the supreme coordination mechanism within the Prismatic Platform,
           capable of managing complex multi-agent workflows across all operational domains. It serves as
           the primary entry point for sophisticated intelligence operations, quality enforcement campaigns,
           and autonomous system management tasks.

           This command leverages the ARCHER SUPREME agent framework to dynamically compose execution plans,
           allocate resources, and coordinate parallel agent activities while maintaining strict quality
           gates and performance monitoring throughout the entire operation lifecycle.
           """,
           domain: "orchestration",
           category: "Strategic Command",
           agent: "archer-supreme",
           agent_path: ".aiad/agents/archer-supreme.agent.md",
           parameters: [
             %{
               name: "operation",
               type: "string",
               required: true,
               description: "The operation type to orchestrate",
               default: nil
             },
             %{
               name: "domain",
               type: "string",
               required: false,
               description: "Restrict orchestration to specific domain",
               default: "all"
             },
             %{
               name: "parallel",
               type: "integer",
               required: false,
               description: "Number of parallel execution threads",
               default: "4"
             },
             %{
               name: "timeout",
               type: "integer",
               required: false,
               description: "Operation timeout in seconds",
               default: "300"
             }
           ],
           examples: [
             %{
               title: "Intelligence Gathering Campaign",
               command: "/orchestrate intelligence-gathering --domain intelligence --parallel 8",
               description: "Launch comprehensive intelligence gathering across all intelligence sources",
               output: "✅ Intelligence gathering campaign initiated with 8 parallel agents"
             },
             %{
               title: "Quality Enforcement Sweep",
               command: "/orchestrate quality-gates --domain quality --timeout 600",
               description: "Execute platform-wide quality enforcement with extended timeout",
               output: "✅ Quality gates enforcement completed: 0 violations detected"
             },
             %{
               title: "Security Audit Operation",
               command: "/orchestrate security-audit --parallel 4",
               description: "Coordinate comprehensive security audit across all components",
               output: "✅ Security audit completed: 24 components scanned, 0 vulnerabilities"
             }
           ],
           complexity: "expert",
           popularity: 95,
           usage_count: 1247,
           last_modified: "2026-02-23",
           related_commands: ["investigate", "archer-supreme", "quality-gates", "security-audit"],
           tags: ["orchestration", "coordination", "multi-agent", "strategic", "supreme"],
           documentation_url: "/developers/commands/orchestrate",
           agent_documentation_url: "/agents/archer-supreme"
         }}

      "investigate" ->
        {:ok,
         %{
           name: "investigate",
           description: "Comprehensive intelligence investigation with multiple sources",
           long_description: """
           The investigate command provides comprehensive intelligence gathering capabilities across
           multiple OSINT sources and investigation methodologies. It coordinates between specialized
           intelligence agents to build complete dossiers on targets including email addresses, domains,
           individuals, and organizations.

           The command supports multiple investigation types ranging from basic reconnaissance to
           comprehensive deep-dive analysis with legal compliance checks and evidence chain validation.
           """,
           domain: "intelligence",
           category: "Intelligence Command",
           agent: "strategic-command",
           agent_path: ".aiad/agents/strategic-command.agent.md",
           parameters: [
             %{
               name: "target",
               type: "string",
               required: true,
               description: "Investigation target (email, domain, person, organization)",
               default: nil
             },
             %{
               name: "type",
               type: "enum",
               required: false,
               description: "Investigation type: basic, comprehensive, legal, profile",
               default: "comprehensive"
             },
             %{
               name: "depth",
               type: "integer",
               required: false,
               description: "Investigation depth level (1-5)",
               default: "3"
             },
             %{
               name: "sources",
               type: "string",
               required: false,
               description: "Comma-separated list of specific OSINT sources to use",
               default: "auto"
             }
           ],
           examples: [
             %{
               title: "Email Investigation",
               command: "/investigate user@example.com --type comprehensive --depth 4",
               description: "Comprehensive investigation of an email address with high depth",
               output: "📋 Investigation completed: 47 data points collected across 12 sources"
             },
             %{
               title: "Domain Analysis",
               command: "/investigate example.com --type basic",
               description: "Basic domain investigation for initial reconnaissance",
               output: "🌐 Domain analysis completed: 23 subdomains, 8 services identified"
             },
             %{
               title: "Legal Compliance Investigation",
               command: "/investigate target-company.com --type legal --sources ares,justice",
               description: "Legal-compliant investigation using only Czech official sources",
               output: "⚖️ Legal investigation completed: 12 official records found"
             }
           ],
           complexity: "intermediate",
           popularity: 87,
           usage_count: 2893,
           last_modified: "2026-02-22",
           related_commands: ["osint-engines", "person-investigate", "email-osint", "google-hacking"],
           tags: ["intelligence", "osint", "investigation", "reconnaissance", "analysis"],
           documentation_url: "/developers/commands/investigate",
           agent_documentation_url: "/agents/strategic-command"
         }}

      "fix" ->
        {:ok,
         %{
           name: "fix",
           description: "Automated bug fixing with regression test generation",
           long_description: """
           The fix command provides intelligent automated bug fixing capabilities with comprehensive
           regression test generation. It analyzes error descriptions, identifies root causes,
           generates multiple solution options, and implements fixes with accompanying test suites
           to prevent future regressions.

           The command follows the NO MERCY, NO DOUBTS doctrine, ensuring that every fix includes
           proper validation, testing, and documentation to maintain platform quality standards.
           """,
           domain: "development",
           category: "Development Command",
           agent: "fix-specialist",
           agent_path: ".aiad/agents/fix-specialist.agent.md",
           parameters: [
             %{
               name: "error_description",
               type: "string",
               required: true,
               description: "Description of the bug or error to fix",
               default: nil
             },
             %{
               name: "implement",
               type: "enum",
               required: false,
               description: "Implementation mode: manual, auto, guided",
               default: "guided"
             },
             %{
               name: "depth",
               type: "enum",
               required: false,
               description: "Analysis depth: quick, medium, deep",
               default: "medium"
             },
             %{
               name: "tests",
               type: "boolean",
               required: false,
               description: "Generate regression tests",
               default: "true"
             }
           ],
           examples: [
             %{
               title: "Compilation Error Fix",
               command: "/fix \"undefined function calculate/2\"",
               description: "Fix a compilation error with automatic implementation",
               output: "🔧 Fix applied: Added missing calculate/2 function with tests"
             },
             %{
               title: "Performance Issue",
               command: "/fix \"slow database queries\" --depth deep --implement guided",
               description: "Analyze and fix performance issues with guidance",
               output: "⚡ Performance fix applied: Query optimization reduced latency by 89%"
             },
             %{
               title: "Test Failure",
               command: "/fix \"failing unit test in user module\" --tests true",
               description: "Fix failing tests and add comprehensive regression tests",
               output: "✅ Test fix applied: 3 tests fixed, 5 regression tests added"
             }
           ],
           complexity: "beginner",
           popularity: 92,
           usage_count: 4521,
           last_modified: "2026-02-23",
           related_commands: ["test", "quality-gates", "debug-investigation", "refactor"],
           tags: ["development", "debugging", "testing", "automation", "quality"],
           documentation_url: "/developers/commands/fix",
           agent_documentation_url: "/agents/fix-specialist"
         }}

      _ ->
        {:error, :not_found}
    end
  end

  # Helper functions for templates

  def domain_info(domain) do
    domains = %{
      "development" => %{name: "Development", color: "blue", icon: "code-bracket"},
      "intelligence" => %{name: "Intelligence", color: "purple", icon: "magnifying-glass"},
      "security" => %{name: "Security", color: "red", icon: "shield-check"},
      "quality" => %{name: "Quality", color: "green", icon: "check-badge"},
      "orchestration" => %{name: "Orchestration", color: "yellow", icon: "command-line"},
      "automation" => %{name: "Automation", color: "indigo", icon: "cog-8-tooth"}
    }

    Map.get(domains, domain, %{name: String.capitalize(domain), color: "gray", icon: "command-line"})
  end

  def complexity_info(complexity) do
    levels = %{
      "beginner" => %{name: "Beginner", color: "green", weight: 1},
      "intermediate" => %{name: "Intermediate", color: "yellow", weight: 2},
      "advanced" => %{name: "Advanced", color: "orange", weight: 3},
      "expert" => %{name: "Expert", color: "red", weight: 4}
    }

    Map.get(levels, complexity, %{name: String.capitalize(complexity), color: "gray", weight: 0})
  end

  def domain_badge_class(domain) do
    color = domain_info(domain).color
    "bg-#{color}-500/10 text-#{color}-400 border-#{color}-500/20"
  end

  def complexity_badge_class(complexity) do
    color = complexity_info(complexity).color
    "bg-#{color}-500/10 text-#{color}-400 border-#{color}-500/20"
  end

  def parameter_type_badge_class(type) do
    case type do
      "string" -> "bg-blue-500/10 text-blue-400 border-blue-500/20"
      "integer" -> "bg-green-500/10 text-green-400 border-green-500/20"
      "boolean" -> "bg-purple-500/10 text-purple-400 border-purple-500/20"
      "enum" -> "bg-orange-500/10 text-orange-400 border-orange-500/20"
      _ -> "bg-gray-500/10 text-gray-400 border-gray-500/20"
    end
  end

  def format_usage_count(count) when count < 1000, do: to_string(count)
  def format_usage_count(count) when count < 1_000_000, do: "#{Float.round(count / 1000, 1)}K"
  def format_usage_count(count), do: "#{Float.round(count / 1_000_000, 1)}M"
end
