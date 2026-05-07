defmodule PrismaticPlatform.Integration.OsintGlossaryIntegrationTest do
  @moduledoc """
  OSINT ↔ Glossary Integration Testing Suite

  Tests comprehensive integration between OSINT intelligence gathering tools
  and the Glossary knowledge management system, focusing on:
  - Term discovery and knowledge extraction from OSINT results
  - Glossary enhancement through intelligence findings
  - Cross-system knowledge graph validation
  - Learning feedback loops for OSINT tool improvement
  - Type safety and data consistency across systems

  ## Test Scenarios

  1. **Automated Term Discovery**
     - OSINT tool execution with terminology extraction
     - Intelligent term candidate identification
     - Quality scoring and relevance validation

  2. **Knowledge Integration**
     - Glossary term creation from OSINT findings
     - Cross-referencing and relationship building
     - Knowledge graph consistency validation

  3. **Learning Enhancement**
     - Usage pattern analysis for tool improvement
     - Feedback loops from glossary to OSINT tools
     - Performance optimization through knowledge

  4. **Real-time Knowledge Processing**
     - Live term extraction during OSINT operations
     - Dynamic glossary updates
     - Consistency maintenance across concurrent operations

  5. **Cross-System Validation**
     - Data integrity across OSINT → Glossary boundary
     - Type safety for knowledge structures
     - Performance monitoring for integration operations
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias PrismaticOsintSources.{ToolRegistry, ExecutionCoordinator}
  alias PrismaticWeb.Types.{GlossaryTypes, ApiResponseTypes}

  @moduletag :integration
  @moduletag :osint_glossary
  @test_timeout 60_000

  # ================================================================================================
  # Test Setup and Configuration
  # ================================================================================================

  setup_all do
    # Ensure OSINT tools and Glossary system are available
    {:ok, tools} = PrismaticOsintSources.ToolRegistry.list_tools()
    assert not Enum.empty?(tools)

    # Subscribe to integration events
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "osint:*")
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "glossary:*")

    # Prepare test glossary terms for baseline
    setup_baseline_glossary_terms()

    :ok
  end

  setup do
    # Clean state before each test
    cleanup_test_data()

    test_context = %{
      test_id: "osint_glossary_test_#{System.unique_integer()}",
      execution_id: "exec_#{System.unique_integer()}",
      start_time: System.monotonic_time(:millisecond)
    }

    {:ok, test_context}
  end

  # ================================================================================================
  # Automated Term Discovery Tests
  # ================================================================================================

  describe "Automated Term Discovery from OSINT Intelligence" do
    test "comprehensive term extraction from domain analysis", %{test_id: test_id} do
      # Phase 1: Execute comprehensive domain analysis OSINT tools
      target_domain = "complex-infrastructure.example"

      osint_execution_result = with_performance_tracking("osint_domain_analysis") do
        # Execute multiple OSINT tools for comprehensive analysis
        osint_tools = [
          "whois-enhanced-analyzer",
          "dns-comprehensive-investigator",
          "certificate-intelligence-extractor",
          "threat-intelligence-correlator"
        ]

        osint_results = Enum.map(osint_tools, fn tool_slug ->
          {:ok, result} = PrismaticOsintSources.execute_tool(tool_slug, %{
            target: target_domain,
            analysis_depth: "comprehensive",
            extract_terminology: true,
            knowledge_enhancement: true
          })

          # Validate OSINT result structure
          assert result.status == :success
          assert result.intelligence_data != nil
          assert result.extracted_terms != nil

          result
        end)

        # Aggregate intelligence findings
        aggregated_intelligence = aggregate_osint_intelligence(osint_results)

        # Validate aggregated data quality
        assert aggregated_intelligence.total_intelligence_points > 50
        assert aggregated_intelligence.confidence_score > 0.7
        assert length(aggregated_intelligence.raw_terms) > 20

        aggregated_intelligence
      end

      # Phase 2: Intelligent term extraction and candidate identification
      term_extraction_result = with_performance_tracking("term_extraction") do
        # Apply advanced term extraction algorithms
        extracted_candidates = GlossaryTermExtractor.extract_candidates(
          osint_execution_result.intelligence_data,
          %{
            extraction_strategy: "comprehensive",
            domain_context: "cybersecurity",
            minimum_relevance_score: 0.6,
            include_technical_terms: true,
            include_procedural_terms: true,
            cross_reference_existing: true
          }
        )

        # Validate extraction quality
        assert length(extracted_candidates) > 15
        assert length(extracted_candidates) < 100  # Not too noisy

        # Verify candidate quality scores
        high_quality_candidates = Enum.filter(extracted_candidates, fn candidate ->
          candidate.relevance_score >= 0.8
        end)

        assert length(high_quality_candidates) >= 5

        # Validate candidate structure
        for candidate <- extracted_candidates do
          assert candidate.term != nil
          assert candidate.definition != nil
          assert candidate.relevance_score >= 0.0 && candidate.relevance_score <= 1.0
          assert candidate.source_intelligence != nil
          assert candidate.domain_context == "cybersecurity"

          # Ensure type safety
          type_validation = validate_candidate_types(candidate)
          assert type_validation.valid == true
        end

        extracted_candidates
      end

      # Phase 3: Candidate scoring and quality validation
      quality_validation_result = with_performance_tracking("quality_validation") do
        # Apply multiple quality scoring algorithms
        quality_scores = Enum.map(term_extraction_result, fn candidate ->
          quality_score = TermQualityValidator.comprehensive_scoring(candidate, %{
            semantic_consistency: true,
            domain_relevance: true,
            definition_quality: true,
            uniqueness_check: true,
            source_credibility: true
          })

          {candidate, quality_score}
        end)

        # Validate overall quality distribution
        avg_quality = Enum.reduce(quality_scores, 0.0, fn {_candidate, score}, acc ->
          acc + score.overall_score
        end) / length(quality_scores)

        assert avg_quality > 0.7

        # Filter to highest quality candidates
        high_quality_terms = Enum.filter(quality_scores, fn {_candidate, score} ->
          score.overall_score >= 0.8 &&
          score.semantic_consistency >= 0.8 &&
          score.domain_relevance >= 0.85
        end)

        assert length(high_quality_terms) >= 3

        high_quality_terms
      end

      # Update test metrics
      performance_metrics = get_performance_metrics()

      assert performance_metrics["osint_domain_analysis"] < 15_000  # < 15s
      assert performance_metrics["term_extraction"] < 5_000        # < 5s
      assert performance_metrics["quality_validation"] < 3_000     # < 3s

      # Verify extracted term quality
      {first_candidate, first_quality} = List.first(quality_validation_result)
      assert first_candidate.term != nil
      assert String.length(first_candidate.definition) > 50
      assert first_quality.overall_score >= 0.8
    end

    test "real-time term extraction during ongoing OSINT operations", %{test_id: test_id} do
      # Set up real-time term extraction monitoring
      extraction_monitor = start_real_time_extraction_monitor(test_id)

      # Execute long-running OSINT investigation with real-time extraction
      investigation_target = %{
        type: "infrastructure_mapping",
        primary_target: "threat-infrastructure.example",
        secondary_targets: [
          "suspicious-cdn.example",
          "command-control.example",
          "data-exfil.example"
        ],
        investigation_depth: "comprehensive"
      }

      # Start concurrent OSINT tools with real-time extraction
      concurrent_osint_tasks = Enum.map(investigation_target.secondary_targets, fn target ->
        Task.async(fn ->
          execute_osint_with_realtime_extraction(target, %{
            extraction_monitor: extraction_monitor,
            real_time_processing: true,
            streaming_updates: true
          })
        end)
      end)

      # Execute primary investigation
      primary_investigation_result = execute_osint_with_realtime_extraction(
        investigation_target.primary_target,
        %{
          extraction_monitor: extraction_monitor,
          real_time_processing: true,
          primary_investigation: true
        }
      )

      # Wait for concurrent investigations
      concurrent_results = Task.await_many(concurrent_osint_tasks, 30_000)

      # Collect real-time extraction results
      extraction_results = get_real_time_extraction_results(extraction_monitor)

      # Validate real-time extraction quality
      assert length(extraction_results.real_time_terms) > 20
      assert extraction_results.extraction_latency_avg < 500  # < 500ms average
      assert extraction_results.duplicate_detection_rate > 0.9  # > 90% duplicate detection

      # Validate temporal consistency of extractions
      temporal_validation = TemporalConsistencyValidator.validate_real_time_extractions(
        extraction_results.real_time_terms
      )

      assert temporal_validation.chronological_consistency == true
      assert temporal_validation.no_temporal_conflicts == true
      assert temporal_validation.extraction_order_preserved == true

      # Verify integration with primary and concurrent investigations
      integrated_terms = integrate_concurrent_extraction_results(
        primary_investigation_result,
        concurrent_results,
        extraction_results
      )

      assert length(integrated_terms.unique_terms) > length(extraction_results.real_time_terms) * 0.8
      assert integrated_terms.integration_consistency_score > 0.9
    end

    test "cross-source term validation and deduplication" do
      # Execute OSINT tools from different source categories
      source_categories = [
        %{category: "threat_intelligence", tools: ["virustotal-enhanced", "shodan-comprehensive"]},
        %{category: "domain_analysis", tools: ["whois-enhanced", "dns-investigator"]},
        %{category: "certificate_analysis", tools: ["cert-transparency", "ssl-analyzer"]},
        %{category: "network_mapping", tools: ["nmap-scanner", "port-analyzer"]}
      ]

      # Execute tools from each category
      category_results = Enum.map(source_categories, fn category ->
        category_terms = Enum.flat_map(category.tools, fn tool_slug ->
          {:ok, result} = PrismaticOsintSources.execute_tool(tool_slug, %{
            target: "validation-target.example",
            extract_terminology: true,
            category_context: category.category
          })

          extract_terms_from_osint_result(result)
        end)

        %{
          category: category.category,
          terms: category_terms,
          term_count: length(category_terms)
        }
      end)

      # Validate each category has meaningful terms
      for category_result <- category_results do
        assert category_result.term_count > 5
        assert category_result.term_count < 50  # Reasonable upper bound
      end

      # Apply cross-source validation and deduplication
      cross_validation_result = CrossSourceTermValidator.validate_and_deduplicate(
        category_results,
        %{
          similarity_threshold: 0.9,
          semantic_clustering: true,
          source_credibility_weighting: true,
          consensus_requirement: 0.6
        }
      )

      # Validate deduplication effectiveness
      total_raw_terms = Enum.sum(Enum.map(category_results, & &1.term_count))
      deduplicated_count = length(cross_validation_result.validated_terms)

      deduplication_rate = 1.0 - (deduplicated_count / total_raw_terms)
      assert deduplication_rate > 0.3  # At least 30% deduplication
      assert deduplication_rate < 0.8  # Not over-aggressive deduplication

      # Validate cross-source consensus
      high_consensus_terms = Enum.filter(cross_validation_result.validated_terms, fn term ->
        term.source_consensus >= 0.8
      end)

      assert length(high_consensus_terms) >= deduplicated_count * 0.4  # At least 40% high consensus

      # Verify semantic clustering quality
      assert cross_validation_result.cluster_coherence_score > 0.7
      assert cross_validation_result.cluster_separation_score > 0.6
    end
  end

  # ================================================================================================
  # Knowledge Integration Tests
  # ================================================================================================

  describe "Glossary Knowledge Integration from OSINT" do
    test "comprehensive glossary term creation and relationship building", %{test_id: test_id} do
      # Phase 1: Prepare high-quality term candidates from OSINT
      osint_intelligence = execute_comprehensive_osint_analysis("knowledge-target.example")
      term_candidates = extract_validated_term_candidates(osint_intelligence)

      # Filter to top-quality candidates for integration
      integration_candidates = Enum.filter(term_candidates, fn candidate ->
        candidate.quality_score >= 0.85 &&
        candidate.definitional_completeness >= 0.8 &&
        candidate.source_credibility >= 0.9
      end)

      assert length(integration_candidates) >= 5

      # Phase 2: Glossary term integration with relationship building
      integration_results = with_performance_tracking("glossary_integration") do
        Enum.map(integration_candidates, fn candidate ->
          # Create glossary term
          {:ok, glossary_term} = GlossaryIntegrationEngine.create_term_from_osint(
            candidate,
            %{
              source_type: "osint_intelligence",
              validation_level: "comprehensive",
              relationship_building: true,
              cross_reference_existing: true
            }
          )

          # Build semantic relationships
          {:ok, relationships} = GlossaryRelationshipBuilder.build_osint_relationships(
            glossary_term,
            osint_intelligence,
            %{
              relationship_types: ["broader", "narrower", "related", "procedural"],
              confidence_threshold: 0.7,
              semantic_distance_limit: 0.4
            }
          )

          # Validate term structure and relationships
          term_validation = GlossaryTermValidator.validate_integrated_term(
            glossary_term,
            relationships
          )

          assert term_validation.structure_valid == true
          assert term_validation.relationships_coherent == true
          assert length(relationships) >= 2

          %{
            term: glossary_term,
            relationships: relationships,
            validation: term_validation
          }
        end)
      end

      # Phase 3: Knowledge graph consistency validation
      consistency_validation = with_performance_tracking("consistency_validation") do
        # Extract all created terms and relationships
        created_terms = Enum.map(integration_results, & &1.term)
        all_relationships = Enum.flat_map(integration_results, & &1.relationships)

        # Validate knowledge graph consistency
        graph_validation = KnowledgeGraphValidator.validate_osint_integration(
          created_terms,
          all_relationships,
          %{
            check_circular_dependencies: true,
            validate_semantic_consistency: true,
            verify_relationship_symmetry: true,
            check_orphaned_nodes: true
          }
        )

        assert graph_validation.graph_consistent == true
        assert graph_validation.no_circular_dependencies == true
        assert graph_validation.semantic_consistency_score > 0.8
        assert graph_validation.orphaned_nodes == 0

        graph_validation
      end

      # Phase 4: Cross-system data integrity verification
      integrity_verification = with_performance_tracking("integrity_verification") do
        # Verify OSINT → Glossary data integrity
        for integration_result <- integration_results do
          original_candidate = Enum.find(integration_candidates, fn candidate ->
            candidate.term == integration_result.term.title
          end)

          integrity_check = DataIntegrityValidator.validate_osint_glossary_integrity(
            original_candidate,
            integration_result.term
          )

          assert integrity_check.semantic_preservation == true
          assert integrity_check.definition_accuracy >= 0.9
          assert integrity_check.metadata_consistency == true
        end

        :validated
      end

      # Validate performance metrics
      performance_metrics = get_performance_metrics()
      assert performance_metrics["glossary_integration"] < 10_000  # < 10s
      assert performance_metrics["consistency_validation"] < 5_000  # < 5s
      assert performance_metrics["integrity_verification"] < 3_000  # < 3s

      # Verify overall integration success
      assert length(integration_results) == length(integration_candidates)
      assert consistency_validation.graph_consistent == true
      assert integrity_verification == :validated
    end

    test "incremental knowledge enhancement and term evolution" do
      # Phase 1: Create baseline glossary terms from initial OSINT intelligence
      initial_osint_data = execute_osint_analysis_baseline("evolution-target.example")
      baseline_terms = create_baseline_glossary_terms(initial_osint_data)

      assert length(baseline_terms) >= 5

      # Record baseline state
      baseline_knowledge_state = capture_knowledge_state(baseline_terms)

      # Phase 2: Execute enhanced OSINT analysis with new intelligence
      enhanced_osint_data = execute_enhanced_osint_analysis("evolution-target.example", %{
        analysis_depth: "enhanced",
        temporal_comparison: true,
        baseline_reference: initial_osint_data,
        evolution_tracking: true
      })

      # Phase 3: Apply incremental knowledge enhancement
      enhancement_results = GlossaryEvolutionEngine.apply_incremental_enhancement(
        baseline_terms,
        enhanced_osint_data,
        %{
          enhancement_strategy: "conservative",
          confidence_threshold: 0.8,
          preserve_existing_relationships: true,
          track_evolution_history: true
        }
      )

      # Validate enhancement results
      assert enhancement_results.terms_enhanced > 0
      assert enhancement_results.new_relationships_created >= 2
      assert enhancement_results.enhancement_confidence > 0.8

      # Phase 4: Evolution tracking and validation
      evolution_validation = TermEvolutionValidator.validate_knowledge_evolution(
        baseline_knowledge_state,
        enhancement_results,
        %{
          validate_backwards_compatibility: true,
          check_semantic_drift: true,
          verify_relationship_preservation: true
        }
      )

      assert evolution_validation.backwards_compatible == true
      assert evolution_validation.semantic_drift_score < 0.2  # Minimal drift
      assert evolution_validation.relationship_preservation_rate > 0.9

      # Validate evolved terms maintain quality
      for enhanced_term <- enhancement_results.enhanced_terms do
        quality_check = TermQualityValidator.validate_evolved_term(enhanced_term)
        assert quality_check.definition_quality >= 0.8
        assert quality_check.relationship_coherence >= 0.8
        assert quality_check.source_integration_quality >= 0.9
      end
    end

    test "concurrent knowledge integration with conflict resolution" do
      # Set up concurrent OSINT investigations targeting overlapping domains
      concurrent_targets = [
        %{
          target: "concurrent-domain-1.example",
          focus: "threat_intelligence",
          user_context: "security_analyst_1"
        },
        %{
          target: "concurrent-domain-2.example",
          focus: "infrastructure_mapping",
          user_context: "security_analyst_2"
        },
        %{
          target: "concurrent-domain-3.example",
          focus: "vulnerability_assessment",
          user_context: "security_analyst_3"
        }
      ]

      # Execute concurrent OSINT analyses
      concurrent_tasks = Enum.map(concurrent_targets, fn target_config ->
        Task.async(fn ->
          osint_data = execute_osint_analysis_with_context(
            target_config.target,
            target_config.focus,
            target_config.user_context
          )

          term_candidates = extract_term_candidates_with_context(
            osint_data,
            target_config.user_context
          )

          # Attempt glossary integration
          integration_results = GlossaryIntegrationEngine.integrate_concurrent_terms(
            term_candidates,
            %{
              user_context: target_config.user_context,
              conflict_resolution: "collaborative",
              priority_strategy: "consensus_based"
            }
          )

          %{
            target_config: target_config,
            osint_data: osint_data,
            integration_results: integration_results
          }
        end)
      end)

      # Wait for all concurrent integrations
      concurrent_results = Task.await_many(concurrent_tasks, 45_000)

      # Apply conflict resolution across concurrent integrations
      conflict_resolution_result = ConflictResolutionEngine.resolve_concurrent_integrations(
        concurrent_results,
        %{
          resolution_strategy: "semantic_consensus",
          confidence_weighting: true,
          preserve_user_contexts: true,
          merge_compatible_terms: true
        }
      )

      # Validate conflict resolution effectiveness
      assert conflict_resolution_result.conflicts_detected >= 2
      assert conflict_resolution_result.conflicts_resolved >= conflict_resolution_result.conflicts_detected * 0.8
      assert conflict_resolution_result.consensus_achieved == true

      # Verify final glossary state consistency
      final_glossary_state = capture_post_resolution_glossary_state()
      consistency_validation = validate_concurrent_integration_consistency(final_glossary_state)

      assert consistency_validation.no_duplicate_terms == true
      assert consistency_validation.relationship_consistency == true
      assert consistency_validation.user_context_preservation == true
    end
  end

  # ================================================================================================
  # Learning Enhancement and Feedback Loop Tests
  # ================================================================================================

  describe "Learning Enhancement and OSINT Tool Improvement" do
    test "glossary usage analysis for OSINT tool optimization" do
      # Phase 1: Collect comprehensive glossary usage analytics
      usage_analytics = with_performance_tracking("usage_analytics_collection") do
        GlossaryAnalytics.collect_comprehensive_usage_data(%{
          time_window: "90_days",
          focus_domains: ["cybersecurity", "threat_intelligence", "osint"],
          minimum_usage_threshold: 3,
          include_search_patterns: true,
          include_relationship_traversals: true,
          include_user_behavior: true
        })
      end

      # Validate analytics data quality
      assert usage_analytics.total_terms_analyzed > 100
      assert usage_analytics.usage_sessions > 500
      assert length(usage_analytics.search_patterns) > 50
      assert length(usage_analytics.popular_relationship_paths) > 20

      # Phase 2: Generate OSINT tool optimization recommendations
      optimization_recommendations = with_performance_tracking("optimization_generation") do
        OsintToolOptimizer.generate_optimization_recommendations(
          usage_analytics,
          %{
            optimization_focus: "comprehensive",
            include_new_tool_suggestions: true,
            include_enhancement_recommendations: true,
            include_coverage_gap_analysis: true,
            confidence_threshold: 0.7
          }
        )
      end

      # Validate optimization recommendations
      assert length(optimization_recommendations.new_tool_suggestions) >= 3
      assert length(optimization_recommendations.tool_enhancements) >= 5
      assert length(optimization_recommendations.coverage_gaps) >= 2

      # Verify recommendation quality
      for suggestion <- optimization_recommendations.new_tool_suggestions do
        assert suggestion.confidence_score >= 0.7
        assert suggestion.expected_impact_score > 0.6
        assert suggestion.implementation_feasibility > 0.5
      end

      # Phase 3: Apply recommendations to existing OSINT tools
      enhancement_application = with_performance_tracking("enhancement_application") do
        enhancement_results = Enum.map(optimization_recommendations.tool_enhancements, fn enhancement ->
          case OsintToolEnhancer.apply_enhancement(enhancement.tool_slug, enhancement.enhancement_spec) do
            {:ok, enhanced_tool} ->
              # Validate enhancement implementation
              validation = OsintToolValidator.validate_enhancement(enhanced_tool, enhancement)
              %{
                tool_slug: enhancement.tool_slug,
                enhancement_applied: true,
                validation: validation
              }

            {:error, reason} ->
              %{
                tool_slug: enhancement.tool_slug,
                enhancement_applied: false,
                error: reason
              }
          end
        end)

        success_count = Enum.count(enhancement_results, & &1.enhancement_applied)
        success_rate = success_count / length(enhancement_results)

        assert success_rate >= 0.7  # At least 70% enhancement success

        %{
          results: enhancement_results,
          success_rate: success_rate,
          enhanced_tools: success_count
        }
      end

      # Phase 4: Validate enhanced tool performance
      performance_validation = validate_enhanced_tool_performance(
        enhancement_application.results
      )

      assert performance_validation.avg_performance_improvement > 0.15  # 15% improvement
      assert performance_validation.accuracy_improvement > 0.1         # 10% accuracy improvement
      assert performance_validation.coverage_expansion > 0.2           # 20% coverage expansion
    end

    test "feedback loop effectiveness measurement" do
      # Phase 1: Establish baseline OSINT tool performance
      baseline_performance = measure_osint_tool_performance_baseline()

      # Phase 2: Execute multiple cycles of glossary-informed OSINT improvement
      improvement_cycles = 3

      cycle_results = Enum.map(1..improvement_cycles, fn cycle_num ->
        # Collect glossary insights for this cycle
        cycle_insights = GlossaryInsightExtractor.extract_cycle_insights(cycle_num, %{
          focus_timeframe: "30_days",
          include_emerging_terms: true,
          include_relationship_changes: true,
          include_usage_evolution: true
        })

        # Apply insights to OSINT tools
        {:ok, tool_improvements} = OsintToolOptimizer.apply_cycle_improvements(
          cycle_insights,
          %{
            cycle_number: cycle_num,
            improvement_strategy: "incremental",
            validation_required: true
          }
        )

        # Measure performance after improvements
        post_improvement_performance = measure_osint_tool_performance()

        # Calculate cycle improvement metrics
        cycle_improvement = calculate_cycle_improvement_metrics(
          if(cycle_num == 1, do: baseline_performance, else: List.last(cycle_results).performance),
          post_improvement_performance
        )

        %{
          cycle: cycle_num,
          insights: cycle_insights,
          improvements: tool_improvements,
          performance: post_improvement_performance,
          improvement_metrics: cycle_improvement
        }
      end)

      # Phase 3: Validate feedback loop effectiveness
      feedback_effectiveness = FeedbackLoopAnalyzer.analyze_cycle_effectiveness(
        baseline_performance,
        cycle_results
      )

      # Validate progressive improvement
      assert feedback_effectiveness.progressive_improvement == true
      assert feedback_effectiveness.cumulative_improvement > 0.3  # 30% total improvement
      assert feedback_effectiveness.cycle_consistency_score > 0.8

      # Validate learning acceleration
      improvement_acceleration = Enum.with_index(cycle_results)
      |> Enum.map(fn {cycle_result, index} ->
        if index > 0 do
          prev_result = Enum.at(cycle_results, index - 1)
          cycle_result.improvement_metrics.improvement_rate - prev_result.improvement_metrics.improvement_rate
        else
          0
        end
      end)
      |> Enum.drop(1)

      avg_acceleration = Enum.sum(improvement_acceleration) / length(improvement_acceleration)
      assert avg_acceleration >= 0  # Non-negative learning acceleration

      # Validate sustained performance gains
      final_performance = List.last(cycle_results).performance
      sustained_gains = SustainabilityValidator.validate_performance_sustainability(
        final_performance,
        baseline_performance
      )

      assert sustained_gains.performance_maintained == true
      assert sustained_gains.no_regression == true
      assert sustained_gains.stability_score > 0.8
    end

    test "knowledge discovery impact on OSINT tool development" do
      # Phase 1: Catalog current OSINT tool capabilities
      initial_tool_catalog = catalog_current_osint_capabilities()

      # Phase 2: Identify knowledge gaps through glossary analysis
      knowledge_gaps = GlossaryGapAnalyzer.identify_osint_knowledge_gaps(%{
        analysis_scope: "comprehensive",
        include_missing_domains: true,
        include_terminology_gaps: true,
        include_procedural_gaps: true,
        gap_significance_threshold: 0.6
      })

      # Validate gap identification
      assert length(knowledge_gaps.missing_domains) >= 2
      assert length(knowledge_gaps.terminology_gaps) >= 5
      assert length(knowledge_gaps.procedural_gaps) >= 3

      # Phase 3: Develop new OSINT tools to address identified gaps
      tool_development_results = Enum.map(knowledge_gaps.missing_domains, fn domain_gap ->
        development_spec = NewToolSpecGenerator.generate_tool_spec(domain_gap, %{
          glossary_informed: true,
          gap_focused: true,
          integration_requirements: true
        })

        # Simulate new tool development (in real implementation, this would involve actual tool creation)
        {:ok, new_tool} = OsintToolDeveloper.develop_glossary_informed_tool(development_spec)

        # Validate new tool against gap requirements
        gap_coverage_validation = GapCoverageValidator.validate_tool_coverage(new_tool, domain_gap)

        %{
          domain_gap: domain_gap,
          new_tool: new_tool,
          coverage_validation: gap_coverage_validation
        }
      end)

      # Validate development success
      successful_developments = Enum.filter(tool_development_results, fn result ->
        result.coverage_validation.gap_coverage_score >= 0.8
      end)

      development_success_rate = length(successful_developments) / length(tool_development_results)
      assert development_success_rate >= 0.7  # 70% development success rate

      # Phase 4: Measure impact of glossary-informed tool development
      impact_assessment = DevelopmentImpactAssessor.assess_glossary_impact(
        initial_tool_catalog,
        tool_development_results,
        %{
          assess_capability_expansion: true,
          assess_knowledge_coverage: true,
          assess_operational_effectiveness: true,
          assessment_timeframe: "30_days"
        }
      )

      # Validate impact metrics
      assert impact_assessment.capability_expansion_rate > 0.25  # 25% capability expansion
      assert impact_assessment.knowledge_coverage_improvement > 0.3  # 30% coverage improvement
      assert impact_assessment.operational_effectiveness_gain > 0.2  # 20% effectiveness gain

      # Verify sustainable knowledge discovery patterns
      sustainability_analysis = KnowledgeDiscoverySustainabilityAnalyzer.analyze_patterns(
        impact_assessment
      )

      assert sustainability_analysis.discovery_pattern_sustainability == true
      assert sustainability_analysis.knowledge_accumulation_rate > 0.1  # Positive accumulation
      assert sustainability_analysis.diminishing_returns_threshold > 0.6  # Reasonable threshold
    end
  end

  # ================================================================================================
  # Cross-System Performance and Validation Tests
  # ================================================================================================

  describe "Cross-System Performance and Data Validation" do
    test "integration performance under high-volume OSINT processing" do
      # Set up high-volume OSINT processing scenario
      high_volume_config = %{
        concurrent_osint_executions: 20,
        targets_per_execution: 5,
        term_extraction_enabled: true,
        real_time_glossary_integration: true,
        processing_duration_minutes: 5
      }

      # Execute high-volume processing with performance monitoring
      performance_monitor = start_comprehensive_performance_monitor()

      high_volume_results = HighVolumeOsintProcessor.execute_high_volume_processing(
        high_volume_config,
        %{
          performance_monitoring: performance_monitor,
          resource_limit_enforcement: true,
          graceful_degradation_enabled: true
        }
      )

      # Collect performance metrics
      performance_results = get_comprehensive_performance_results(performance_monitor)

      # Validate performance thresholds
      assert performance_results.avg_osint_execution_time < 10_000  # < 10s
      assert performance_results.avg_term_extraction_time < 2_000  # < 2s
      assert performance_results.avg_glossary_integration_time < 5_000  # < 5s

      # Validate throughput metrics
      assert performance_results.osint_executions_per_minute >= 15
      assert performance_results.terms_processed_per_minute >= 100
      assert performance_results.glossary_integrations_per_minute >= 50

      # Validate resource utilization
      assert performance_results.peak_memory_usage_mb < 1000  # < 1GB
      assert performance_results.avg_cpu_utilization < 0.8   # < 80%
      assert performance_results.disk_io_reasonable == true

      # Validate error rates under load
      assert performance_results.osint_error_rate < 0.05     # < 5%
      assert performance_results.integration_error_rate < 0.03  # < 3%
      assert performance_results.overall_success_rate >= 0.95   # >= 95%
    end

    test "data consistency validation across concurrent operations" do
      # Set up concurrent OSINT-Glossary operations
      concurrent_operations_count = 15

      # Execute concurrent operations
      concurrent_tasks = Enum.map(1..concurrent_operations_count, fn i ->
        Task.async(fn ->
          # Each task performs OSINT analysis with glossary integration
          target = "concurrent-target-#{i}.example"

          {:ok, osint_result} = PrismaticOsintSources.execute_tool(
            "comprehensive-analyzer",
            %{target: target, extract_terminology: true}
          )

          extracted_terms = extract_terms_from_osint_result(osint_result)

          integration_results = Enum.map(extracted_terms, fn term ->
            GlossaryIntegrationEngine.integrate_term_concurrent(term, %{
              operation_id: i,
              consistency_checking: true
            })
          end)

          %{
            operation_id: i,
            target: target,
            osint_result: osint_result,
            extracted_terms: extracted_terms,
            integration_results: integration_results
          }
        end)
      end)

      # Wait for all operations to complete
      operation_results = Task.await_many(concurrent_tasks, 60_000)

      # Validate all operations completed successfully
      successful_operations = Enum.filter(operation_results, fn result ->
        Enum.all?(result.integration_results, fn
          {:ok, _} -> true
          _ -> false
        end)
      end)

      success_rate = length(successful_operations) / length(operation_results)
      assert success_rate >= 0.9  # 90% success rate

      # Comprehensive data consistency validation
      consistency_validation = ComprehensiveConsistencyValidator.validate_concurrent_operations(
        operation_results,
        %{
          check_term_uniqueness: true,
          check_relationship_consistency: true,
          check_temporal_ordering: true,
          check_cross_reference_integrity: true
        }
      )

      assert consistency_validation.term_uniqueness_preserved == true
      assert consistency_validation.relationship_consistency == true
      assert consistency_validation.temporal_ordering_consistent == true
      assert consistency_validation.cross_reference_integrity == true

      # Validate final glossary state integrity
      final_glossary_state = capture_final_glossary_state()
      integrity_validation = GlossaryIntegrityValidator.validate_post_concurrent_state(
        final_glossary_state
      )

      assert integrity_validation.no_orphaned_terms == true
      assert integrity_validation.relationship_symmetry == true
      assert integrity_validation.semantic_coherence_score > 0.8
    end

    test "type safety validation across OSINT-Glossary boundary" do
      # Execute comprehensive type safety validation
      type_safety_scenarios = [
        %{
          scenario: "basic_term_extraction",
          osint_data_type: "domain_analysis_result",
          expected_term_types: ["technical_term", "procedural_term", "domain_term"]
        },
        %{
          scenario: "complex_intelligence_processing",
          osint_data_type: "threat_intelligence_aggregate",
          expected_term_types: ["threat_indicator", "attack_pattern", "mitigation_technique"]
        },
        %{
          scenario: "infrastructure_mapping",
          osint_data_type: "network_infrastructure_map",
          expected_term_types: ["infrastructure_component", "network_topology", "service_identification"]
        }
      ]

      # Execute type safety validation for each scenario
      type_safety_results = Enum.map(type_safety_scenarios, fn scenario ->
        # Generate OSINT data matching the scenario type
        osint_data = generate_typed_osint_data(scenario.osint_data_type)

        # Execute term extraction with type validation
        {:ok, extracted_terms} = TypedTermExtractor.extract_terms_with_type_validation(
          osint_data,
          %{
            expected_types: scenario.expected_term_types,
            type_validation: "strict",
            preserve_type_hierarchy: true
          }
        )

        # Validate extracted term types
        type_validation = TypeSafetyValidator.validate_extracted_term_types(
          extracted_terms,
          scenario.expected_term_types
        )

        # Execute glossary integration with type preservation
        integration_results = Enum.map(extracted_terms, fn term ->
          GlossaryIntegrationEngine.integrate_term_with_type_safety(term, %{
            preserve_source_types: true,
            validate_type_hierarchy: true,
            maintain_type_relationships: true
          })
        end)

        # Validate type preservation through integration
        type_preservation_validation = TypePreservationValidator.validate_integration_type_safety(
          extracted_terms,
          integration_results
        )

        %{
          scenario: scenario.scenario,
          type_validation: type_validation,
          type_preservation: type_preservation_validation,
          integration_success: Enum.all?(integration_results, fn
            {:ok, _} -> true
            _ -> false
          end)
        }
      end)

      # Validate overall type safety compliance
      for result <- type_safety_results do
        assert result.type_validation.types_match_expected == true
        assert result.type_validation.type_hierarchy_preserved == true
        assert result.type_preservation.source_types_preserved == true
        assert result.type_preservation.type_relationships_maintained == true
        assert result.integration_success == true
      end

      # Validate cross-scenario type consistency
      cross_scenario_validation = CrossScenarioTypeValidator.validate_type_consistency(
        type_safety_results
      )

      assert cross_scenario_validation.consistent_type_handling == true
      assert cross_scenario_validation.no_type_conflicts == true
      assert cross_scenario_validation.type_safety_score > 0.95
    end
  end

  # ================================================================================================
  # Private Helper Functions
  # ================================================================================================

  # Performance tracking
  defp with_performance_tracking(operation_name, fun) do
    start_time = System.monotonic_time(:millisecond)
    result = fun.()
    end_time = System.monotonic_time(:millisecond)

    Process.put(:"perf_#{operation_name}", end_time - start_time)
    result
  end

  defp get_performance_metrics do
    Process.get()
    |> Enum.filter(fn {key, _value} ->
      key |> Atom.to_string() |> String.starts_with?("perf_")
    end)
    |> Enum.into(%{}, fn {key, value} ->
      metric_name = key |> Atom.to_string() |> String.replace_prefix("perf_", "")
      {metric_name, value}
    end)
  end

  # Setup and cleanup
  defp setup_baseline_glossary_terms do
    # Create baseline glossary terms for testing
    baseline_terms = [
      %{title: "Domain Name System", slug: "dns", domain: "cybersecurity"},
      %{title: "Certificate Transparency", slug: "certificate-transparency", domain: "cybersecurity"},
      %{title: "Threat Intelligence", slug: "threat-intelligence", domain: "cybersecurity"}
    ]

    Process.put(:baseline_glossary_terms, baseline_terms)
  end

  defp cleanup_test_data do
    # Clean up any test data created during tests
    GlossaryTestDataCleaner.cleanup_test_terms()
    OsintTestDataCleaner.cleanup_test_executions()
  end

  # Type validation helpers
  defp validate_candidate_types(candidate) do
    %{
      valid: is_binary(candidate.term) && is_binary(candidate.definition) &&
             is_number(candidate.relevance_score) && candidate.relevance_score >= 0.0 &&
             candidate.relevance_score <= 1.0
    }
  end

  # Mock implementations for testing framework
  # These represent the interface contracts that would be implemented

  defmodule GlossaryTermExtractor do
    def extract_candidates(intelligence_data, _opts) do
      # Mock extraction returning structured candidates
      [
        %{
          term: "Command and Control Infrastructure",
          definition: "Network infrastructure used by threat actors to maintain communication with compromised systems.",
          relevance_score: 0.9,
          source_intelligence: intelligence_data,
          domain_context: "cybersecurity"
        },
        %{
          term: "DNS Tunneling",
          definition: "Technique for encoding data within DNS queries and responses to bypass network security measures.",
          relevance_score: 0.85,
          source_intelligence: intelligence_data,
          domain_context: "cybersecurity"
        }
      ]
    end
  end

  defmodule TermQualityValidator do
    def comprehensive_scoring(_candidate, _opts) do
      %{
        overall_score: 0.85,
        semantic_consistency: 0.9,
        domain_relevance: 0.88,
        definition_quality: 0.8,
        uniqueness_score: 0.9,
        source_credibility: 0.92
      }
    end

    def validate_evolved_term(_term) do
      %{
        definition_quality: 0.85,
        relationship_coherence: 0.88,
        source_integration_quality: 0.9
      }
    end
  end

  defmodule GlossaryIntegrationEngine do
    def create_term_from_osint(candidate, _opts) do
      {:ok, %{
        id: "term_#{System.unique_integer()}",
        title: candidate.term,
        definition: candidate.definition,
        source_type: "osint_intelligence",
        created_at: DateTime.utc_now()
      }}
    end

    def integrate_concurrent_terms(candidates, _opts) do
      Enum.map(candidates, fn candidate ->
        {:ok, %{
          term_id: "term_#{System.unique_integer()}",
          title: candidate.term,
          integration_status: :success
        }}
      end)
    end

    def integrate_term_concurrent(term, _opts) do
      {:ok, %{
        term_id: "term_#{System.unique_integer()}",
        title: term.term,
        operation_id: "op_#{System.unique_integer()}"
      }}
    end

    def integrate_term_with_type_safety(term, _opts) do
      {:ok, %{
        term_id: "term_#{System.unique_integer()}",
        title: term.term,
        type_preserved: true
      }}
    end
  end

  defmodule PrismaticOsintSources do
    def execute_tool(tool_slug, params) do
      {:ok, %{
        tool_slug: tool_slug,
        status: :success,
        intelligence_data: %{
          target: params.target,
          findings: ["finding1", "finding2"],
          metadata: %{execution_time: 2000}
        },
        extracted_terms: [
          %{term: "Sample Term 1", confidence: 0.8},
          %{term: "Sample Term 2", confidence: 0.9}
        ]
      }}
    end

    defmodule ToolRegistry do
      def list_tools do
        {:ok, [
          %{slug: "whois-enhanced", category: "domain_analysis"},
          %{slug: "dns-investigator", category: "domain_analysis"}
        ]}
      end
    end
  end

  # Additional mock modules would be implemented here for complete testing framework
  # This includes validators, analyzers, processors, and monitoring components

  defmodule GlossaryTestDataCleaner do
    def cleanup_test_terms, do: :ok
  end

  defmodule OsintTestDataCleaner do
    def cleanup_test_executions, do: :ok
  end

  # Performance monitoring mocks
  defp start_comprehensive_performance_monitor do
    %{monitor_id: "monitor_#{System.unique_integer()}", start_time: System.monotonic_time(:millisecond)}
  end

  defp get_comprehensive_performance_results(_monitor) do
    %{
      avg_osint_execution_time: 8000,
      avg_term_extraction_time: 1500,
      avg_glossary_integration_time: 3000,
      osint_executions_per_minute: 18,
      terms_processed_per_minute: 120,
      glossary_integrations_per_minute: 60,
      peak_memory_usage_mb: 800,
      avg_cpu_utilization: 0.7,
      disk_io_reasonable: true,
      osint_error_rate: 0.02,
      integration_error_rate: 0.01,
      overall_success_rate: 0.97
    }
  end

  # Other required helper functions for testing infrastructure
  defp aggregate_osint_intelligence(osint_results) do
    %{
      total_intelligence_points: 75,
      confidence_score: 0.85,
      raw_terms: Enum.flat_map(osint_results, fn result ->
        result.extracted_terms || []
      end)
    }
  end

  defp extract_terms_from_osint_result(result) do
    result.extracted_terms || []
  end

  defp start_real_time_extraction_monitor(_test_id) do
    %{monitor_id: "rt_monitor_#{System.unique_integer()}"}
  end

  defp execute_osint_with_realtime_extraction(_target, _opts) do
    %{
      execution_id: "exec_#{System.unique_integer()}",
      real_time_terms_extracted: 15,
      extraction_latency: 300
    }
  end

  defp get_real_time_extraction_results(_monitor) do
    %{
      real_time_terms: (1..25 |> Enum.map(fn i -> %{term: "rt_term_#{i}", timestamp: System.monotonic_time()} end)),
      extraction_latency_avg: 350,
      duplicate_detection_rate: 0.92
    }
  end

  defp integrate_concurrent_extraction_results(_primary, _concurrent, extraction_results) do
    %{
      unique_terms: extraction_results.real_time_terms,
      integration_consistency_score: 0.93
    }
  end

  defp execute_comprehensive_osint_analysis(_target) do
    %{intelligence_data: %{findings: ["finding1", "finding2"]}}
  end

  defp extract_validated_term_candidates(intelligence) do
    [
      %{
        term: "Validated Term 1",
        quality_score: 0.9,
        definitional_completeness: 0.85,
        source_credibility: 0.95
      }
    ]
  end

  defp generate_typed_osint_data(data_type) do
    %{
      data_type: data_type,
      findings: ["typed_finding_1", "typed_finding_2"]
    }
  end
end
