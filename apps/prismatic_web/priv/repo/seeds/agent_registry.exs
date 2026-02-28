# Agent Registry Seeds
alias PrismaticWeb.Repo
alias PrismaticWeb.Schemas.AgentExecution
alias PrismaticWeb.Schemas.AgentRegistry

# Clear existing data
Repo.delete_all(AgentExecution)
Repo.delete_all(AgentRegistry)

# Create sample agents
market_agent =
  %AgentRegistry{}
  |> AgentRegistry.changeset(%{
    agent_key: "market_intelligence_commander",
    name: "Market Intelligence Commander",
    type: "strategic_command",
    status: "active",
    version: "2.1.0",
    capabilities: %{"market_analysis" => true, "competitive_intelligence" => true},
    configuration: %{"update_frequency" => "hourly"},
    metadata: %{"deployment_date" => "2024-01-15"},
    specialization_domain: "market_intelligence",
    hierarchy_level: 1,
    total_executions: 1247,
    successful_executions: 1198,
    failed_executions: 49,
    avg_execution_time_ms: 2340.5,
    health_score: 0.96,
    last_health_check_at: DateTime.utc_now(),
    last_execution_at: DateTime.add(DateTime.utc_now(), -30, :minute)
  })
  |> Repo.insert!()

risk_agent =
  %AgentRegistry{}
  |> AgentRegistry.changeset(%{
    agent_key: "risk_assessment_specialist",
    name: "Enterprise Risk Assessment Specialist",
    type: "domain_specialist",
    status: "active",
    version: "1.8.3",
    capabilities: %{"risk_modeling" => true, "threat_assessment" => true},
    configuration: %{"risk_threshold" => 0.7},
    metadata: %{"certification" => "ISO27001_certified"},
    specialization_domain: "risk_assessment",
    hierarchy_level: 2,
    total_executions: 892,
    successful_executions: 856,
    failed_executions: 36,
    avg_execution_time_ms: 1890.2,
    health_score: 0.94,
    last_health_check_at: DateTime.utc_now(),
    last_execution_at: DateTime.add(DateTime.utc_now(), -15, :minute)
  })
  |> Repo.insert!()

financial_agent =
  %AgentRegistry{}
  |> AgentRegistry.changeset(%{
    agent_key: "financial_analyst_elite",
    name: "Elite Financial Analysis Agent",
    type: "elite_commando",
    status: "busy",
    version: "3.0.1",
    capabilities: %{"financial_modeling" => true, "revenue_forecasting" => true},
    configuration: %{"analysis_models" => ["DCF", "NPV", "IRR"]},
    metadata: %{"specialization" => "enterprise_finance"},
    specialization_domain: "financial_analysis",
    hierarchy_level: 3,
    total_executions: 2156,
    successful_executions: 2089,
    failed_executions: 67,
    avg_execution_time_ms: 3240.8,
    health_score: 0.98,
    last_health_check_at: DateTime.utc_now(),
    last_execution_at: DateTime.add(DateTime.utc_now(), -5, :minute)
  })
  |> Repo.insert!()

# Create sample executions
agents = [market_agent, risk_agent, financial_agent]

Enum.each(agents, fn agent ->
  Enum.each(1..5, fn i ->
    %AgentExecution{}
    |> AgentExecution.changeset(%{
      execution_id: "exec_#{agent.agent_key}_#{i}",
      agent_id: agent.id,
      task_type: "analysis",
      status: "completed",
      duration_ms: Enum.random(1000..3000),
      started_at: DateTime.add(DateTime.utc_now(), -i, :hour),
      completed_at: DateTime.add(DateTime.utc_now(), -i + 1, :hour)
    })
    |> Repo.insert!()
  end)
end)

IO.puts("✅ Successfully seeded 3 agents with execution data")
