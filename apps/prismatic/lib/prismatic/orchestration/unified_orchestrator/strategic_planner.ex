defmodule Prismatic.Orchestration.UnifiedOrchestrator.StrategicPlanner do
  @moduledoc """
  Strategic planning phase - Intelligence, requirements, solution design.

  Executes high-level strategic planning:
  - Intelligence gathering
  - Requirements architecture
  - Solution design
  - Risk assessment
  """

  require Logger

  @type strategic_plan :: %{
          intelligence: map(),
          requirements: map(),
          solution: map(),
          risks: [map()],
          ready_for_tactical: boolean()
        }

  @doc """
  Create strategic plan for mission.

  ## Examples

      iex> StrategicPlanner.plan(analysis)
      {:ok, %{
        intelligence: %{...},
        requirements: %{...},
        solution: %{...},
        risks: [...],
        ready_for_tactical: true
      }}
  """
  @spec plan(map()) :: {:ok, strategic_plan()} | {:error, term()}
  def plan(analysis) do
    Logger.info("📊 Creating strategic plan...")

    plan = %{
      intelligence: gather_intelligence(analysis),
      requirements: architect_requirements(analysis),
      solution: design_solution(analysis),
      risks: assess_risks(analysis),
      ready_for_tactical: true
    }

    log_plan_summary(plan)

    {:ok, plan}
  end

  ## Private Functions

  defp gather_intelligence(analysis) do
    %{
      mission_scope: analysis.scope,
      affected_domains: analysis.domains,
      required_capabilities: analysis.required_capabilities,
      dependencies: analysis.dependencies,
      complexity: analysis.complexity_score,
      gathered_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp architect_requirements(analysis) do
    functional_requirements = build_functional_requirements(analysis)
    non_functional_requirements = build_non_functional_requirements(analysis)
    constraints = identify_constraints(analysis)

    %{
      functional: functional_requirements,
      non_functional: non_functional_requirements,
      constraints: constraints,
      priority_matrix: build_priority_matrix(analysis)
    }
  end

  defp build_functional_requirements(analysis) do
    # Generate functional requirements based on domains and capabilities
    analysis.domains
    |> Enum.map(fn domain ->
      %{
        domain: domain,
        requirements: domain_requirements(domain, analysis.required_capabilities)
      }
    end)
  end

  defp domain_requirements(domain, capabilities) do
    base_reqs = base_domain_requirements(domain)

    capability_reqs =
      capabilities
      |> Enum.filter(&capability_applies_to_domain?(&1, domain))
      |> Enum.map(&capability_requirement/1)

    base_reqs ++ capability_reqs
  end

  defp base_domain_requirements(:storage) do
    ["Unified storage interface", "Data persistence", "Migration support"]
  end

  defp base_domain_requirements(:web) do
    ["LiveView interface", "Real-time updates", "Responsive design"]
  end

  defp base_domain_requirements(:backend) do
    ["API endpoints", "Business logic", "Data validation"]
  end

  defp base_domain_requirements(:osint) do
    ["Intelligence gathering", "Data enrichment", "Report generation"]
  end

  defp base_domain_requirements(:analytics) do
    ["Metrics collection", "Dashboard visualization", "Trend analysis"]
  end

  defp base_domain_requirements(_domain) do
    ["Core functionality", "Error handling", "Logging"]
  end

  defp capability_applies_to_domain?("real_time", domain) when domain in [:web, :analytics],
    do: true

  defp capability_applies_to_domain?("search", :storage), do: true
  defp capability_applies_to_domain?("api", domain) when domain in [:backend, :web], do: true
  defp capability_applies_to_domain?(_, _), do: false

  defp capability_requirement("real_time"), do: "WebSocket/PubSub integration"
  defp capability_requirement("search"), do: "Full-text search capability"
  defp capability_requirement("api"), do: "RESTful API design"
  defp capability_requirement(_), do: "Feature implementation"

  defp build_non_functional_requirements(analysis) do
    %{
      performance: performance_requirements(analysis),
      security: security_requirements(analysis),
      scalability: scalability_requirements(analysis),
      maintainability: maintainability_requirements(analysis)
    }
  end

  defp performance_requirements(analysis) do
    if :performance in analysis.domains do
      ["Response time < 100ms", "Throughput > 1000 req/s", "Resource optimization"]
    else
      ["Acceptable response times", "Resource efficiency"]
    end
  end

  defp security_requirements(analysis) do
    if analysis.risk_level in [:high, :critical] do
      ["Authentication required", "Authorization checks", "Audit logging", "Data encryption"]
    else
      ["Basic authentication", "Input validation"]
    end
  end

  defp scalability_requirements(analysis) do
    if analysis.scope == :platform_wide do
      ["Horizontal scaling", "Load balancing", "Distributed architecture"]
    else
      ["Vertical scaling support"]
    end
  end

  defp maintainability_requirements(_analysis) do
    ["Comprehensive tests", "Clear documentation", "Code quality standards"]
  end

  defp identify_constraints(analysis) do
    %{
      time: "Estimated #{analysis.estimated_duration_hours} hours",
      resources: "Agent teams available",
      technical: analysis.dependencies,
      risk_level: analysis.risk_level
    }
  end

  defp build_priority_matrix(analysis) do
    %{
      critical: critical_priorities(analysis),
      high: high_priorities(analysis),
      medium: medium_priorities(analysis),
      low: low_priorities(analysis)
    }
  end

  defp critical_priorities(analysis) do
    if analysis.risk_level == :critical do
      ["Security", "Data integrity", "Backup/Recovery"]
    else
      []
    end
  end

  defp high_priorities(analysis) do
    priorities = ["Core functionality", "Testing"]

    if analysis.risk_level in [:high, :critical] do
      priorities ++ ["Security review"]
    else
      priorities
    end
  end

  defp medium_priorities(_analysis) do
    ["Documentation", "Performance optimization", "Code review"]
  end

  defp low_priorities(_analysis) do
    ["UI polish", "Additional features"]
  end

  defp design_solution(analysis) do
    %{
      architecture_decisions: make_architecture_decisions(analysis),
      technology_stack: select_technology_stack(analysis),
      integration_points: identify_integration_points(analysis),
      deployment_strategy: plan_deployment_strategy(analysis)
    }
  end

  defp make_architecture_decisions(analysis) do
    decisions = []

    decisions =
      if :storage in analysis.domains do
        decisions ++
          [
            %{
              decision: "Use unified storage interface",
              rationale: "Provides flexibility and maintainability",
              alternatives: ["Direct database access"],
              selected: "Unified interface"
            }
          ]
      else
        decisions
      end

    decisions =
      if :web in analysis.domains do
        decisions ++
          [
            %{
              decision: "Use Phoenix LiveView",
              rationale: "Real-time updates without JavaScript complexity",
              alternatives: ["React", "Vue.js"],
              selected: "LiveView"
            }
          ]
      else
        decisions
      end

    decisions
  end

  defp select_technology_stack(analysis) do
    %{
      backend: select_backend_stack(analysis.domains),
      frontend: select_frontend_stack(analysis.domains),
      storage: select_storage_stack(analysis.domains),
      infrastructure: select_infrastructure_stack(analysis.scope)
    }
  end

  defp select_backend_stack(domains) do
    stack = ["Elixir", "Phoenix"]

    if :osint in domains do
      stack ++ ["Custom OSINT libraries"]
    else
      stack
    end
  end

  defp select_frontend_stack(domains) do
    if :web in domains do
      ["Phoenix LiveView", "TailwindCSS", "Flowbite", "Alpine.js"]
    else
      []
    end
  end

  defp select_storage_stack(domains) do
    stack = []

    stack = if :storage in domains, do: stack ++ ["PostgreSQL", "ETS"], else: stack
    stack = if :search in domains, do: stack ++ ["Meilisearch"], else: stack
    stack
  end

  defp select_infrastructure_stack(scope) do
    if scope == :platform_wide do
      ["Fly.io", "GitLab CI/CD", "Docker"]
    else
      ["Standard deployment"]
    end
  end

  defp identify_integration_points(analysis) do
    analysis.domains
    |> Enum.map(fn domain ->
      %{
        domain: domain,
        interfaces: domain_interfaces(domain),
        protocols: domain_protocols(domain)
      }
    end)
  end

  defp domain_interfaces(:storage), do: ["PrismaticStorage API", "Adapter interface"]
  defp domain_interfaces(:web), do: ["LiveView", "REST API"]
  defp domain_interfaces(:backend), do: ["Phoenix.Context", "GenServer"]
  defp domain_interfaces(:osint), do: ["Investigation API", "Blackboard"]
  defp domain_interfaces(_), do: ["Standard interfaces"]

  defp domain_protocols(:storage), do: ["CRUD operations", "Streaming"]
  defp domain_protocols(:web), do: ["HTTP", "WebSocket"]
  defp domain_protocols(:osint), do: ["Agent protocol", "MCP"]
  defp domain_protocols(_), do: ["Standard protocols"]

  defp plan_deployment_strategy(analysis) do
    %{
      strategy: deployment_type(analysis),
      phases: deployment_phases(analysis),
      rollback_plan: "Automatic rollback on failure"
    }
  end

  defp deployment_type(analysis) do
    if analysis.risk_level in [:high, :critical] do
      "Blue-green deployment with canary testing"
    else
      "Standard deployment with health checks"
    end
  end

  defp deployment_phases(analysis) do
    if analysis.scope == :platform_wide do
      ["Development", "Staging", "Canary", "Production"]
    else
      ["Development", "Production"]
    end
  end

  defp assess_risks(analysis) do
    risks = []

    risks =
      if analysis.risk_level in [:high, :critical] do
        risks ++
          [
            %{
              type: :critical,
              description: "High-risk operation",
              mitigation: "Comprehensive testing and gradual rollout",
              probability: :medium,
              impact: :high
            }
          ]
      else
        risks
      end

    risks =
      if analysis.scope == :platform_wide do
        risks ++
          [
            %{
              type: :operational,
              description: "Platform-wide impact",
              mitigation: "Phased deployment with rollback capability",
              probability: :low,
              impact: :critical
            }
          ]
      else
        risks
      end

    if risks == [] do
      [
        %{
          type: :standard,
          description: "Standard development risks",
          mitigation: "Testing and code review",
          probability: :low,
          impact: :medium
        }
      ]
    else
      risks
    end
  end

  defp log_plan_summary(plan) do
    Logger.info("   Requirements: #{map_size(plan.requirements)} categories")
    Logger.info("   Architecture Decisions: #{length(plan.solution.architecture_decisions)}")
    Logger.info("   Integration Points: #{length(plan.solution.integration_points)}")
    Logger.info("   Risks: #{length(plan.risks)}")
  end
end
