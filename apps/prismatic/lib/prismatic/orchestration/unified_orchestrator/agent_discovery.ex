defmodule Prismatic.Orchestration.UnifiedOrchestrator.AgentDiscovery do
  @moduledoc """
  Hierarchical agent discovery and team assembly.

  Discovers and assembles agent teams based on mission requirements:
  - Strategic Team (analysts, architects, planners)
  - Tactical Teams (Alpha/Bravo/Charlie/Delta squads)
  - QA Team (mandatory quality assurance)
  - Domain Experts (specialized capabilities)
  """

  require Logger
  alias PrismaticAgents.Registry

  @type agent_teams :: %{
          strategic_team: map() | nil,
          tactical_teams: map(),
          qa_team: map(),
          domain_experts: [map()]
        }

  @doc """
  Assemble agent teams for mission.

  ## Examples

      iex> AgentDiscovery.assemble_teams(command_structure, analysis)
      %{
        strategic_team: %{commander: "strategic-command", analysts: [...], ...},
        tactical_teams: %{alpha_squad: [...], bravo_squad: [...], ...},
        qa_team: %{reviewers: [...], testers: [...]},
        domain_experts: [...]
      }
  """
  @spec assemble_teams(map(), map()) :: agent_teams()
  def assemble_teams(command_structure, analysis) do
    Logger.info("👥 Assembling agent teams...")

    teams = %{
      strategic_team: build_strategic_team(command_structure, analysis),
      tactical_teams: build_tactical_teams(analysis),
      qa_team: build_qa_team(),
      domain_experts: select_domain_experts(analysis.domains)
    }

    log_team_summary(teams)

    teams
  end

  ## Private Functions

  defp build_strategic_team(command_structure, analysis) do
    if command_structure.strategic_command do
      %{
        commander: command_structure.strategic_command,
        analysts: select_strategic_analysts(analysis),
        architects: select_architects(analysis),
        planners: select_planners(analysis)
      }
    else
      nil
    end
  end

  defp select_strategic_analysts(analysis) do
    base_analysts = ["repository-analysis-expert"]

    # Add domain-specific analysts
    domain_analysts =
      cond do
        :osint in analysis.domains -> ["intel-osint-specialist"]
        :analytics in analysis.domains -> ["analytics-intelligence-commander"]
        true -> []
      end

    base_analysts ++ domain_analysts
  end

  defp select_architects(analysis) do
    architects = []

    architects =
      if :storage in analysis.domains do
        architects ++ ["storage-core-architect"]
      else
        architects
      end

    architects =
      if :web in analysis.domains do
        architects ++ ["web-interface-supreme"]
      else
        architects
      end

    architects =
      if :backend in analysis.domains do
        architects ++ ["elixir-core-specialist"]
      else
        architects
      end

    if architects == [] do
      ["consolidation-architect"]
    else
      architects
    end
  end

  defp select_planners(analysis) do
    if analysis.scope == :platform_wide do
      ["prismatic-guru", "consolidation-architect-v2"]
    else
      ["consolidation-architect"]
    end
  end

  defp build_tactical_teams(analysis) do
    %{
      alpha_squad: build_alpha_squad(analysis),
      bravo_squad: build_bravo_squad(analysis),
      charlie_squad: build_charlie_squad(analysis),
      delta_squad: build_delta_squad(analysis)
    }
  end

  defp build_alpha_squad(analysis) do
    # Critical Operations - Storage & Database
    squad = []

    squad =
      if :storage in analysis.domains do
        squad ++ ["storage-commando", "storage-core-architect"]
      else
        squad
      end

    squad =
      if :backend in analysis.domains do
        squad ++ ["database-core-specialist"]
      else
        squad
      end

    squad
  end

  defp build_bravo_squad(analysis) do
    # Rapid Response - Web & Frontend
    squad = []

    squad =
      if :web in analysis.domains do
        squad ++ ["phoenix-liveview-specialist", "frontend-dashboard-specialist"]
      else
        squad
      end

    squad =
      if :backend in analysis.domains do
        squad ++ ["elixir-core-specialist"]
      else
        squad
      end

    squad
  end

  defp build_charlie_squad(analysis) do
    # Intelligence Operations - OSINT & Analytics
    squad = []

    squad =
      if :osint in analysis.domains do
        squad ++ ["intel-osint-specialist", "multi-engine-osint-specialist"]
      else
        squad
      end

    squad =
      if :analytics in analysis.domains do
        squad ++ ["analytics-intelligence-commander"]
      else
        squad
      end

    squad
  end

  defp build_delta_squad(analysis) do
    # Specialized Operations
    squad = []

    squad =
      if :performance in analysis.domains do
        squad ++ ["backend-performance-engineer"]
      else
        squad
      end

    squad =
      if :security in analysis.domains do
        squad ++ ["web-application-security-specialist"]
      else
        squad
      end

    squad =
      if :integration in analysis.domains do
        squad ++ ["legacy-integration-specialist"]
      else
        squad
      end

    squad
  end

  defp build_qa_team do
    %{
      reviewers: ["qa-review-specialist"],
      testers: ["qa-testing-specialist"],
      validators: []
    }
  end

  defp select_domain_experts(domains) do
    experts = []

    experts =
      if :search in domains do
        experts ++ [%{domain: :search, agent: "meilisearch-specialist"}]
      else
        experts
      end

    experts =
      if :migration in domains do
        experts ++ [%{domain: :migration, agent: "migration-orchestration-specialist"}]
      else
        experts
      end

    experts
  end

  defp log_team_summary(teams) do
    if teams.strategic_team do
      Logger.info("   Strategic Team:")
      Logger.info("     - Commander: #{teams.strategic_team.commander}")
      Logger.info("     - Analysts: #{length(teams.strategic_team.analysts)}")
      Logger.info("     - Architects: #{length(teams.strategic_team.architects)}")
      Logger.info("     - Planners: #{length(teams.strategic_team.planners)}")
    end

    Logger.info("   Tactical Teams:")
    Logger.info("     - Alpha Squad: #{length(teams.tactical_teams.alpha_squad)} agents")
    Logger.info("     - Bravo Squad: #{length(teams.tactical_teams.bravo_squad)} agents")
    Logger.info("     - Charlie Squad: #{length(teams.tactical_teams.charlie_squad)} agents")
    Logger.info("     - Delta Squad: #{length(teams.tactical_teams.delta_squad)} agents")

    Logger.info("   QA Team:")
    Logger.info("     - Reviewers: #{length(teams.qa_team.reviewers)}")
    Logger.info("     - Testers: #{length(teams.qa_team.testers)}")

    Logger.info("   Domain Experts: #{length(teams.domain_experts)}")
  end
end
