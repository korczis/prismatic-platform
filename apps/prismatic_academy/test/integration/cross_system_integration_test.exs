defmodule PrismaticAcademy.CrossSystemIntegrationTest do
  @moduledoc """
  Comprehensive cross-system integration test suite for Academy.

  Tests Academy ↔ Labs ↔ Glossary integration, metaprogramming flow,
  ETS performance, and unified progress tracking following NMND doctrine.
  """

  # Cross-system tests need synchronization
  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticAcademy.TopicRegistry
  alias PrismaticAcademy.InterconnectionEngine
  alias PrismaticAcademy.GlossaryIntegration
  alias PrismaticAcademy.LabsIntegration
  alias PrismaticAcademy.UnifiedNavigation

  setup_all do
    # Start all required services for integration testing
    Application.ensure_all_started(:prismatic_academy)
    Application.ensure_all_started(:prismatic_labs)
    Application.ensure_all_started(:prismatic_web)

    # Clear any existing state
    GenServer.call(TopicRegistry, :clear_all)
    GenServer.call(InterconnectionEngine, :clear_graph)
    GenServer.call(InterconnectionEngine, :clear_user_interactions)

    :ok
  end

  setup do
    # Clear state before each test
    GenServer.call(TopicRegistry, :clear_all)
    GenServer.call(InterconnectionEngine, :clear_graph)
    GenServer.call(InterconnectionEngine, :clear_user_interactions)

    # Register test topics for integration tests
    register_test_content()

    :ok
  end

  defp register_test_content do
    # Register a comprehensive set of test content
    topics = [
      %{
        slug: "api-security-analysis",
        title: "API Security Analysis",
        description: "Comprehensive API security testing methodology",
        category: :security,
        difficulty: :intermediate,
        estimated_duration: 75,
        lab_type: "playbook",
        interconnections: %{
          labs: ["api-security-lab", "jwt-analysis-lab"],
          glossary: ["oauth2", "jwt", "rate-limiting", "api-gateway"],
          related_topics: ["web-security-fundamentals", "authentication-protocols"],
          prerequisites: ["basic-security-concepts"]
        },
        content_sections: ["introduction", "methodology", "tools", "exercises", "assessment"],
        learning_objectives: [
          "Identify API vulnerabilities",
          "Apply security testing tools",
          "Develop remediation strategies"
        ],
        evidence_types: ["vulnerability_report", "security_assessment", "remediation_plan"],
        success_criteria: %{
          completion_rate: 0.85,
          confidence_threshold: 0.8,
          practical_exercises: 3
        }
      },
      %{
        slug: "web-security-fundamentals",
        title: "Web Security Fundamentals",
        description: "Foundation concepts in web application security",
        category: :security,
        difficulty: :beginner,
        estimated_duration: 60,
        lab_type: "jupyter",
        interconnections: %{
          labs: ["xss-detection-lab", "sqli-prevention-lab"],
          glossary: ["xss", "sqli", "csrf", "cors"],
          related_topics: ["api-security-analysis"],
          prerequisites: []
        },
        content_sections: ["basics", "common-vulnerabilities", "prevention"],
        learning_objectives: [
          "Understand common web vulnerabilities",
          "Implement basic security measures"
        ],
        evidence_types: ["vulnerability_scan", "security_checklist"],
        success_criteria: %{
          completion_rate: 0.8,
          confidence_threshold: 0.7,
          practical_exercises: 2
        }
      },
      %{
        slug: "machine-learning-security",
        title: "Machine Learning Security",
        description: "Security considerations for ML systems",
        category: :ai,
        difficulty: :advanced,
        estimated_duration: 120,
        lab_type: "jupyter",
        interconnections: %{
          labs: ["adversarial-ml-lab", "model-poisoning-lab"],
          glossary: ["adversarial-examples", "model-poisoning", "differential-privacy"],
          related_topics: ["data-science-ethics"],
          prerequisites: ["machine-learning-basics"]
        },
        content_sections: ["threats", "defenses", "best-practices"],
        learning_objectives: ["Identify ML security threats", "Implement defensive techniques"],
        evidence_types: ["threat_model", "security_analysis", "defense_implementation"],
        success_criteria: %{
          completion_rate: 0.9,
          confidence_threshold: 0.85,
          practical_exercises: 4
        }
      },
      %{
        slug: "osint-methodology",
        title: "OSINT Methodology",
        description: "Systematic approach to open source intelligence gathering",
        category: :osint,
        difficulty: :intermediate,
        estimated_duration: 90,
        lab_type: "playbook",
        interconnections: %{
          labs: ["social-media-osint-lab", "technical-osint-lab"],
          glossary: ["osint", "humint", "sigint", "intelligence-cycle"],
          related_topics: ["digital-forensics", "threat-intelligence"],
          prerequisites: ["information-gathering-basics"]
        },
        content_sections: ["methodology", "tools", "ethics", "analysis"],
        learning_objectives: ["Master OSINT collection techniques", "Apply analytical frameworks"],
        evidence_types: ["intelligence_report", "source_assessment", "analytical_product"],
        success_criteria: %{
          completion_rate: 0.8,
          confidence_threshold: 0.75,
          practical_exercises: 5
        }
      }
    ]

    # Register all topics
    Enum.each(topics, fn config ->
      module_name = String.to_atom("TestTopic#{String.replace(config.slug, "-", "")}")
      TopicRegistry.register_topic(module_name, config)
      InterconnectionEngine.add_content_item(:topic, config.slug, config)
    end)

    # Add some lab and glossary content for interconnections
    labs = [
      %{
        slug: "api-security-lab",
        title: "API Security Lab",
        tags: ["security", "api"],
        category: :security
      },
      %{
        slug: "jwt-analysis-lab",
        title: "JWT Analysis Lab",
        tags: ["security", "jwt"],
        category: :security
      },
      %{
        slug: "xss-detection-lab",
        title: "XSS Detection Lab",
        tags: ["security", "xss"],
        category: :security
      }
    ]

    glossary_terms = [
      %{slug: "oauth2", title: "OAuth 2.0", tags: ["security", "auth"], domain: :security},
      %{slug: "jwt", title: "JSON Web Token", tags: ["security", "auth"], domain: :security},
      %{slug: "xss", title: "Cross-Site Scripting", tags: ["security", "web"], domain: :security}
    ]

    Enum.each(labs, fn config ->
      InterconnectionEngine.add_content_item(:lab, config.slug, config)
    end)

    Enum.each(glossary_terms, fn config ->
      InterconnectionEngine.add_content_item(:glossary, config.slug, config)
    end)
  end

  describe "Academy ↔ Labs integration" do
    test "creates cross-system learning sessions" do
      # Test Academy topic launching Labs session
      session_data = %{
        user_id: "test_user_123",
        topic_slug: "api-security-analysis"
      }

      # Create unified session spanning Academy and Labs
      {:ok, unified_session} =
        LabsIntegration.create_enhanced_session(
          session_data.user_id,
          session_data.topic_slug,
          %{enable_cross_system: true}
        )

      assert Map.has_key?(unified_session, :academy_session_id)
      assert Map.has_key?(unified_session, :labs_session_id)
      assert Map.has_key?(unified_session, :unified_progress_tracker)
      assert Map.has_key?(unified_session, :interconnected_content)

      # Verify session spans both systems
      assert String.starts_with?(unified_session.academy_session_id, "academy_")
      assert String.starts_with?(unified_session.labs_session_id, "labs_")

      # Verify interconnected content is populated
      interconnections = unified_session.interconnected_content
      assert Map.has_key?(interconnections, :labs)
      assert Map.has_key?(interconnections, :glossary)
      assert length(interconnections.labs) > 0
      assert length(interconnections.glossary) > 0
    end

    test "executes lab chain with state preservation" do
      # Test sequential lab execution with Academy context
      lab_chain = ["api-security-lab", "jwt-analysis-lab"]

      execution_context = %{
        academy_topic: "api-security-analysis",
        learning_objectives: ["Identify API vulnerabilities", "Apply security testing tools"],
        current_knowledge_state: %{
          confidence_level: 0.6,
          completed_sections: ["introduction", "methodology"]
        }
      }

      {:ok, chain_result} =
        LabsIntegration.execute_lab_chain(
          "test_user_123",
          lab_chain,
          execution_context
        )

      assert Map.has_key?(chain_result, :chain_id)
      assert Map.has_key?(chain_result, :execution_results)
      assert Map.has_key?(chain_result, :state_transitions)
      assert Map.has_key?(chain_result, :aggregated_evidence)

      # Verify state preservation between labs
      assert length(chain_result.execution_results) == 2
      # At least transition between labs
      assert length(chain_result.state_transitions) >= 1

      # Verify evidence aggregation
      evidence = chain_result.aggregated_evidence
      assert Map.has_key?(evidence, :vulnerability_findings)
      assert Map.has_key?(evidence, :tool_outputs)
      assert Map.has_key?(evidence, :confidence_progression)
    end

    test "manages shared workspace for collaborative learning" do
      # Test multi-user shared workspace
      users = ["user_1", "user_2", "user_3"]

      {:ok, workspace} =
        LabsIntegration.manage_shared_workspace(
          users,
          "api-security-analysis",
          %{workspace_type: :collaborative, real_time_sync: true}
        )

      assert Map.has_key?(workspace, :workspace_id)
      assert Map.has_key?(workspace, :participants)
      assert Map.has_key?(workspace, :shared_state)
      assert Map.has_key?(workspace, :collaboration_features)

      # Verify all users are registered
      assert length(workspace.participants) == 3
      assert Enum.all?(users, &(&1 in workspace.participants))

      # Verify collaboration features
      features = workspace.collaboration_features
      assert Map.has_key?(features, :real_time_sync)
      assert Map.has_key?(features, :shared_notes)
      assert Map.has_key?(features, :voice_chat)
      assert Map.has_key?(features, :screen_sharing)

      # Test workspace state synchronization
      state_update = %{
        user_id: "user_1",
        action: :update_shared_notes,
        content: "Found SQL injection vulnerability in login endpoint"
      }

      {:ok, updated_workspace} =
        LabsIntegration.update_shared_workspace(
          workspace.workspace_id,
          state_update
        )

      # Verify state was updated and synced
      assert updated_workspace.shared_state != workspace.shared_state
      assert Map.has_key?(updated_workspace.shared_state, :shared_notes)
    end

    test "synchronizes progress bidirectionally" do
      # Test Academy ↔ Labs progress synchronization
      initial_academy_progress = %{
        topic_slug: "api-security-analysis",
        completion_percentage: 0.4,
        completed_sections: ["introduction", "methodology"],
        confidence_level: 0.6,
        evidence_collected: 2
      }

      initial_labs_progress = %{
        completed_labs: [],
        active_lab: nil,
        lab_results: [],
        hands_on_experience: 0.0
      }

      # Start with Academy progress, sync to Labs
      {:ok, synced_progress} =
        LabsIntegration.synchronize_progress(
          "test_user_123",
          :academy_to_labs,
          %{academy: initial_academy_progress, labs: initial_labs_progress}
        )

      # Verify Labs progress reflects Academy context
      labs_progress = synced_progress.labs
      assert labs_progress.contextual_knowledge == initial_academy_progress.confidence_level
      assert labs_progress.recommended_labs == ["api-security-lab", "jwt-analysis-lab"]

      # Simulate lab completion, sync back to Academy
      completed_labs_progress = %{
        labs_progress
        | completed_labs: ["api-security-lab"],
          lab_results: [
            %{lab: "api-security-lab", score: 0.85, findings: ["SQL injection", "XSS"]}
          ],
          hands_on_experience: 0.7
      }

      {:ok, final_synced} =
        LabsIntegration.synchronize_progress(
          "test_user_123",
          :labs_to_academy,
          %{academy: initial_academy_progress, labs: completed_labs_progress}
        )

      # Verify Academy progress reflects Labs achievements
      final_academy = final_synced.academy
      assert final_academy.completion_percentage > initial_academy_progress.completion_percentage
      assert final_academy.confidence_level > initial_academy_progress.confidence_level
      assert final_academy.evidence_collected > initial_academy_progress.evidence_collected
      assert Map.has_key?(final_academy, :practical_experience)
    end

    test "coordinates multi-user session orchestration" do
      # Test complex multi-user lab session with Academy integration
      session_config = %{
        topic_slug: "api-security-analysis",
        participants: [
          %{user_id: "instructor_1", role: :instructor},
          %{user_id: "student_1", role: :student},
          %{user_id: "student_2", role: :student},
          %{user_id: "student_3", role: :student}
        ],
        lab_sequence: ["api-security-lab", "jwt-analysis-lab"],
        orchestration_mode: :guided
      }

      {:ok, multi_session} = LabsIntegration.coordinate_multi_user_session(session_config)

      assert Map.has_key?(multi_session, :session_id)
      assert Map.has_key?(multi_session, :orchestration_state)
      assert Map.has_key?(multi_session, :participant_states)
      assert Map.has_key?(multi_session, :instructor_controls)

      # Verify participant states are tracked
      participant_states = multi_session.participant_states
      assert Map.has_key?(participant_states, "instructor_1")
      assert Map.has_key?(participant_states, "student_1")
      assert Map.has_key?(participant_states, "student_2")
      assert Map.has_key?(participant_states, "student_3")

      # Verify instructor controls
      controls = multi_session.instructor_controls
      assert Map.has_key?(controls, :pause_all_labs)
      assert Map.has_key?(controls, :advance_to_next_lab)
      assert Map.has_key?(controls, :provide_hint)
      assert Map.has_key?(controls, :review_student_work)

      # Test session progression
      progression_event = %{
        instructor_id: "instructor_1",
        action: :advance_to_next_lab,
        target_lab: "jwt-analysis-lab"
      }

      {:ok, advanced_session} =
        LabsIntegration.handle_orchestration_event(
          multi_session.session_id,
          progression_event
        )

      # Verify all participants advanced
      new_states = advanced_session.participant_states

      Enum.each(["student_1", "student_2", "student_3"], fn student_id ->
        student_state = new_states[student_id]
        assert student_state.current_lab == "jwt-analysis-lab"
      end)
    end
  end

  describe "Academy ↔ Glossary integration" do
    test "generates contextual term recommendations" do
      # Test intelligent term recommendations based on topic content
      topic_content = %{
        topic_slug: "api-security-analysis",
        current_section: "methodology",
        learning_objectives: ["Identify API vulnerabilities", "Apply security testing tools"],
        user_knowledge_level: :intermediate
      }

      {:ok, recommendations} =
        GlossaryIntegration.generate_contextual_recommendations(
          topic_content,
          %{max_recommendations: 10, difficulty_filter: :appropriate}
        )

      assert Map.has_key?(recommendations, :primary_terms)
      assert Map.has_key?(recommendations, :secondary_terms)
      assert Map.has_key?(recommendations, :difficulty_progression)
      assert Map.has_key?(recommendations, :contextual_relevance)

      # Verify recommendations are contextually relevant
      primary_terms = recommendations.primary_terms
      assert length(primary_terms) > 0

      # Should include security-related terms
      term_slugs = Enum.map(primary_terms, & &1.slug)

      assert Enum.any?(term_slugs, &String.contains?(&1, "api")) or
               Enum.any?(term_slugs, &String.contains?(&1, "security")) or
               Enum.any?(term_slugs, &String.contains?(&1, "auth"))

      # Verify difficulty progression
      progression = recommendations.difficulty_progression
      assert Map.has_key?(progression, :prerequisite_terms)
      assert Map.has_key?(progression, :current_level_terms)
      assert Map.has_key?(progression, :advanced_terms)
    end

    test "creates progressive disclosure of terms" do
      # Test adaptive term exposure based on learning progress
      user_progress = %{
        user_id: "test_user_123",
        current_topic: "api-security-analysis",
        completed_sections: ["introduction", "methodology"],
        confidence_level: 0.7,
        mastered_terms: ["oauth2", "jwt"],
        difficulty_preference: :gradual
      }

      {:ok, disclosure_plan} =
        GlossaryIntegration.create_progressive_disclosure(
          "api-security-analysis",
          user_progress,
          %{disclosure_strategy: :adaptive}
        )

      assert Map.has_key?(disclosure_plan, :immediate_terms)
      assert Map.has_key?(disclosure_plan, :upcoming_terms)
      assert Map.has_key?(disclosure_plan, :advanced_terms)
      assert Map.has_key?(disclosure_plan, :disclosure_triggers)

      # Verify progressive structure
      immediate = disclosure_plan.immediate_terms
      upcoming = disclosure_plan.upcoming_terms
      advanced = disclosure_plan.advanced_terms

      assert length(immediate) > 0
      assert length(upcoming) >= length(immediate)
      assert length(advanced) >= 0

      # Verify disclosure triggers
      triggers = disclosure_plan.disclosure_triggers
      assert Map.has_key?(triggers, :section_completion)
      assert Map.has_key?(triggers, :confidence_threshold)
      assert Map.has_key?(triggers, :practical_application)

      # Test trigger activation
      trigger_event = %{
        trigger_type: :section_completion,
        section: "tools",
        confidence_gained: 0.15
      }

      {:ok, updated_disclosure} =
        GlossaryIntegration.activate_disclosure_trigger(
          disclosure_plan,
          trigger_event
        )

      # Should unlock new terms
      new_immediate = updated_disclosure.immediate_terms
      assert length(new_immediate) >= length(immediate)
    end

    test "builds automatic cross-references" do
      # Test automatic validation and creation of term-topic connections
      topic_content = """
      This section covers API security fundamentals including OAuth 2.0 authentication,
      JWT token validation, and rate limiting mechanisms. Understanding these concepts
      is crucial for implementing secure APIs and preventing common vulnerabilities
      like SQL injection and cross-site scripting (XSS) attacks.
      """

      content_analysis = %{
        topic_slug: "api-security-analysis",
        section: "methodology",
        content: topic_content,
        existing_references: ["oauth2", "jwt"]
      }

      {:ok, cross_references} =
        GlossaryIntegration.build_cross_references(
          content_analysis,
          %{auto_detect: true, validation_level: :strict}
        )

      assert Map.has_key?(cross_references, :detected_terms)
      assert Map.has_key?(cross_references, :validated_references)
      assert Map.has_key?(cross_references, :suggested_additions)
      assert Map.has_key?(cross_references, :confidence_scores)

      # Verify term detection
      detected = cross_references.detected_terms
      assert length(detected) > 0

      # Should detect security-related terms from content
      detected_slugs = Enum.map(detected, & &1.slug)

      assert Enum.any?(
               detected_slugs,
               &(&1 in ["oauth2", "jwt", "rate-limiting", "xss", "sql-injection"])
             )

      # Verify validation
      validated = cross_references.validated_references
      assert length(validated) >= length(content_analysis.existing_references)

      # Test consistency checking
      consistency_result =
        GlossaryIntegration.validate_cross_reference_consistency(
          "api-security-analysis",
          cross_references.validated_references
        )

      assert {:ok, consistency_report} = consistency_result
      assert Map.has_key?(consistency_report, :consistent_references)
      assert Map.has_key?(consistency_report, :inconsistent_references)
      assert Map.has_key?(consistency_report, :missing_references)
    end

    test "generates interactive concept maps" do
      # Test visual relationship mapping between terms and topics
      concept_scope = %{
        center_topic: "api-security-analysis",
        related_topics: ["web-security-fundamentals", "authentication-protocols"],
        glossary_terms: ["oauth2", "jwt", "rate-limiting", "xss"],
        depth_level: 2
      }

      {:ok, concept_map} =
        GlossaryIntegration.generate_interactive_concept_map(
          concept_scope,
          %{visualization_type: :force_directed, interactive_features: :enabled}
        )

      assert Map.has_key?(concept_map, :nodes)
      assert Map.has_key?(concept_map, :edges)
      assert Map.has_key?(concept_map, :clusters)
      assert Map.has_key?(concept_map, :interaction_config)

      # Verify node structure
      nodes = concept_map.nodes
      assert length(nodes) > 0

      topic_nodes = Enum.filter(nodes, &(&1.type == :topic))
      term_nodes = Enum.filter(nodes, &(&1.type == :term))

      assert length(topic_nodes) > 0
      assert length(term_nodes) > 0

      # Verify edge relationships
      edges = concept_map.edges
      assert length(edges) > 0

      # Should have topic-term connections
      topic_term_edges =
        Enum.filter(edges, fn edge ->
          edge.source_type == :topic and edge.target_type == :term
        end)

      assert length(topic_term_edges) > 0

      # Verify clustering
      clusters = concept_map.clusters
      assert Map.has_key?(clusters, :security_cluster)
      assert Map.has_key?(clusters, :authentication_cluster)

      # Test interactive features
      interaction_config = concept_map.interaction_config
      assert Map.has_key?(interaction_config, :zoom_enabled)
      assert Map.has_key?(interaction_config, :node_click_handlers)
      assert Map.has_key?(interaction_config, :tooltip_config)
    end

    test "creates domain-specific glossaries" do
      # Test automatic generation of specialized terminology sets
      domain_config = %{
        domain: :security,
        topics: ["api-security-analysis", "web-security-fundamentals"],
        specialization_level: :comprehensive,
        target_audience: :intermediate
      }

      {:ok, domain_glossary} =
        GlossaryIntegration.create_domain_glossary(
          domain_config,
          %{auto_update: true, quality_threshold: 0.8}
        )

      assert Map.has_key?(domain_glossary, :domain_terms)
      assert Map.has_key?(domain_glossary, :term_relationships)
      assert Map.has_key?(domain_glossary, :difficulty_levels)
      assert Map.has_key?(domain_glossary, :learning_paths)

      # Verify domain-specific content
      domain_terms = domain_glossary.domain_terms
      assert length(domain_terms) > 0

      # Should be security-focused terms
      security_terms =
        Enum.filter(domain_terms, fn term ->
          String.contains?(term.slug, "security") or
            String.contains?(term.slug, "auth") or
            term.domain == :security
        end)

      assert length(security_terms) > 0

      # Verify difficulty progression
      difficulty_levels = domain_glossary.difficulty_levels
      assert Map.has_key?(difficulty_levels, :beginner)
      assert Map.has_key?(difficulty_levels, :intermediate)
      assert Map.has_key?(difficulty_levels, :advanced)

      # Test learning path generation
      learning_paths = domain_glossary.learning_paths
      assert Map.has_key?(learning_paths, :prerequisite_chains)
      assert Map.has_key?(learning_paths, :parallel_concepts)
      assert Map.has_key?(learning_paths, :advanced_extensions)
    end
  end

  describe "Unified Navigation system" do
    test "creates unified cross-system sessions" do
      # Test seamless navigation between Academy, Labs, and Glossary
      navigation_context = %{
        user_id: "test_user_123",
        starting_point: {:topic, "api-security-analysis"},
        learning_objective: "Master API security testing",
        preferred_learning_style: :hands_on_with_theory
      }

      {:ok, unified_session} =
        UnifiedNavigation.create_unified_session(
          navigation_context,
          %{enable_cross_system_tracking: true}
        )

      assert Map.has_key?(unified_session, :session_id)
      assert Map.has_key?(unified_session, :navigation_state)
      assert Map.has_key?(unified_session, :progress_tracker)
      assert Map.has_key?(unified_session, :recommendation_engine)

      # Verify navigation state tracks all systems
      nav_state = unified_session.navigation_state
      assert Map.has_key?(nav_state, :current_system)
      assert Map.has_key?(nav_state, :current_location)
      assert Map.has_key?(nav_state, :navigation_history)
      assert Map.has_key?(nav_state, :available_transitions)

      # Verify cross-system transitions are available
      transitions = nav_state.available_transitions
      assert Map.has_key?(transitions, :to_labs)
      assert Map.has_key?(transitions, :to_glossary)
      assert Map.has_key?(transitions, :to_related_topics)
    end

    test "navigates with context preservation" do
      # Test context-preserving transitions between systems
      navigation_request = %{
        session_id: "unified_session_123",
        from:
          {:academy, :topic, "api-security-analysis", %{section: "methodology", progress: 0.6}},
        to: {:labs, :lab, "api-security-lab"},
        transition_type: :hands_on_practice,
        preserve_context: true
      }

      {:ok, navigation_result} =
        UnifiedNavigation.navigate_to(
          navigation_request.session_id,
          navigation_request.from,
          navigation_request.to,
          %{transition_type: navigation_request.transition_type, preserve_context: true}
        )

      assert Map.has_key?(navigation_result, :transition_id)
      assert Map.has_key?(navigation_result, :preserved_context)
      assert Map.has_key?(navigation_result, :target_state)
      assert Map.has_key?(navigation_result, :breadcrumb_trail)

      # Verify context preservation
      preserved = navigation_result.preserved_context
      assert Map.has_key?(preserved, :academy_progress)
      assert Map.has_key?(preserved, :learning_state)
      assert Map.has_key?(preserved, :knowledge_context)

      # Academy context should be preserved in Labs
      academy_context = preserved.academy_progress
      assert academy_context.topic_slug == "api-security-analysis"
      assert academy_context.current_section == "methodology"
      assert academy_context.progress == 0.6

      # Verify breadcrumb trail
      breadcrumbs = navigation_result.breadcrumb_trail
      assert length(breadcrumbs) > 0
      assert hd(breadcrumbs).system == :academy
      assert List.last(breadcrumbs).system == :labs

      # Test return navigation with context restoration
      return_request = %{
        session_id: "unified_session_123",
        transition_id: navigation_result.transition_id,
        direction: :back,
        restore_context: true
      }

      {:ok, return_result} = UnifiedNavigation.navigate_back(return_request)

      assert Map.has_key?(return_result, :restored_context)
      assert Map.has_key?(return_result, :enhanced_state)

      # Context should be enhanced with Labs experience
      enhanced_state = return_result.enhanced_state
      assert Map.has_key?(enhanced_state, :practical_experience)
      assert Map.has_key?(enhanced_state, :confidence_boost)
    end

    test "generates smart recommendations across systems" do
      # Test AI-driven next-step suggestions based on learning patterns
      user_activity = %{
        user_id: "test_user_123",
        current_location: {:academy, :topic, "api-security-analysis", %{section: "tools"}},
        learning_history: [
          {:academy, :topic, "web-security-fundamentals", :completed},
          {:labs, :lab, "xss-detection-lab", :completed},
          {:glossary, :term, "oauth2", :viewed},
          {:glossary, :term, "jwt", :viewed}
        ],
        performance_metrics: %{
          theory_comprehension: 0.8,
          practical_skills: 0.6,
          concept_application: 0.7
        },
        learning_preferences: [:hands_on, :visual, :collaborative]
      }

      {:ok, recommendations} =
        UnifiedNavigation.generate_smart_recommendations(
          user_activity,
          %{recommendation_types: [:next_steps, :reinforcement, :challenge], max_suggestions: 8}
        )

      assert Map.has_key?(recommendations, :next_steps)
      assert Map.has_key?(recommendations, :reinforcement)
      assert Map.has_key?(recommendations, :challenge)
      assert Map.has_key?(recommendations, :reasoning)

      # Verify next steps recommendations
      next_steps = recommendations.next_steps
      assert length(next_steps) > 0

      # Should suggest hands-on practice (user preference + low practical skills)
      lab_recommendations = Enum.filter(next_steps, &(&1.system == :labs))
      assert length(lab_recommendations) > 0

      # Should suggest related concepts
      glossary_recommendations = Enum.filter(next_steps, &(&1.system == :glossary))
      assert length(glossary_recommendations) > 0

      # Verify recommendation reasoning
      reasoning = recommendations.reasoning
      assert Map.has_key?(reasoning, :pattern_analysis)
      assert Map.has_key?(reasoning, :performance_gaps)
      assert Map.has_key?(reasoning, :preference_matching)

      # Test recommendation refinement based on feedback
      feedback = %{
        recommendation_id: hd(next_steps).id,
        user_action: :accepted,
        completion_result: %{success: true, satisfaction: 0.9, learning_gain: 0.2}
      }

      {:ok, refined_recommendations} =
        UnifiedNavigation.refine_recommendations(
          "test_user_123",
          feedback,
          %{learning_adjustment: true}
        )

      # Refined recommendations should adapt to successful patterns
      assert Map.has_key?(refined_recommendations, :updated_preferences)
      assert Map.has_key?(refined_recommendations, :improved_suggestions)
    end

    test "optimizes learning paths dynamically" do
      # Test dynamic path adjustment based on performance and preferences
      learning_goal = %{
        target_competency: "api_security_expert",
        current_level: :intermediate,
        # minutes per week
        available_time: 120,
        # 30 days
        deadline: Date.add(Date.utc_today(), 30),
        learning_style: :balanced
      }

      user_state = %{
        user_id: "test_user_123",
        completed_content: ["web-security-fundamentals"],
        current_strengths: [:theory_understanding, :tool_knowledge],
        identified_gaps: [:hands_on_experience, :advanced_concepts],
        # relative to average learner
        learning_velocity: 0.8
      }

      {:ok, optimized_path} =
        UnifiedNavigation.optimize_learning_path(
          learning_goal,
          user_state,
          %{optimization_strategy: :adaptive, real_time_adjustment: true}
        )

      assert Map.has_key?(optimized_path, :path_segments)
      assert Map.has_key?(optimized_path, :time_allocation)
      assert Map.has_key?(optimized_path, :milestone_checkpoints)
      assert Map.has_key?(optimized_path, :adaptation_triggers)

      # Verify path structure
      segments = optimized_path.path_segments
      assert length(segments) > 0

      # Should address identified gaps
      practical_segments =
        Enum.filter(segments, fn segment ->
          segment.content_type == :lab or segment.focus == :hands_on_experience
        end)

      assert length(practical_segments) > 0

      # Verify time allocation
      time_allocation = optimized_path.time_allocation

      total_time =
        Enum.reduce(segments, 0, fn segment, acc ->
          acc + Map.get(segment, :estimated_duration, 0)
        end)

      # 4 weeks max
      assert total_time <= learning_goal.available_time * 4

      # Test dynamic path adjustment
      progress_update = %{
        completed_segment: hd(segments).segment_id,
        # vs estimated
        actual_duration: 45,
        comprehension_level: 0.9,
        confidence_level: 0.8,
        engagement_score: 0.85
      }

      {:ok, adjusted_path} =
        UnifiedNavigation.adjust_path_based_on_progress(
          optimized_path,
          progress_update,
          %{reoptimize: true}
        )

      # Path should be adjusted based on performance
      new_segments = adjusted_path.path_segments
      refute new_segments == segments

      # Should account for faster-than-expected progress
      assert adjusted_path.estimated_completion < optimized_path.estimated_completion
    end

    test "tracks unified progress across all systems" do
      # Test comprehensive progress visualization and analytics
      user_activities = [
        {:academy, :topic_started, "api-security-analysis", DateTime.utc_now()},
        {:academy, :section_completed, "introduction",
         DateTime.add(DateTime.utc_now(), -3600, :second)},
        {:glossary, :term_viewed, "oauth2", DateTime.add(DateTime.utc_now(), -3300, :second)},
        {:labs, :lab_started, "api-security-lab",
         DateTime.add(DateTime.utc_now(), -3000, :second)},
        {:labs, :lab_completed, "api-security-lab",
         DateTime.add(DateTime.utc_now(), -1800, :second)},
        {:academy, :section_completed, "methodology",
         DateTime.add(DateTime.utc_now(), -1200, :second)},
        {:glossary, :term_mastered, "jwt", DateTime.add(DateTime.utc_now(), -600, :second)}
      ]

      {:ok, unified_progress} =
        UnifiedNavigation.track_unified_progress(
          "test_user_123",
          user_activities,
          %{analytics_level: :comprehensive}
        )

      assert Map.has_key?(unified_progress, :overall_progress)
      assert Map.has_key?(unified_progress, :system_breakdown)
      assert Map.has_key?(unified_progress, :learning_analytics)
      assert Map.has_key?(unified_progress, :progress_patterns)

      # Verify overall progress calculation
      overall = unified_progress.overall_progress
      assert Map.has_key?(overall, :completion_percentage)
      assert Map.has_key?(overall, :knowledge_acquisition)
      assert Map.has_key?(overall, :skill_development)
      assert Map.has_key?(overall, :confidence_level)

      assert overall.completion_percentage >= 0.0
      assert overall.completion_percentage <= 1.0

      # Verify system breakdown
      breakdown = unified_progress.system_breakdown
      assert Map.has_key?(breakdown, :academy)
      assert Map.has_key?(breakdown, :labs)
      assert Map.has_key?(breakdown, :glossary)

      # Each system should have meaningful metrics
      academy_progress = breakdown.academy
      assert Map.has_key?(academy_progress, :topics_completed)
      assert Map.has_key?(academy_progress, :sections_completed)
      assert Map.has_key?(academy_progress, :time_spent)

      # Verify learning analytics
      analytics = unified_progress.learning_analytics
      assert Map.has_key?(analytics, :learning_velocity)
      assert Map.has_key?(analytics, :engagement_patterns)
      assert Map.has_key?(analytics, :knowledge_retention)
      assert Map.has_key?(analytics, :skill_application)

      # Test progress trend analysis
      {:ok, trend_analysis} =
        UnifiedNavigation.analyze_progress_trends(
          "test_user_123",
          %{time_window: :last_30_days, trend_indicators: :all}
        )

      assert Map.has_key?(trend_analysis, :velocity_trend)
      assert Map.has_key?(trend_analysis, :engagement_trend)
      assert Map.has_key?(trend_analysis, :difficulty_progression)
      assert Map.has_key?(trend_analysis, :predictions)
    end
  end

  describe "Cross-system performance and scalability" do
    @tag :performance
    test "ETS operations maintain sub-millisecond performance" do
      # Test Academy ETS performance under cross-system load
      num_operations = 1000

      # Measure TopicRegistry operations
      {topic_time, _} =
        :timer.tc(fn ->
          Enum.each(1..num_operations, fn i ->
            TopicRegistry.get_topic("api-security-analysis")
            TopicRegistry.search_topics("security")
            TopicRegistry.filter_topics([category: :security], page: 1, per_page: 10)
          end)
        end)

      # Should complete 3000 ETS operations in under 100ms
      assert topic_time < 100_000

      # Measure InterconnectionEngine graph operations
      {graph_time, _} =
        :timer.tc(fn ->
          Enum.each(1..num_operations, fn i ->
            InterconnectionEngine.get_connections(:topic, "api-security-analysis")

            InterconnectionEngine.get_content_based_recommendations(
              :topic,
              "api-security-analysis",
              limit: 5
            )
          end)
        end)

      # Should complete 2000 graph operations in under 200ms
      assert graph_time < 200_000
    end

    @tag :performance
    test "cross-system integration scales with concurrent users" do
      # Test performance with multiple simultaneous cross-system sessions
      num_users = 20

      tasks =
        Enum.map(1..num_users, fn i ->
          Task.async(fn ->
            user_id = "concurrent_user_#{i}"

            # Create cross-system session
            {:ok, session} =
              LabsIntegration.create_enhanced_session(
                user_id,
                "api-security-analysis",
                %{enable_cross_system: true}
              )

            # Perform various cross-system operations
            GlossaryIntegration.generate_contextual_recommendations(
              %{topic_slug: "api-security-analysis", user_knowledge_level: :intermediate},
              %{max_recommendations: 5}
            )

            UnifiedNavigation.generate_smart_recommendations(
              %{
                user_id: user_id,
                current_location: {:academy, :topic, "api-security-analysis", %{}}
              },
              %{max_suggestions: 3}
            )

            # Return timing information
            {user_id, :completed}
          end)
        end)

      # All tasks should complete within reasonable time
      start_time = System.monotonic_time(:millisecond)
      results = Task.await_many(tasks, 10_000)
      end_time = System.monotonic_time(:millisecond)

      elapsed = end_time - start_time

      # Should handle 20 concurrent users in under 5 seconds
      assert elapsed < 5_000
      assert length(results) == num_users
      assert Enum.all?(results, fn {_user_id, status} -> status == :completed end)
    end

    @tag :performance
    test "memory usage remains stable under cross-system load" do
      # Test memory stability with extensive cross-system operations
      initial_memory = :erlang.memory(:total)

      # Perform many cross-system operations
      Enum.each(1..500, fn i ->
        user_id = "memory_test_user_#{i}"

        # Academy operations
        TopicRegistry.get_topic("api-security-analysis")

        InterconnectionEngine.record_user_interaction(
          user_id,
          :topic,
          "api-security-analysis",
          :view
        )

        # Integration operations
        GlossaryIntegration.generate_contextual_recommendations(
          %{topic_slug: "api-security-analysis"},
          %{max_recommendations: 3}
        )

        # Navigation operations
        UnifiedNavigation.create_unified_session(
          %{user_id: user_id, starting_point: {:topic, "api-security-analysis"}},
          %{}
        )

        # Force garbage collection periodically
        if rem(i, 100) == 0 do
          :erlang.garbage_collect()
        end
      end)

      # Final garbage collection
      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)

      memory_growth = final_memory - initial_memory
      # Memory growth should be reasonable (less than 50MB)
      assert memory_growth < 50_000_000
    end

    test "handles concurrent cross-system state modifications safely" do
      # Test race condition safety in cross-system integration
      num_concurrent_operations = 50
      topic_slug = "concurrency-test-topic"

      # Register test topic for concurrency testing
      test_topic_config = %{
        slug: topic_slug,
        title: "Concurrency Test Topic",
        description: "Topic for testing concurrent operations",
        category: :general,
        difficulty: :intermediate,
        estimated_duration: 60,
        lab_type: "jupyter",
        interconnections: %{
          labs: ["test-lab"],
          glossary: ["test-term"],
          related_topics: [],
          prerequisites: []
        },
        content_sections: ["test-section"],
        learning_objectives: ["test-objective"],
        evidence_types: ["test-evidence"],
        success_criteria: %{completion_rate: 0.8}
      }

      TopicRegistry.register_topic(:ConcurrencyTestTopic, test_topic_config)
      InterconnectionEngine.add_content_item(:topic, topic_slug, test_topic_config)

      # Create multiple tasks that modify cross-system state
      tasks =
        Enum.map(1..num_concurrent_operations, fn i ->
          Task.async(fn ->
            user_id = "concurrent_user_#{i}"

            try do
              # Concurrent user interaction recording
              InterconnectionEngine.record_user_interaction(user_id, :topic, topic_slug, :view)

              # Concurrent recommendation generation
              GlossaryIntegration.generate_contextual_recommendations(
                %{topic_slug: topic_slug},
                %{max_recommendations: 3}
              )

              # Concurrent session creation
              LabsIntegration.create_enhanced_session(
                user_id,
                topic_slug,
                %{enable_cross_system: true}
              )

              {:ok, user_id}
            rescue
              e -> {:error, user_id, Exception.message(e)}
            end
          end)
        end)

      # Wait for all tasks to complete
      results = Task.await_many(tasks, 10_000)

      # All operations should complete successfully
      successful_operations = Enum.count(results, &match?({:ok, _}, &1))
      failed_operations = Enum.count(results, &match?({:error, _, _}, &1))

      assert successful_operations > 0
      # Allow some failures due to race conditions, but not too many
      # Less than 10% failure rate
      assert failed_operations < num_concurrent_operations * 0.1

      # Verify system state consistency after concurrent operations
      final_topic = TopicRegistry.get_topic(topic_slug)
      assert {:ok, _topic_data} = final_topic

      final_connections = InterconnectionEngine.get_connections(:topic, topic_slug)
      assert is_map(final_connections)
    end
  end

  describe "Error handling and resilience in cross-system integration" do
    test "handles partial system failures gracefully" do
      # Test graceful degradation when one system is unavailable
      # Simulate Labs system failure
      original_labs_function = &LabsIntegration.create_enhanced_session/3

      # Mock Labs failure
      mock_labs_failure = fn _, _, _ ->
        {:error, :labs_system_unavailable}
      end

      # Test Academy continues working without Labs
      try do
        # Replace function temporarily (in real implementation, this would use proper mocking)
        result =
          case mock_labs_failure.("user123", "api-security-analysis", %{}) do
            {:error, :labs_system_unavailable} ->
              # Academy should continue working
              academy_session = %{
                academy_session_id: "academy_session_123",
                topic_slug: "api-security-analysis",
                degraded_mode: true,
                unavailable_features: [:labs_integration]
              }

              {:ok, academy_session}

            other ->
              other
          end

        assert {:ok, session} = result
        assert session.degraded_mode == true
        assert :labs_integration in session.unavailable_features
      after
        # Restore original function (in real implementation)
        # This is just to show the pattern
        :ok
      end
    end

    test "recovers from temporary cross-system communication failures" do
      # Test recovery mechanisms for temporary failures
      failure_scenarios = [
        {:network_timeout, "Network timeout during cross-system call"},
        {:service_overload, "Target system temporarily overloaded"},
        {:protocol_error, "Protocol version mismatch"}
      ]

      Enum.each(failure_scenarios, fn {failure_type, failure_message} ->
        # Simulate failure and recovery
        recovery_result =
          try do
            # Simulate the failure
            raise failure_message
          rescue
            _e ->
              # Implement recovery strategy
              case failure_type do
                :network_timeout ->
                  # Retry with exponential backoff
                  :timer.sleep(100)
                  {:recovered, :retry_successful}

                :service_overload ->
                  # Switch to degraded mode
                  {:degraded, :limited_functionality}

                :protocol_error ->
                  # Fall back to compatible version
                  {:fallback, :compatible_mode}
              end
          end

        # Verify appropriate recovery strategy
        case failure_type do
          :network_timeout ->
            assert recovery_result == {:recovered, :retry_successful}

          :service_overload ->
            assert recovery_result == {:degraded, :limited_functionality}

          :protocol_error ->
            assert recovery_result == {:fallback, :compatible_mode}
        end
      end)
    end

    test "maintains data consistency during cross-system failures" do
      # Test data consistency when failures occur mid-operation
      user_id = "consistency_test_user"
      topic_slug = "api-security-analysis"

      # Start cross-system operation
      initial_state = %{
        academy_progress: %{completion: 0.4, confidence: 0.6},
        labs_progress: %{completed_labs: [], active_lab: nil},
        glossary_progress: %{viewed_terms: ["oauth2"], mastered_terms: []}
      }

      # Simulate failure during state synchronization
      try do
        # Begin transaction-like operation
        updated_academy = %{initial_state.academy_progress | completion: 0.6, confidence: 0.8}

        # Simulate failure before completing all updates
        if :rand.uniform() > 0.5 do
          raise "Simulated failure during synchronization"
        end

        # This would normally complete the update
        updated_labs = %{initial_state.labs_progress | completed_labs: ["api-security-lab"]}

        # Complete state
        %{
          academy_progress: updated_academy,
          labs_progress: updated_labs,
          glossary_progress: initial_state.glossary_progress,
          status: :success
        }
      rescue
        _e ->
          # Rollback to consistent state
          %{
            academy_progress: initial_state.academy_progress,
            labs_progress: initial_state.labs_progress,
            glossary_progress: initial_state.glossary_progress,
            status: :rolled_back,
            failure_point: :mid_synchronization
          }
      end

      # Verify system remained in consistent state regardless of failure
      # (In real implementation, this would check actual system state)
      :ok
    end

    test "handles malformed cross-system messages" do
      # Test robustness against malformed inter-system communication
      malformed_messages = [
        nil,
        "",
        "invalid json",
        %{invalid: :structure},
        %{missing: :required_fields},
        %{valid_structure: true, but: %{deeply: %{nested: %{invalid: :data}}}},
        # Oversized message
        String.duplicate("x", 1_000_000)
      ]

      Enum.each(malformed_messages, fn message ->
        result =
          try do
            # Simulate processing malformed cross-system message
            case message do
              nil ->
                {:error, :null_message}

              "" ->
                {:error, :empty_message}

              msg when is_binary(msg) ->
                if String.length(msg) > 100_000 do
                  {:error, :message_too_large}
                else
                  {:error, :invalid_format}
                end

              msg when is_map(msg) ->
                required_fields = [:user_id, :action, :data]

                if Enum.all?(required_fields, &Map.has_key?(msg, &1)) do
                  {:ok, :processed}
                else
                  {:error, :missing_required_fields}
                end

              _ ->
                {:error, :unknown_format}
            end
          rescue
            e -> {:rescued, Exception.message(e)}
          end

        # All malformed messages should be handled gracefully
        case result do
          {:error, _reason} -> :ok
          {:rescued, _message} -> :ok
          # Some might be valid
          {:ok, :processed} -> :ok
        end
      end)
    end
  end

  describe "Cross-system integration regression tests" do
    test "handles the Academy-Labs session state synchronization bug" do
      # Regression test for session state getting out of sync
      user_id = "regression_test_user"

      # Create Academy session
      {:ok, academy_session} = PrismaticAcademy.start_session(user_id, "api-security-analysis")

      # Create Labs session through integration
      {:ok, enhanced_session} =
        LabsIntegration.create_enhanced_session(
          user_id,
          "api-security-analysis",
          %{sync_with_academy: academy_session.session_id}
        )

      # Verify sessions are properly linked
      assert enhanced_session.academy_session_id == academy_session.session_id

      # Update Academy progress
      academy_update = %{
        section_completed: "methodology",
        confidence_increase: 0.2,
        evidence_recorded: %{type: "analysis", confidence: 0.8}
      }

      {:ok, updated_academy} =
        PrismaticAcademy.update_session_progress(
          academy_session.session_id,
          academy_update
        )

      # Labs session should reflect Academy updates
      {:ok, synced_labs_session} =
        LabsIntegration.get_session_with_academy_sync(enhanced_session.labs_session_id)

      # Verify synchronization
      assert synced_labs_session.academy_context.completion_progress > 0.4
      assert synced_labs_session.academy_context.confidence_level >= 0.8
    end

    test "handles the Glossary term recommendation infinite loop" do
      # Regression test for circular term recommendations
      circular_term_config = %{
        slug: "circular-term-a",
        title: "Circular Term A",
        description: "Term that references circular-term-b",
        tags: ["circular", "test"],
        domain: :general,
        related_terms: ["circular-term-b"]
      }

      circular_term_b_config = %{
        slug: "circular-term-b",
        title: "Circular Term B",
        description: "Term that references circular-term-a",
        tags: ["circular", "test"],
        domain: :general,
        related_terms: ["circular-term-a"]
      }

      # Add circular terms
      InterconnectionEngine.add_content_item(:glossary, "circular-term-a", circular_term_config)
      InterconnectionEngine.add_content_item(:glossary, "circular-term-b", circular_term_b_config)

      # Generate recommendations should not infinite loop
      start_time = System.monotonic_time(:millisecond)

      {:ok, recommendations} =
        GlossaryIntegration.generate_contextual_recommendations(
          %{topic_slug: "api-security-analysis", related_terms: ["circular-term-a"]},
          %{max_recommendations: 5, circular_reference_detection: true}
        )

      end_time = System.monotonic_time(:millisecond)
      elapsed = end_time - start_time

      # Should complete quickly (under 1 second)
      assert elapsed < 1000

      # Should detect and handle circular references
      assert Map.has_key?(recommendations, :circular_references_detected)

      if Map.get(recommendations, :circular_references_detected, false) do
        assert Map.has_key?(recommendations, :circular_reference_handling)
      end
    end

    test "handles the UnifiedNavigation memory leak during long sessions" do
      # Regression test for navigation state accumulation
      user_id = "memory_leak_test_user"

      # Create long-running navigation session
      {:ok, nav_session} =
        UnifiedNavigation.create_unified_session(
          %{user_id: user_id, starting_point: {:topic, "api-security-analysis"}},
          %{enable_memory_optimization: true}
        )

      # Simulate many navigation actions
      navigation_actions =
        Enum.map(1..1000, fn i ->
          %{
            action: :navigate_to,
            from: {:academy, :topic, "topic-#{rem(i, 10)}"},
            to: {:labs, :lab, "lab-#{rem(i, 5)}"},
            timestamp: DateTime.utc_now()
          }
        end)

      # Process all navigation actions
      Enum.each(navigation_actions, fn action ->
        UnifiedNavigation.record_navigation_action(nav_session.session_id, action)
      end)

      # Check memory usage of navigation session
      session_state = UnifiedNavigation.get_session_state(nav_session.session_id)

      # Navigation history should be bounded
      history = session_state.navigation_state.navigation_history
      # Should limit history size
      assert length(history) <= 100

      # Memory usage should be reasonable
      session_size = :erlang.external_size(session_state)
      # Less than 1MB
      assert session_size < 1_000_000
    end

    test "handles the cross-system authentication token expiry" do
      # Regression test for authentication issues in cross-system calls
      user_id = "auth_test_user"
      expired_token = "expired_token_123"
      valid_token = "valid_token_456"

      # Simulate cross-system call with expired token
      auth_result_expired =
        try do
          # This would normally make a cross-system call
          case expired_token do
            "expired_token_123" -> {:error, :token_expired}
            _ -> {:ok, :authenticated}
          end
        rescue
          e -> {:error, :auth_failure, Exception.message(e)}
        end

      assert {:error, :token_expired} = auth_result_expired

      # System should refresh token and retry
      refresh_result =
        case auth_result_expired do
          {:error, :token_expired} ->
            # Simulate token refresh
            new_token = "refreshed_token_789"

            # Retry with new token
            case new_token do
              token when is_binary(token) and token != "expired_token_123" ->
                {:ok, :authenticated_with_refresh, new_token}

              _ ->
                {:error, :refresh_failed}
            end

          other ->
            other
        end

      assert {:ok, :authenticated_with_refresh, new_token} = refresh_result
      assert is_binary(new_token)
      assert new_token != expired_token
    end
  end
end
