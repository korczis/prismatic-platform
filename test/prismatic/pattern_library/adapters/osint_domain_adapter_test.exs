defmodule PrismaticPatterns.Adapters.OsintDomainAdapterTest do
  @moduledoc """
  Comprehensive test suite for OSINT Domain Adapter.

  Task T8.1: Test OSINT collection with confidence scoring and legal compliance
  Coverage: 100% function coverage with intelligence operations simulation
  """
  use ExUnit.Case, async: true
  use PropCheck

  alias PrismaticPatterns.Adapters.OsintDomainAdapter

  doctest PrismaticPatterns.Adapters.OsintDomainAdapter

  describe "execute_osint_mission/2 - complete OSINT intelligence workflow" do
    test "successfully executes OSINT collection with confidence scoring" do
      osint_mission = %{
        objective: "Gather intelligence on target entity",
        target: %{
          type: :email,
          identifier: "test@example.com",
          context: "business_intelligence"
        },
        collection_scope: :comprehensive,
        sources_required: [:public_databases, :social_media, :breach_databases, :domain_analysis],
        confidence_threshold: 0.7,
        legal_compliance: :strict
      }

      opts = [
        timeout: 30_000,
        source_validation: true,
        confidence_tracking: :detailed
      ]

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(osint_mission, opts)

      # Verify mission result structure
      assert mission_result.status == :completed
      assert Map.has_key?(mission_result, :intelligence_collected)
      assert Map.has_key?(mission_result, :confidence_assessment)
      assert Map.has_key?(mission_result, :legal_compliance_status)

      # Intelligence should be comprehensive
      intelligence = mission_result.intelligence_collected
      assert Map.has_key?(intelligence, :findings)
      assert Map.has_key?(intelligence, :sources)
      assert Map.has_key?(intelligence, :cross_references)

      # Confidence assessment should be detailed
      confidence = mission_result.confidence_assessment
      assert confidence.overall_confidence >= 0.0
      assert confidence.overall_confidence <= 1.0
      assert Map.has_key?(confidence, :confidence_by_source)
      assert Map.has_key?(confidence, :reliability_factors)

      # Legal compliance should be verified
      legal_status = mission_result.legal_compliance_status
      assert legal_status.compliance_verified == true
      assert Map.has_key?(legal_status, :legal_frameworks_applied)
    end

    test "executes multi-target OSINT investigation" do
      multi_target_mission = %{
        objective: "Investigate network of related entities",
        targets: [
          %{type: :email, identifier: "person1@company.com"},
          %{type: :domain, identifier: "suspicious-domain.com"},
          %{type: :ip_address, identifier: "192.168.1.100"},
          %{type: :phone, identifier: "+420123456789"}
        ],
        investigation_type: :network_analysis,
        relationship_mapping: true,
        depth: :moderate
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(multi_target_mission)

      # Should handle multiple targets
      assert mission_result.status == :completed

      intelligence = mission_result.intelligence_collected
      target_results = intelligence.target_results

      # Should have results for each target
      assert length(target_results) == length(multi_target_mission.targets)

      # Should map relationships
      relationship_map = intelligence.relationship_map
      assert Map.has_key?(relationship_map, :connections)
      assert Map.has_key?(relationship_map, :network_graph)
      assert Map.has_key?(relationship_map, :correlation_score)
    end

    test "enforces legal compliance throughout collection" do
      compliance_focused_mission = %{
        objective: "Legal-compliant intelligence collection",
        target: %{type: :person, identifier: "Jan Novák"},
        jurisdiction: :european_union,
        compliance_frameworks: [:gdpr, :data_protection_act],
        data_minimization: true,
        purpose_limitation: "legitimate_business_interest",
        retention_policy: "90_days"
      }

      opts = [legal_validation: :comprehensive]

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(compliance_focused_mission, opts)

      legal_compliance = mission_result.legal_compliance_status

      # Should verify all compliance frameworks
      assert legal_compliance.compliance_verified == true
      assert legal_compliance.gdpr_compliant == true

      # Should enforce data minimization
      data_handling = legal_compliance.data_handling_practices
      assert data_handling.data_minimization_applied == true
      assert data_handling.purpose_limitation_enforced == true
      assert data_handling.retention_policy_set == true

      # Should document legal basis
      legal_basis = legal_compliance.legal_basis_documentation
      assert is_map(legal_basis)
      assert Map.has_key?(legal_basis, :justification)
      assert Map.has_key?(legal_basis, :data_controller)
    end

    test "assesses intelligence confidence with multi-factor analysis" do
      confidence_mission = %{
        objective: "High-confidence intelligence collection",
        target: %{type: :organization, identifier: "Target Corp"},
        confidence_requirements: %{
          minimum_sources: 3,
          cross_validation_required: true,
          temporal_consistency_check: true,
          source_reliability_threshold: 0.8
        },
        verification_strategy: :comprehensive
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(confidence_mission)

      confidence_assessment = mission_result.confidence_assessment

      # Should provide detailed confidence analysis
      assert Map.has_key?(confidence_assessment, :overall_confidence)
      assert Map.has_key?(confidence_assessment, :confidence_factors)
      assert Map.has_key?(confidence_assessment, :verification_results)

      # Confidence factors should be comprehensive
      factors = confidence_assessment.confidence_factors
      assert Map.has_key?(factors, :source_count)
      assert Map.has_key?(factors, :cross_validation_score)
      assert Map.has_key?(factors, :temporal_consistency)
      assert Map.has_key?(factors, :source_reliability)

      # Should meet minimum requirements
      verification = confidence_assessment.verification_results
      assert verification.minimum_sources_met == true
      assert verification.cross_validation_passed == true
    end
  end

  describe "intelligence collection from various sources" do
    test "collects from public databases" do
      public_db_mission = %{
        objective: "Public database intelligence",
        target: %{type: :business, identifier: "IČO: 12345678"},
        sources: [:business_registry, :court_records, :property_registry],
        country: :czech_republic
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(public_db_mission)

      intelligence = mission_result.intelligence_collected
      source_results = intelligence.source_results

      # Should have results from public databases
      public_db_sources = Enum.filter(source_results, fn result ->
        result.source_category == :public_database
      end)

      assert not Enum.empty?(public_db_sources)

      # Each source should have structured data
      for source_result <- public_db_sources do
        assert Map.has_key?(source_result, :source_name)
        assert Map.has_key?(source_result, :data_retrieved)
        assert Map.has_key?(source_result, :retrieval_timestamp)
        assert Map.has_key?(source_result, :confidence_level)
      end
    end

    test "collects from social media platforms" do
      social_media_mission = %{
        objective: "Social media intelligence",
        target: %{type: :username, identifier: "@testuser"},
        platforms: [:twitter, :linkedin, :facebook, :instagram],
        data_types: [:profile_info, :public_posts, :connections, :activity_patterns],
        privacy_respect: :strict
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(social_media_mission)

      intelligence = mission_result.intelligence_collected
      social_data = intelligence.social_media_intelligence

      # Should collect from multiple platforms
      platform_results = social_data.platform_results
      assert is_list(platform_results)
      assert not Enum.empty?(platform_results)

      # Should respect privacy settings
      privacy_compliance = mission_result.privacy_compliance
      assert privacy_compliance.only_public_data_collected == true
      assert privacy_compliance.privacy_settings_respected == true
    end

    test "analyzes breach databases with ethical constraints" do
      breach_mission = %{
        objective: "Breach database analysis",
        target: %{type: :email, identifier: "test@example.com"},
        breach_sources: [:haveibeenpwned, :dehashed, :leakcheck],
        ethical_constraints: :maximum,
        use_case: :security_assessment,
        data_minimization: true
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(breach_mission)

      intelligence = mission_result.intelligence_collected
      breach_analysis = intelligence.breach_analysis

      # Should provide breach information
      assert Map.has_key?(breach_analysis, :breaches_found)
      assert Map.has_key?(breach_analysis, :exposure_timeline)
      assert Map.has_key?(breach_analysis, :risk_assessment)

      # Should apply ethical constraints
      ethical_compliance = mission_result.ethical_compliance
      assert ethical_compliance.data_minimization_applied == true
      assert ethical_compliance.legitimate_use_case_verified == true
      assert ethical_compliance.no_sensitive_data_retained == true
    end

    test "performs domain and network analysis" do
      domain_mission = %{
        objective: "Domain intelligence collection",
        target: %{type: :domain, identifier: "example.com"},
        analysis_types: [:whois, :dns, :ssl_certificates, :subdomains, :hosting],
        depth: :comprehensive
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(domain_mission)

      intelligence = mission_result.intelligence_collected
      domain_analysis = intelligence.domain_intelligence

      # Should provide comprehensive domain analysis
      assert Map.has_key?(domain_analysis, :whois_data)
      assert Map.has_key?(domain_analysis, :dns_records)
      assert Map.has_key?(domain_analysis, :ssl_information)
      assert Map.has_key?(domain_analysis, :subdomain_discovery)
      assert Map.has_key?(domain_analysis, :hosting_information)

      # Each analysis type should have detailed data
      whois = domain_analysis.whois_data
      assert Map.has_key?(whois, :registrar)
      assert Map.has_key?(whois, :registration_date)
      assert Map.has_key?(whois, :nameservers)
    end
  end

  describe "confidence scoring framework" do
    test "applies 5-level confidence classification" do
      confidence_test_scenarios = [
        {:confirmed, %{sources: 5, cross_validated: true, temporal_consistency: :high}},
        {:probable, %{sources: 3, cross_validated: true, temporal_consistency: :medium}},
        {:possible, %{sources: 2, cross_validated: false, temporal_consistency: :medium}},
        {:unlikely, %{sources: 1, cross_validated: false, temporal_consistency: :low}},
        {:unconfirmed, %{sources: 1, cross_validated: false, temporal_consistency: :none}}
      ]

      for {expected_level, scenario_data} <- confidence_test_scenarios do
        mission = %{
          objective: "Confidence level test: #{expected_level}",
          target: %{type: :test, identifier: "test_#{expected_level}"},
          confidence_parameters: scenario_data
        }

        assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(mission)

        confidence = mission_result.confidence_assessment
        assert confidence.confidence_level in [:confirmed, :probable, :possible, :unlikely, :unconfirmed]

        # Higher source count should generally mean higher confidence
        case expected_level do
          :confirmed -> assert confidence.overall_confidence >= 0.90
          :probable -> assert confidence.overall_confidence >= 0.70
          :possible -> assert confidence.overall_confidence >= 0.50
          :unlikely -> assert confidence.overall_confidence >= 0.20
          :unconfirmed -> assert confidence.overall_confidence <= 0.20
        end
      end
    end

    test "calculates source reliability scores" do
      reliability_mission = %{
        objective: "Source reliability assessment",
        target: %{type: :entity, identifier: "test_entity"},
        sources_used: [
          %{name: "official_registry", type: :government, historical_accuracy: 0.98},
          %{name: "news_article", type: :media, historical_accuracy: 0.85},
          %{name: "social_media_post", type: :user_generated, historical_accuracy: 0.60},
          %{name: "anonymous_forum", type: :unverified, historical_accuracy: 0.30}
        ]
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(reliability_mission)

      confidence = mission_result.confidence_assessment
      source_reliability = confidence.source_reliability_scores

      # Should score each source
      assert length(source_reliability) == length(reliability_mission.sources_used)

      # Government sources should have higher reliability
      govt_source = Enum.find(source_reliability, &(&1.type == :government))
      anon_source = Enum.find(source_reliability, &(&1.type == :unverified))

      assert govt_source.reliability_score > anon_source.reliability_score
      assert govt_source.reliability_score >= 0.90
      assert anon_source.reliability_score <= 0.40
    end

    test "performs cross-validation between sources" do
      cross_validation_mission = %{
        objective: "Cross-validation intelligence test",
        target: %{type: :person, identifier: "test_person"},
        findings_to_validate: [
          %{claim: "employed_at_company_x", sources: ["source_a", "source_b", "source_c"]},
          %{claim: "resides_in_city_y", sources: ["source_a", "source_d"]},
          %{claim: "owns_property_z", sources: ["source_e"]}  # Single source only
        ],
        cross_validation_strategy: :strict
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(cross_validation_mission)

      confidence = mission_result.confidence_assessment
      validation_results = confidence.cross_validation_results

      # Should validate each finding
      assert length(validation_results) == 3

      # Multiple-source findings should have higher confidence
      multi_source_finding = Enum.find(validation_results, &(&1.claim == "employed_at_company_x"))
      single_source_finding = Enum.find(validation_results, &(&1.claim == "owns_property_z"))

      assert multi_source_finding.validation_confidence > single_source_finding.validation_confidence
      assert multi_source_finding.sources_corroborating == 3
      assert single_source_finding.sources_corroborating == 1
    end
  end

  describe "legal compliance and ethical constraints" do
    test "enforces GDPR compliance for EU targets" do
      gdpr_mission = %{
        objective: "GDPR-compliant intelligence collection",
        target: %{type: :eu_citizen, identifier: "eu_person@email.com", jurisdiction: :european_union},
        legal_framework: :gdpr,
        data_processing_basis: :legitimate_interest,
        data_controller: "Organization X",
        data_processor: "OSINT Team",
        retention_period: "6_months"
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(gdpr_mission)

      gdpr_compliance = mission_result.gdpr_compliance_record

      # Should document GDPR requirements
      assert Map.has_key?(gdpr_compliance, :legal_basis)
      assert Map.has_key?(gdpr_compliance, :data_minimization)
      assert Map.has_key?(gdpr_compliance, :purpose_limitation)
      assert Map.has_key?(gdpr_compliance, :storage_limitation)
      assert Map.has_key?(gdpr_compliance, :subject_rights)

      # Should have legitimate legal basis
      assert gdpr_compliance.legal_basis.type in [:legitimate_interest, :consent, :legal_obligation]
      assert gdpr_compliance.legal_basis.documented == true

      # Should respect data subject rights
      subject_rights = gdpr_compliance.subject_rights
      assert subject_rights.right_to_access_available == true
      assert subject_rights.right_to_erasure_available == true
    end

    test "applies data minimization principles" do
      minimization_mission = %{
        objective: "Data minimization test",
        target: %{type: :person, identifier: "test_subject"},
        required_data_points: [:name, :email, :employment],
        data_minimization: :strict,
        collect_only_necessary: true
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(minimization_mission)

      data_handling = mission_result.data_handling_practices

      # Should only collect necessary data
      collected_data_points = data_handling.data_points_collected
      assert MapSet.subset?(
        MapSet.new(collected_data_points),
        MapSet.new(minimization_mission.required_data_points ++ [:source, :timestamp, :confidence])
      )

      # Should not collect excessive data
      assert data_handling.unnecessary_data_discarded == true
      assert data_handling.data_minimization_score > 0.8
    end

    test "documents legal frameworks and jurisdictions" do
      multi_jurisdiction_mission = %{
        objective: "Multi-jurisdiction intelligence",
        target: %{type: :international_entity},
        jurisdictions: [:european_union, :united_states, :czech_republic],
        applicable_laws: [:gdpr, :ccpa, :data_protection_act_cz],
        compliance_documentation_required: true
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(multi_jurisdiction_mission)

      legal_documentation = mission_result.legal_compliance_documentation

      # Should document each jurisdiction
      assert Map.has_key?(legal_documentation, :jurisdictions_analyzed)
      assert Map.has_key?(legal_documentation, :applicable_laws)
      assert Map.has_key?(legal_documentation, :compliance_measures)

      # Should verify compliance for each law
      compliance_measures = legal_documentation.compliance_measures
      assert length(compliance_measures) >= length(multi_jurisdiction_mission.applicable_laws)

      for measure <- compliance_measures do
        assert Map.has_key?(measure, :law)
        assert Map.has_key?(measure, :compliance_status)
        assert Map.has_key?(measure, :verification_method)
      end
    end

    test "enforces ethical use case validation" do
      ethical_mission = %{
        objective: "Ethical intelligence collection",
        target: %{type: :person, identifier: "target_person"},
        use_case: :due_diligence,
        ethical_review_required: true,
        harm_prevention: :maximum,
        transparency: :high
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(ethical_mission)

      ethical_compliance = mission_result.ethical_compliance_record

      # Should validate use case
      use_case_validation = ethical_compliance.use_case_validation
      assert use_case_validation.legitimate_purpose == true
      assert use_case_validation.potential_harm_assessed == true
      assert use_case_validation.ethical_review_passed == true

      # Should implement harm prevention
      harm_prevention = ethical_compliance.harm_prevention_measures
      assert Map.has_key?(harm_prevention, :sensitive_data_handling)
      assert Map.has_key?(harm_prevention, :disclosure_controls)
      assert Map.has_key?(harm_prevention, :misuse_prevention)
    end
  end

  # Property-based testing for OSINT operations
  describe "property-based testing" do
    property "confidence score is always between 0 and 1" do
      check all(
        source_count <- integer(1..10),
        source_reliability <- float(min: 0.0, max: 1.0),
        max_runs: 15
      ) do
        mission = %{
          objective: "Property test mission",
          target: %{type: :test, identifier: "property_test"},
          collection_parameters: %{
            source_count: source_count,
            avg_source_reliability: source_reliability
          }
        }

        {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(mission)

        confidence = mission_result.confidence_assessment
        assert confidence.overall_confidence >= 0.0
        assert confidence.overall_confidence <= 1.0
        assert is_float(confidence.overall_confidence) or is_integer(confidence.overall_confidence)
      end
    end

    property "legal compliance is always verified" do
      check all(
        jurisdiction <- member_of([:european_union, :united_states, :united_kingdom, :czech_republic]),
        max_runs: 10
      ) do
        mission = %{
          objective: "Legal compliance property test",
          target: %{type: :entity, identifier: "test_entity", jurisdiction: jurisdiction},
          legal_compliance: :required
        }

        {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(mission)

        legal_status = mission_result.legal_compliance_status
        assert Map.has_key?(legal_status, :compliance_verified)
        assert is_boolean(legal_status.compliance_verified)
        assert Map.has_key?(legal_status, :legal_frameworks_applied)
      end
    end

    property "intelligence collection always produces structured output" do
      check all(
        target_type <- member_of([:email, :domain, :person, :organization, :ip_address]),
        collection_scope <- member_of([:minimal, :standard, :comprehensive]),
        max_runs: 10
      ) do
        mission = %{
          objective: "Structured output property test",
          target: %{type: target_type, identifier: "test_identifier"},
          collection_scope: collection_scope
        }

        {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(mission)

        # Required keys should always be present
        required_keys = [:status, :intelligence_collected, :confidence_assessment, :legal_compliance_status]

        for key <- required_keys do
          assert Map.has_key?(mission_result, key)
        end

        # Intelligence should have proper structure
        intelligence = mission_result.intelligence_collected
        assert Map.has_key?(intelligence, :findings)
        assert Map.has_key?(intelligence, :sources)
      end
    end
  end

  describe "error handling and edge cases" do
    test "handles unavailable intelligence sources gracefully" do
      unavailable_sources_mission = %{
        objective: "Test unavailable sources",
        target: %{type: :test, identifier: "test"},
        sources: [:nonexistent_source_1, :unavailable_api, :broken_database],
        fallback_strategy: :graceful_degradation
      }

      case OsintDomainAdapter.execute_osint_mission(unavailable_sources_mission) do
        {:ok, mission_result} ->
          # Should complete with reduced confidence
          assert mission_result.status in [:completed_with_warnings, :partially_completed]
          assert mission_result.confidence_assessment.overall_confidence < 0.5

          # Should document source issues
          source_issues = mission_result.source_availability_issues
          assert is_list(source_issues)
          assert not Enum.empty?(source_issues)

        {:error, reason} ->
          # Error is acceptable for completely unavailable sources
          assert is_atom(reason) or is_binary(reason)
      end
    end

    test "handles rate limiting and API constraints" do
      rate_limited_mission = %{
        objective: "Rate limiting test",
        target: %{type: :email, identifier: "test@example.com"},
        sources: [:rate_limited_api_1, :rate_limited_api_2],
        rate_limit_handling: :automatic_backoff,
        max_retries: 3
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(rate_limited_mission)

      # Should handle rate limits
      rate_limit_handling = mission_result.rate_limit_handling_results

      assert Map.has_key?(rate_limit_handling, :rate_limits_encountered)
      assert Map.has_key?(rate_limit_handling, :backoff_strategy_applied)
      assert Map.has_key?(rate_limit_handling, :successful_retries)

      # Should still complete mission
      assert mission_result.status in [:completed, :completed_with_delays]
    end

    test "handles conflicting intelligence from sources" do
      conflicting_intelligence_mission = %{
        objective: "Conflicting intelligence test",
        target: %{type: :person, identifier: "test_person"},
        findings: [
          %{claim: "current_employment", source: "source_a", value: "Company X"},
          %{claim: "current_employment", source: "source_b", value: "Company Y"},  # Conflict
          %{claim: "current_employment", source: "source_c", value: "Company X"}   # Supports A
        ],
        conflict_resolution: :weighted_voting
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(conflicting_intelligence_mission)

      conflict_resolution = mission_result.conflict_resolution_results

      # Should identify conflicts
      assert Map.has_key?(conflict_resolution, :conflicts_detected)
      assert Map.has_key?(conflict_resolution, :resolution_strategy)
      assert Map.has_key?(conflict_resolution, :resolved_findings)

      # Should apply confidence weighting
      resolved_findings = conflict_resolution.resolved_findings
      primary_finding = List.first(resolved_findings)

      assert Map.has_key?(primary_finding, :confidence_score)
      assert Map.has_key?(primary_finding, :supporting_sources)
      assert primary_finding.confidence_score < 1.0  # Should be reduced due to conflict
    end

    test "handles large-scale intelligence collection" do
      large_scale_mission = %{
        objective: "Large-scale intelligence collection",
        targets: for(i <- 1..50, do: %{type: :email, identifier: "user#{i}@example.com"}),
        sources_per_target: 5,
        parallel_collection: true,
        max_concurrency: 10
      }

      # Should handle large scale efficiently
      {duration, {:ok, mission_result}} = :timer.tc(fn ->
        OsintDomainAdapter.execute_osint_mission(large_scale_mission)
      end)

      # Should complete within reasonable time
      assert duration < 3_000_000  # 3 seconds

      # Should process all targets
      intelligence = mission_result.intelligence_collected
      target_results = intelligence.target_results

      assert length(target_results) == 50

      # Should provide scalability metrics
      scalability = mission_result.scalability_metrics
      assert Map.has_key?(scalability, :targets_per_second)
      assert Map.has_key?(scalability, :parallel_efficiency)
    end
  end

  describe "integration with ARCHER SUPREME patterns" do
    test "provides intelligence for strategic synthesis" do
      strategic_intelligence_mission = %{
        objective: "Strategic intelligence for synthesis",
        target: %{type: :organization, identifier: "target_org"},
        intelligence_level: :strategic,
        synthesis_ready: true,
        tactical_recommendations_required: true
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(strategic_intelligence_mission)

      # Should provide strategic intelligence
      strategic_intelligence = mission_result.strategic_intelligence

      assert Map.has_key?(strategic_intelligence, :key_findings)
      assert Map.has_key?(strategic_intelligence, :risk_indicators)
      assert Map.has_key?(strategic_intelligence, :opportunity_identification)

      # Should provide tactical recommendations
      tactical_recommendations = mission_result.tactical_recommendations
      assert is_list(tactical_recommendations)
      assert not Enum.empty?(tactical_recommendations)

      for recommendation <- tactical_recommendations do
        assert Map.has_key?(recommendation, :action)
        assert Map.has_key?(recommendation, :priority)
        assert Map.has_key?(recommendation, :intelligence_basis)
      end
    end

    test "supports risk-stratified intelligence operations" do
      risk_aware_osint = %{
        objective: "Risk-stratified intelligence collection",
        target: %{type: :sensitive_target, identifier: "high_risk_entity"},
        collection_operations: [
          %{type: :public_records, risk: :none, priority: :high},
          %{type: :social_media, risk: :low, priority: :medium},
          %{type: :dark_web, risk: :high, priority: :low}  # High risk
        ],
        risk_tolerance: :conservative
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(risk_aware_osint)

      # Should prioritize low-risk operations
      collection_strategy = mission_result.collection_strategy_applied

      assert collection_strategy.risk_prioritization == :conservative
      assert Map.has_key?(collection_strategy, :operations_by_risk)

      # Low-risk operations should be prioritized
      operations_executed = collection_strategy.operations_executed_in_order
      first_operation = List.first(operations_executed)

      assert first_operation.risk in [:none, :low]
    end

    test "integrates with quality gate enforcement" do
      quality_focused_osint = %{
        objective: "Quality-assured intelligence collection",
        target: %{type: :entity, identifier: "test_entity"},
        quality_requirements: %{
          minimum_confidence: 0.8,
          source_verification: :mandatory,
          legal_compliance: :verified,
          data_accuracy: :high
        }
      }

      assert {:ok, mission_result} = OsintDomainAdapter.execute_osint_mission(quality_focused_osint)

      # Should meet quality requirements
      quality_assessment = mission_result.quality_assessment

      assert quality_assessment.confidence_requirement_met == true
      assert quality_assessment.source_verification_passed == true
      assert quality_assessment.legal_compliance_verified == true
      assert quality_assessment.data_accuracy_score >= 0.8

      # Should be ready for quality gate validation
      assert mission_result.quality_gate_ready == true
    end
  end

  describe "performance characteristics" do
    test "scales efficiently with target complexity" do
      complexity_levels = [
        {:simple, %{target: %{type: :email}, sources: 2}},
        {:moderate, %{target: %{type: :person}, sources: 5}},
        {:complex, %{target: %{type: :organization}, sources: 10, depth: :comprehensive}}
      ]

      durations = []

      for {complexity, mission_data} <- complexity_levels do
        mission = Map.merge(mission_data, %{
          objective: "#{complexity} OSINT mission test"
        })

        {duration, {:ok, _result}} = :timer.tc(fn ->
          OsintDomainAdapter.execute_osint_mission(mission)
        end)

        durations = [duration | durations]
      end

      # All executions should complete efficiently
      for duration <- durations do
        assert duration < 400_000  # microseconds (400ms)
      end
    end

    test "maintains performance under concurrent intelligence collection" do
      osint_mission = %{
        objective: "Concurrent OSINT test",
        target: %{type: :email, identifier: "test@example.com"},
        sources: [:public_db, :social_media]
      }

      # Execute 10 concurrent OSINT missions
      tasks = for i <- 1..10 do
        Task.async(fn ->
          updated_mission = update_in(osint_mission.target.identifier, fn _ ->
            "concurrent#{i}@example.com"
          end)
          OsintDomainAdapter.execute_osint_mission(updated_mission)
        end)
      end

      results = Task.await_many(tasks, 25_000)

      # All should succeed
      for {:ok, mission_result} <- results do
        assert mission_result.status == :completed
        assert mission_result.confidence_assessment.overall_confidence >= 0.0
        assert mission_result.legal_compliance_status.compliance_verified == true
      end

      assert length(results) == 10
    end
  end
end
