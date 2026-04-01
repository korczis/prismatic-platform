defmodule PrismaticWeb.AgentDiscoveryTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.AgentDiscovery

  @base_case_data %{
    subject: "TestCorp s.r.o.",
    subject_type: :organization,
    type: "due_diligence",
    priority: :normal,
    keywords: ["fintech"],
    findings: []
  }

  # ---------------------------------------------------------------------------
  # recommend_agents/2
  # ---------------------------------------------------------------------------

  describe "recommend_agents/2" do
    test "returns a non-empty list for standard case data" do
      results = AgentDiscovery.recommend_agents(@base_case_data)

      assert is_list(results)
      refute Enum.empty?(results)
    end

    test "every returned agent has a relevance_score field" do
      results = AgentDiscovery.recommend_agents(@base_case_data)

      for agent <- results do
        assert Map.has_key?(agent, :relevance_score),
               "Agent #{agent.agent_id} missing :relevance_score"

        assert is_float(agent.relevance_score) or is_integer(agent.relevance_score)
        assert agent.relevance_score >= 0.0
        assert agent.relevance_score <= 1.0
      end
    end

    test "results are sorted by relevance_score descending" do
      results = AgentDiscovery.recommend_agents(@base_case_data)
      scores = Enum.map(results, & &1.relevance_score)

      assert scores == Enum.sort(scores, :desc)
    end

    test "respects the :limit option" do
      results_3 = AgentDiscovery.recommend_agents(@base_case_data, limit: 3)
      results_1 = AgentDiscovery.recommend_agents(@base_case_data, limit: 1)

      assert length(results_3) == 3
      assert length(results_1) == 1
    end

    test "default limit is 10" do
      results = AgentDiscovery.recommend_agents(@base_case_data)

      assert length(results) <= 10
    end

    test "respects the :category filter option" do
      results = AgentDiscovery.recommend_agents(@base_case_data, category: :financial)

      for agent <- results do
        assert agent.category == :financial
      end
    end

    test "respects the :min_confidence filter option" do
      results = AgentDiscovery.recommend_agents(@base_case_data, min_confidence: 0.9)

      for agent <- results do
        assert agent.confidence >= 0.9
      end
    end

    test "respects the :max_execution_time filter option" do
      results = AgentDiscovery.recommend_agents(@base_case_data, max_execution_time: 20)

      for agent <- results do
        # Parse the max from "X-Y minutes" format
        [_, _min_str, max_str] = Regex.run(~r/(\d+)-(\d+)\s*minutes?/, agent.execution_time)
        max_minutes = String.to_integer(max_str)

        assert max_minutes <= 20,
               "Agent #{agent.agent_id} has execution time #{agent.execution_time} exceeding 20 minutes"
      end
    end

    test "each agent has required structural keys" do
      results = AgentDiscovery.recommend_agents(@base_case_data)

      required_keys = [:agent_id, :name, :category, :capabilities, :description, :execution_time]

      for agent <- results do
        for key <- required_keys do
          assert Map.has_key?(agent, key),
                 "Agent #{agent.agent_id} missing required key #{inspect(key)}"
        end
      end
    end

    test "works with minimal case data" do
      minimal = %{subject: "Unknown"}
      results = AgentDiscovery.recommend_agents(minimal)

      assert is_list(results)
      refute Enum.empty?(results)
    end

    test "works with person subject type" do
      person_case = %{@base_case_data | subject: "Jan Novak", subject_type: :person}
      results = AgentDiscovery.recommend_agents(person_case)

      assert is_list(results)
      refute Enum.empty?(results)
    end

    test "works with domain subject type" do
      domain_case = %{@base_case_data | subject: "example.com", subject_type: :domain}
      results = AgentDiscovery.recommend_agents(domain_case)

      assert is_list(results)
      refute Enum.empty?(results)
    end
  end

  # ---------------------------------------------------------------------------
  # get_agents_by_category/1
  # ---------------------------------------------------------------------------

  describe "get_agents_by_category/1" do
    test "returns all agents when category is :all" do
      all_agents = AgentDiscovery.get_agents_by_category(:all)

      assert is_list(all_agents)
      # The module defines 22 agents in get_all_agents/0
      assert length(all_agents) >= 10
    end

    test "returns all agents when called with no argument (default :all)" do
      default_agents = AgentDiscovery.get_agents_by_category()
      all_agents = AgentDiscovery.get_agents_by_category(:all)

      assert length(default_agents) == length(all_agents)
    end

    test "returns only financial agents for :financial category" do
      financial_agents = AgentDiscovery.get_agents_by_category(:financial)

      refute Enum.empty?(financial_agents)

      for agent <- financial_agents do
        assert agent.category == :financial,
               "Expected :financial category, got #{inspect(agent.category)} for #{agent.agent_id}"
      end
    end

    test "returns only OSINT agents for :osint category" do
      osint_agents = AgentDiscovery.get_agents_by_category(:osint)

      refute Enum.empty?(osint_agents)

      for agent <- osint_agents do
        assert agent.category == :osint
      end
    end

    test "returns only risk agents for :risk category" do
      risk_agents = AgentDiscovery.get_agents_by_category(:risk)

      refute Enum.empty?(risk_agents)

      for agent <- risk_agents do
        assert agent.category == :risk
      end
    end

    test "returns only legal agents for :legal category" do
      legal_agents = AgentDiscovery.get_agents_by_category(:legal)

      refute Enum.empty?(legal_agents)

      for agent <- legal_agents do
        assert agent.category == :legal
      end
    end

    test "returns only technical agents for :technical category" do
      technical_agents = AgentDiscovery.get_agents_by_category(:technical)

      refute Enum.empty?(technical_agents)

      for agent <- technical_agents do
        assert agent.category == :technical
      end
    end

    test "returns only coordination agents for :coordination category" do
      coordination_agents = AgentDiscovery.get_agents_by_category(:coordination)

      refute Enum.empty?(coordination_agents)

      for agent <- coordination_agents do
        assert agent.category == :coordination
      end
    end

    test "returns only security agents for :security category" do
      security_agents = AgentDiscovery.get_agents_by_category(:security)

      refute Enum.empty?(security_agents)

      for agent <- security_agents do
        assert agent.category == :security
      end
    end

    test "returns only investigation agents for :investigation category" do
      investigation_agents = AgentDiscovery.get_agents_by_category(:investigation)

      refute Enum.empty?(investigation_agents)

      for agent <- investigation_agents do
        assert agent.category == :investigation
      end
    end

    test "returns empty list for nonexistent category" do
      result = AgentDiscovery.get_agents_by_category(:nonexistent)

      assert result == []
    end

    test "results are sorted alphabetically by name" do
      agents = AgentDiscovery.get_agents_by_category(:all)
      names = Enum.map(agents, & &1.name)

      assert names == Enum.sort(names)
    end

    test "category-filtered agents are a subset of :all agents" do
      all_ids = :all |> AgentDiscovery.get_agents_by_category() |> MapSet.new(& &1.agent_id)
      financial_ids = :financial |> AgentDiscovery.get_agents_by_category() |> MapSet.new(& &1.agent_id)

      assert MapSet.subset?(financial_ids, all_ids)
    end
  end

  # ---------------------------------------------------------------------------
  # search_agents/2
  # ---------------------------------------------------------------------------

  describe "search_agents/2" do
    test "finds agents by name substring" do
      results = AgentDiscovery.search_agents("Financial Intelligence")

      refute Enum.empty?(results)

      assert Enum.any?(results, fn agent ->
               agent.agent_id == "business-financial-intelligence-commander"
             end)
    end

    test "finds agents by keyword" do
      results = AgentDiscovery.search_agents("osint")

      refute Enum.empty?(results)

      for agent <- results do
        name_match = String.contains?(String.downcase(agent.name), "osint")
        desc_match = String.contains?(String.downcase(agent.description), "osint")

        keyword_match =
          Enum.any?(agent.keywords, &String.contains?(String.downcase(&1), "osint"))

        capability_match =
          Enum.any?(agent.capabilities, &String.contains?(String.downcase(&1), "osint"))

        assert name_match or desc_match or keyword_match or capability_match
      end
    end

    test "finds agents by capability string" do
      results = AgentDiscovery.search_agents("financial_analysis")

      refute Enum.empty?(results)

      assert Enum.any?(results, fn agent ->
               "financial_analysis" in agent.capabilities
             end)
    end

    test "search is case insensitive" do
      results_lower = AgentDiscovery.search_agents("financial")
      results_upper = AgentDiscovery.search_agents("FINANCIAL")
      results_mixed = AgentDiscovery.search_agents("Financial")

      lower_ids = MapSet.new(results_lower, & &1.agent_id)
      upper_ids = MapSet.new(results_upper, & &1.agent_id)
      mixed_ids = MapSet.new(results_mixed, & &1.agent_id)

      assert MapSet.equal?(lower_ids, upper_ids)
      assert MapSet.equal?(lower_ids, mixed_ids)
    end

    test "returns empty list for nonsensical query" do
      results = AgentDiscovery.search_agents("xyzzy_nonexistent_zzzq_42")

      assert results == []
    end

    test "respects :limit option" do
      results = AgentDiscovery.search_agents("risk", limit: 2)

      assert length(results) <= 2
    end

    test "default limit is 20" do
      results = AgentDiscovery.search_agents("a")

      assert length(results) <= 20
    end

    test "prioritises name matches over description and capability matches" do
      results = AgentDiscovery.search_agents("cyber")

      if length(results) > 1 do
        first = hd(results)
        # The Cyber Security Analyst has "Cyber" in its name, so it should rank first
        assert String.contains?(String.downcase(first.name), "cyber")
      end
    end

    test "finds agents by description content" do
      results = AgentDiscovery.search_agents("valuation modeling")

      refute Enum.empty?(results)

      assert Enum.any?(results, fn agent ->
               agent.agent_id == "ma-financial-analyst"
             end)
    end
  end

  # ---------------------------------------------------------------------------
  # filter_by_capabilities/2
  # ---------------------------------------------------------------------------

  describe "filter_by_capabilities/2" do
    test "returns OSINT-capable agents for :osint category" do
      results = AgentDiscovery.filter_by_capabilities(:osint)

      refute Enum.empty?(results)

      osint_capabilities = [
        "multi_engine_search",
        "dns_intelligence",
        "whois_lookup",
        "ssl_analysis",
        "comprehensive_osint",
        "target_profiling",
        "source_validation",
        "email_verification",
        "breach_analysis",
        "communication_patterns",
        "social_analysis",
        "network_mapping",
        "digital_profiling",
        "identity_verification",
        "footprint_analysis"
      ]

      for agent <- results do
        has_osint_cap = Enum.any?(agent.capabilities, &(&1 in osint_capabilities))

        assert has_osint_cap,
               "Agent #{agent.agent_id} has no OSINT capabilities: #{inspect(agent.capabilities)}"
      end
    end

    test "returns investigation-capable agents for :investigation category" do
      results = AgentDiscovery.filter_by_capabilities(:investigation)

      refute Enum.empty?(results)

      investigation_capabilities = [
        "deep_investigation",
        "evidence_correlation",
        "case_analysis",
        "pattern_detection",
        "anomaly_detection",
        "behavioral_analysis",
        "timeline_reconstruction"
      ]

      for agent <- results do
        has_cap = Enum.any?(agent.capabilities, &(&1 in investigation_capabilities))
        assert has_cap
      end
    end

    test "returns analysis-capable agents for :analysis category" do
      results = AgentDiscovery.filter_by_capabilities(:analysis)

      refute Enum.empty?(results)
    end

    test "returns intelligence-capable agents for :intelligence category" do
      results = AgentDiscovery.filter_by_capabilities(:intelligence)

      refute Enum.empty?(results)
    end

    test "returns security-capable agents for :security category" do
      results = AgentDiscovery.filter_by_capabilities(:security)

      refute Enum.empty?(results)

      security_capabilities = [
        "security_assessment",
        "vulnerability_analysis",
        "attack_surface_mapping",
        "cyber_risk_assessment",
        "infrastructure_review",
        "compliance_review"
      ]

      for agent <- results do
        has_cap = Enum.any?(agent.capabilities, &(&1 in security_capabilities))
        assert has_cap
      end
    end

    test "returns empty list for unknown capability category" do
      results = AgentDiscovery.filter_by_capabilities(:nonexistent_capability)

      assert results == []
    end

    test "results are ranked by number of matching capabilities descending" do
      results = AgentDiscovery.filter_by_capabilities(:osint)

      if length(results) > 1 do
        osint_caps =
          MapSet.new([
            "multi_engine_search",
            "dns_intelligence",
            "whois_lookup",
            "ssl_analysis",
            "comprehensive_osint",
            "target_profiling",
            "source_validation",
            "email_verification",
            "breach_analysis",
            "communication_patterns",
            "social_analysis",
            "network_mapping",
            "digital_profiling",
            "identity_verification",
            "footprint_analysis"
          ])

        match_counts =
          Enum.map(results, fn agent ->
            Enum.count(agent.capabilities, &MapSet.member?(osint_caps, &1))
          end)

        assert match_counts == Enum.sort(match_counts, :desc)
      end
    end

    test "respects :limit option" do
      results = AgentDiscovery.filter_by_capabilities(:osint, limit: 2)

      assert length(results) <= 2
    end
  end

  # ---------------------------------------------------------------------------
  # capability_categories/0
  # ---------------------------------------------------------------------------

  describe "capability_categories/0" do
    test "returns a map" do
      categories = AgentDiscovery.capability_categories()

      assert is_map(categories)
    end

    test "contains all expected top-level keys" do
      categories = AgentDiscovery.capability_categories()
      expected_keys = [:osint, :investigation, :analysis, :intelligence, :security]

      for key <- expected_keys do
        assert Map.has_key?(categories, key),
               "Missing expected capability category: #{inspect(key)}"
      end
    end

    test "each category has :label and :description fields" do
      categories = AgentDiscovery.capability_categories()

      for {key, value} <- categories do
        assert Map.has_key?(value, :label),
               "Category #{inspect(key)} missing :label"

        assert Map.has_key?(value, :description),
               "Category #{inspect(key)} missing :description"

        assert is_binary(value.label)
        assert is_binary(value.description)
      end
    end

    test "labels are non-empty strings" do
      categories = AgentDiscovery.capability_categories()

      for {_key, value} <- categories do
        assert String.length(value.label) > 0
        assert String.length(value.description) > 0
      end
    end
  end

  # ---------------------------------------------------------------------------
  # get_agent_details/1
  # ---------------------------------------------------------------------------

  describe "get_agent_details/1" do
    test "returns {:ok, map} for a known agent" do
      assert {:ok, agent} = AgentDiscovery.get_agent_details("osint-engines-specialist")

      assert agent.agent_id == "osint-engines-specialist"
      assert agent.name == "OSINT Engines Specialist"
      assert agent.category == :osint
    end

    test "returned details include enriched fields" do
      assert {:ok, agent} = AgentDiscovery.get_agent_details("business-financial-intelligence-commander")

      # enrich_agent_details adds these fields
      assert Map.has_key?(agent, :status)
      assert Map.has_key?(agent, :success_rate)
      assert Map.has_key?(agent, :average_duration)
      assert agent.status == :available
      assert is_number(agent.success_rate)
      assert is_number(agent.average_duration)
    end

    test "returns {:error, :not_found} for unknown agent ID" do
      assert {:error, :not_found} = AgentDiscovery.get_agent_details("nonexistent-agent-xyz")
    end

    test "returns {:error, :not_found} for empty string" do
      assert {:error, :not_found} = AgentDiscovery.get_agent_details("")
    end

    test "correctly computes average_duration from execution_time string" do
      # "osint-engines-specialist" has execution_time "5-15 minutes"
      assert {:ok, agent} = AgentDiscovery.get_agent_details("osint-engines-specialist")
      # average of 5 and 15 = 10.0
      assert agent.average_duration == 10.0
    end

    test "returns details for each known agent category" do
      known_agents = [
        {"business-financial-intelligence-commander", :financial},
        {"osint-engines-specialist", :osint},
        {"risk-intelligence-commander", :risk},
        {"osint-legal-economic-risk-specialist", :legal},
        {"technical-infrastructure-analyst", :technical},
        {"archer-supreme", :coordination},
        {"debug-investigation-specialist", :investigation},
        {"cyber-security-analyst", :security}
      ]

      for {agent_id, expected_category} <- known_agents do
        assert {:ok, agent} = AgentDiscovery.get_agent_details(agent_id)
        assert agent.category == expected_category
      end
    end
  end

  # ---------------------------------------------------------------------------
  # get_agent_workflows/1
  # ---------------------------------------------------------------------------

  describe "get_agent_workflows/1" do
    test "returns a non-empty list of workflow maps" do
      workflows = AgentDiscovery.get_agent_workflows(@base_case_data)

      assert is_list(workflows)
      refute Enum.empty?(workflows)
    end

    test "each workflow has required structural keys" do
      workflows = AgentDiscovery.get_agent_workflows(@base_case_data)

      required_keys = [
        :workflow_id,
        :name,
        :description,
        :estimated_duration,
        :agent_sequence,
        :parallel_groups
      ]

      for workflow <- workflows do
        for key <- required_keys do
          assert Map.has_key?(workflow, key),
                 "Workflow #{workflow[:workflow_id]} missing key #{inspect(key)}"
        end
      end
    end

    test "includes the comprehensive DD workflow" do
      workflows = AgentDiscovery.get_agent_workflows(@base_case_data)

      assert Enum.any?(workflows, fn wf -> wf.workflow_id == "comprehensive_dd" end)
    end

    test "includes the financial focus workflow" do
      workflows = AgentDiscovery.get_agent_workflows(@base_case_data)

      assert Enum.any?(workflows, fn wf -> wf.workflow_id == "financial_focus" end)
    end

    test "includes the risk assessment workflow" do
      workflows = AgentDiscovery.get_agent_workflows(@base_case_data)

      assert Enum.any?(workflows, fn wf -> wf.workflow_id == "risk_assessment" end)
    end

    test "includes the OSINT investigation workflow" do
      workflows = AgentDiscovery.get_agent_workflows(@base_case_data)

      assert Enum.any?(workflows, fn wf -> wf.workflow_id == "osint_investigation" end)
    end

    test "agent_sequence lists contain valid agent IDs" do
      workflows = AgentDiscovery.get_agent_workflows(@base_case_data)

      for workflow <- workflows do
        assert is_list(workflow.agent_sequence)
        refute Enum.empty?(workflow.agent_sequence)

        for agent_id <- workflow.agent_sequence do
          assert is_binary(agent_id)
          assert {:ok, _} = AgentDiscovery.get_agent_details(agent_id)
        end
      end
    end

    test "parallel_groups contain only agents from agent_sequence" do
      workflows = AgentDiscovery.get_agent_workflows(@base_case_data)

      for workflow <- workflows do
        sequence_set = MapSet.new(workflow.agent_sequence)

        for group <- workflow.parallel_groups do
          for agent_id <- group do
            assert MapSet.member?(sequence_set, agent_id),
                   "Parallel group agent #{agent_id} not in sequence for workflow #{workflow.workflow_id}"
          end
        end
      end
    end

    test "works with minimal case data" do
      minimal = %{subject: "Unknown"}
      workflows = AgentDiscovery.get_agent_workflows(minimal)

      assert is_list(workflows)
      refute Enum.empty?(workflows)
    end
  end

  # ---------------------------------------------------------------------------
  # Cross-function consistency
  # ---------------------------------------------------------------------------

  describe "cross-function consistency" do
    test "all agents from get_agents_by_category(:all) are findable via get_agent_details" do
      all_agents = AgentDiscovery.get_agents_by_category(:all)

      for agent <- all_agents do
        assert {:ok, details} = AgentDiscovery.get_agent_details(agent.agent_id)
        assert details.agent_id == agent.agent_id
        assert details.name == agent.name
      end
    end

    test "category-specific agents sum to all agents" do
      all = AgentDiscovery.get_agents_by_category(:all)

      categories = [:financial, :osint, :risk, :legal, :technical, :coordination, :security, :investigation]

      category_agents =
        Enum.flat_map(categories, fn cat ->
          AgentDiscovery.get_agents_by_category(cat)
        end)

      all_ids = MapSet.new(all, & &1.agent_id)
      category_ids = MapSet.new(category_agents, & &1.agent_id)

      assert MapSet.equal?(all_ids, category_ids),
             "Mismatch between :all agents and union of category agents"
    end

    test "recommend_agents returns a subset of all known agents" do
      recommended = AgentDiscovery.recommend_agents(@base_case_data, limit: 50)
      all = AgentDiscovery.get_agents_by_category(:all)

      all_ids = MapSet.new(all, & &1.agent_id)

      for agent <- recommended do
        assert MapSet.member?(all_ids, agent.agent_id)
      end
    end
  end
end
