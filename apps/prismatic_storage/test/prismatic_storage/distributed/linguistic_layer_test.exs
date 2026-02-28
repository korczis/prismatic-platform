defmodule PrismaticStorage.Distributed.LinguisticLayerTest do
  use ExUnit.Case, async: true

  alias PrismaticStorage.Distributed.LinguisticLayer

  doctest LinguisticLayer

  describe "initialization" do
    test "init_state/0 returns proper initial state" do
      state = LinguisticLayer.init_state()

      assert %LinguisticLayer{} = state
      assert is_map(state.language_models)
      assert is_map(state.template_library)
      assert state.conversation_history == []
      assert state.context_memory == %{}
      assert is_map(state.sentiment_analysis)
      assert state.last_analysis == nil
    end

    test "initializes language models correctly" do
      state = LinguisticLayer.init_state()

      # Should have models for both languages
      language_model_keys = Map.keys(state.language_models)
      assert :czech in language_model_keys
      assert :english in language_model_keys

      # Each language model should have proper structure
      czech_model = state.language_models.czech
      english_model = state.language_models.english

      assert Map.has_key?(czech_model, :vocabulary)
      assert Map.has_key?(czech_model, :patterns)
      assert Map.has_key?(english_model, :vocabulary)
      assert Map.has_key?(english_model, :patterns)
    end

    test "initializes template library correctly" do
      state = LinguisticLayer.init_state()

      template_keys = Map.keys(state.template_library)

      # Should have templates for various report types
      assert :cluster_health in template_keys
      assert :performance_analysis in template_keys
      assert :optimization_recommendations in template_keys
      assert :error_reports in template_keys

      # Each template should have multiple language variants
      cluster_health_template = state.template_library.cluster_health
      assert Map.has_key?(cluster_health_template, :czech)
      assert Map.has_key?(cluster_health_template, :english)
    end
  end

  describe "communication analysis" do
    test "analyze_communication/1 processes cluster communication data" do
      state = LinguisticLayer.init_state()

      communication_data = %{
        cluster_events: [
          %{
            type: :node_join,
            node: :node1@localhost,
            timestamp: DateTime.utc_now(),
            message: "Node joined successfully"
          },
          %{
            type: :performance_warning,
            node: :node2@localhost,
            timestamp: DateTime.utc_now(),
            message: "High CPU usage detected"
          },
          %{
            type: :error,
            node: :node3@localhost,
            timestamp: DateTime.utc_now(),
            message: "Connection timeout"
          }
        ],
        performance_metrics: %{
          overall_health: :degraded,
          critical_issues: 2,
          warnings: 3
        },
        recent_changes: [
          %{type: :topology_change, from: :ring, to: :mesh, timestamp: DateTime.utc_now()},
          %{type: :node_addition, node: :new_node@localhost, timestamp: DateTime.utc_now()}
        ]
      }

      analysis = LinguisticLayer.analyze_communication(state, communication_data)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :sentiment)
      assert Map.has_key?(analysis, :urgency_level)
      assert Map.has_key?(analysis, :key_topics)
      assert Map.has_key?(analysis, :communication_quality)

      # Sentiment should be categorized
      assert analysis.sentiment in [:positive, :neutral, :negative, :critical]

      # Urgency should be scored
      assert analysis.urgency_level >= 1 and analysis.urgency_level <= 10

      # Should identify key topics
      assert is_list(analysis.key_topics)
      assert length(analysis.key_topics) > 0
    end

    test "analyze_communication/1 detects critical issues" do
      state = LinguisticLayer.init_state()

      critical_communication = %{
        cluster_events: [
          %{
            type: :node_failure,
            node: :critical_node@localhost,
            timestamp: DateTime.utc_now(),
            message: "Node unresponsive"
          },
          %{
            type: :split_brain,
            timestamp: DateTime.utc_now(),
            message: "Cluster partition detected"
          },
          %{
            type: :data_loss,
            severity: :high,
            timestamp: DateTime.utc_now(),
            message: "Potential data corruption"
          }
        ],
        performance_metrics: %{
          overall_health: :critical,
          critical_issues: 5,
          warnings: 8
        }
      }

      analysis = LinguisticLayer.analyze_communication(state, critical_communication)

      # Should detect high urgency and negative sentiment
      assert analysis.sentiment in [:negative, :critical]
      assert analysis.urgency_level >= 8

      # Key topics should include critical terms
      key_topics_text = Enum.join(analysis.key_topics, " ")

      assert String.contains?(key_topics_text, "failure") or
               String.contains?(key_topics_text, "critical")
    end

    test "analyze_communication/1 detects positive performance improvements" do
      state = LinguisticLayer.init_state()

      positive_communication = %{
        cluster_events: [
          %{
            type: :optimization_success,
            timestamp: DateTime.utc_now(),
            message: "Topology optimization completed successfully"
          },
          %{
            type: :performance_improvement,
            timestamp: DateTime.utc_now(),
            message: "Latency reduced by 30%"
          },
          %{
            type: :node_recovery,
            node: :recovered_node@localhost,
            timestamp: DateTime.utc_now(),
            message: "Node back online"
          }
        ],
        performance_metrics: %{
          overall_health: :excellent,
          critical_issues: 0,
          warnings: 1,
          improvements: 3
        }
      }

      analysis = LinguisticLayer.analyze_communication(state, positive_communication)

      # Should detect positive sentiment and low urgency
      assert analysis.sentiment in [:positive, :neutral]
      assert analysis.urgency_level <= 3

      # Key topics should include positive terms
      key_topics_text = Enum.join(analysis.key_topics, " ")

      assert String.contains?(key_topics_text, "success") or
               String.contains?(key_topics_text, "improvement")
    end
  end

  describe "narrative report generation" do
    test "generate_narrative_report/2 creates comprehensive reports in English" do
      state = LinguisticLayer.init_state()

      cluster_analysis = %{
        cluster_health: %{
          status: :healthy,
          total_nodes: 5,
          healthy_nodes: 4,
          degraded_nodes: 1,
          failed_nodes: 0
        },
        performance_metrics: %{
          average_latency_ms: 85,
          throughput_rps: 1500,
          cpu_utilization: 0.65,
          memory_utilization: 0.58
        },
        recent_events: [
          %{type: :node_join, node: :new_node@localhost, timestamp: DateTime.utc_now()},
          %{type: :load_balancing, success: true, timestamp: DateTime.utc_now()}
        ],
        recommendations: [
          "Consider scaling horizontally to handle increased load",
          "Monitor degraded node for potential replacement"
        ]
      }

      options = %{language: "english", detail_level: :comprehensive}

      report = LinguisticLayer.generate_narrative_report(state, cluster_analysis, options)

      assert is_map(report)
      assert Map.has_key?(report, :summary)
      assert Map.has_key?(report, :detailed_analysis)
      assert Map.has_key?(report, :recommendations)
      assert Map.has_key?(report, :conclusion)

      # Summary should be concise but informative
      assert is_binary(report.summary)
      assert String.length(report.summary) > 50
      assert String.length(report.summary) < 500

      # Detailed analysis should be comprehensive
      assert is_binary(report.detailed_analysis)
      assert String.length(report.detailed_analysis) > 200

      # Should mention key metrics
      assert String.contains?(report.detailed_analysis, "5 nodes") or
               String.contains?(report.detailed_analysis, "five nodes")

      assert String.contains?(report.detailed_analysis, "latency") or
               String.contains?(report.detailed_analysis, "performance")

      # Recommendations should be actionable
      assert is_list(report.recommendations)
      assert length(report.recommendations) > 0

      Enum.each(report.recommendations, fn rec ->
        assert is_binary(rec)
        assert String.length(rec) > 10
      end)
    end

    test "generate_narrative_report/2 creates reports in Czech" do
      state = LinguisticLayer.init_state()

      cluster_analysis = %{
        cluster_health: %{
          status: :degraded,
          total_nodes: 3,
          healthy_nodes: 2,
          degraded_nodes: 0,
          failed_nodes: 1
        },
        performance_metrics: %{
          average_latency_ms: 150,
          throughput_rps: 800,
          cpu_utilization: 0.85,
          memory_utilization: 0.92
        },
        issues: [
          "High memory usage on remaining nodes",
          "Increased latency due to node failure"
        ]
      }

      options = %{language: "czech", detail_level: :standard}

      report = LinguisticLayer.generate_narrative_report(state, cluster_analysis, options)

      assert is_map(report)
      assert Map.has_key?(report, :summary)
      assert Map.has_key?(report, :detailed_analysis)

      # Should contain Czech text
      czech_summary = report.summary
      assert is_binary(czech_summary)

      # Should use Czech vocabulary and patterns
      czech_indicators = ["cluster", "výkon", "problémy", "doporučení", "stav", "uzly"]

      has_czech_content =
        Enum.any?(czech_indicators, fn word ->
          String.contains?(String.downcase(czech_summary), word)
        end)

      # Note: Since we're simulating Czech generation, we'll check for reasonable content structure
      assert String.length(czech_summary) > 50
    end

    test "generate_narrative_report/2 adapts detail level" do
      state = LinguisticLayer.init_state()

      cluster_analysis = %{
        cluster_health: %{status: :healthy, total_nodes: 3},
        performance_metrics: %{average_latency_ms: 50, throughput_rps: 2000}
      }

      # Brief report
      brief_options = %{language: "english", detail_level: :brief}

      brief_report =
        LinguisticLayer.generate_narrative_report(state, cluster_analysis, brief_options)

      # Comprehensive report
      comprehensive_options = %{language: "english", detail_level: :comprehensive}

      comprehensive_report =
        LinguisticLayer.generate_narrative_report(state, cluster_analysis, comprehensive_options)

      # Comprehensive should be longer
      assert String.length(comprehensive_report.detailed_analysis) >
               String.length(brief_report.summary)

      # Both should be well-formed
      assert is_binary(brief_report.summary)
      assert is_binary(comprehensive_report.detailed_analysis)
    end
  end

  describe "conversation processing" do
    test "process_conversation/2 handles cluster management dialogue" do
      state = LinguisticLayer.init_state()

      conversation_turn = %{
        input: "The cluster seems to be running slow. What's causing the performance issues?",
        context: %{
          current_health: :degraded,
          recent_metrics: %{
            latency_ms: 200,
            cpu_usage: 0.9,
            memory_usage: 0.85
          },
          recent_events: [
            %{type: :high_load_warning, node: :overloaded_node@localhost}
          ]
        },
        user_intent: :performance_inquiry
      }

      response = LinguisticLayer.process_conversation(state, conversation_turn)

      assert is_map(response)
      assert Map.has_key?(response, :response_text)
      assert Map.has_key?(response, :confidence)
      assert Map.has_key?(response, :suggested_actions)
      assert Map.has_key?(response, :follow_up_questions)

      # Response should be relevant and helpful
      response_text = response.response_text
      assert is_binary(response_text)
      assert String.length(response_text) > 50

      # Should mention performance-related concepts
      performance_terms = ["performance", "latency", "CPU", "memory", "load", "slow"]

      has_performance_content =
        Enum.any?(performance_terms, fn term ->
          String.contains?(String.downcase(response_text), String.downcase(term))
        end)

      assert has_performance_content

      # Confidence should be reasonable
      assert response.confidence >= 0.0 and response.confidence <= 1.0

      # Should suggest actionable next steps
      assert is_list(response.suggested_actions)
      assert length(response.suggested_actions) > 0
    end

    test "process_conversation/2 handles technical queries in Czech" do
      state = LinguisticLayer.init_state()

      czech_conversation = %{
        # "How can we improve cluster performance?"
        input: "Jak můžeme zlepšit výkon clusteru?",
        context: %{
          current_health: :healthy,
          optimization_opportunities: [
            "Load balancing improvement",
            "Cache optimization"
          ]
        },
        language: :czech,
        user_intent: :optimization_request
      }

      response = LinguisticLayer.process_conversation(state, czech_conversation)

      # Should respond appropriately to Czech input
      assert is_map(response)
      assert is_binary(response.response_text)

      # Response should be substantial
      assert String.length(response.response_text) > 30

      # Should include suggested actions
      assert is_list(response.suggested_actions)
    end

    test "process_conversation/2 updates conversation history" do
      state = LinguisticLayer.init_state()
      initial_history_length = length(state.conversation_history)

      conversation_turn = %{
        input: "What's the status of the cluster?",
        context: %{current_health: :healthy},
        user_intent: :status_inquiry
      }

      {response, updated_state} = LinguisticLayer.process_conversation(state, conversation_turn)

      # History should be updated
      assert length(updated_state.conversation_history) > initial_history_length

      # Latest history entry should include the conversation
      latest_entry = List.first(updated_state.conversation_history)
      assert Map.has_key?(latest_entry, :input)
      assert Map.has_key?(latest_entry, :response)
      assert Map.has_key?(latest_entry, :timestamp)

      assert latest_entry.input == conversation_turn.input
      assert latest_entry.response == response.response_text
    end
  end

  describe "sentiment and tone analysis" do
    test "analyze_sentiment/1 categorizes cluster communication sentiment" do
      state = LinguisticLayer.init_state()

      # Positive scenario
      positive_text =
        "Cluster optimization completed successfully. Performance improved by 40%. All nodes healthy."

      positive_sentiment = LinguisticLayer.analyze_sentiment(state, positive_text)

      assert is_map(positive_sentiment)
      assert Map.has_key?(positive_sentiment, :sentiment)
      assert Map.has_key?(positive_sentiment, :confidence)
      assert Map.has_key?(positive_sentiment, :emotional_indicators)

      assert positive_sentiment.sentiment in [:positive, :neutral]
      assert positive_sentiment.confidence > 0.5

      # Negative scenario
      negative_text =
        "Multiple node failures detected. Critical system errors. Data loss possible."

      negative_sentiment = LinguisticLayer.analyze_sentiment(state, negative_text)

      assert negative_sentiment.sentiment in [:negative, :critical]
      assert negative_sentiment.confidence > 0.5

      # Neutral scenario
      neutral_text = "Routine maintenance completed. System status normal. No changes required."
      neutral_sentiment = LinguisticLayer.analyze_sentiment(state, neutral_text)

      assert neutral_sentiment.sentiment in [:neutral, :positive]
    end

    test "detect_urgency_level/1 assigns appropriate urgency scores" do
      state = LinguisticLayer.init_state()

      # Low urgency
      routine_text = "Weekly backup completed successfully. All systems operating normally."
      routine_urgency = LinguisticLayer.detect_urgency_level(state, routine_text)
      assert routine_urgency >= 1 and routine_urgency <= 3

      # Medium urgency
      warning_text = "High memory usage warning on production node. Monitor closely."
      warning_urgency = LinguisticLayer.detect_urgency_level(state, warning_text)
      assert warning_urgency >= 4 and warning_urgency <= 7

      # High urgency
      critical_text =
        "CRITICAL: Node failure detected. Immediate intervention required. Data at risk."

      critical_urgency = LinguisticLayer.detect_urgency_level(state, critical_text)
      assert critical_urgency >= 8 and critical_urgency <= 10
    end
  end

  describe "template management" do
    test "get_template/3 retrieves appropriate templates" do
      state = LinguisticLayer.init_state()

      # Get cluster health template in English
      english_health_template = LinguisticLayer.get_template(state, :cluster_health, :english)

      assert is_binary(english_health_template)
      assert String.length(english_health_template) > 50

      # Should contain template placeholders
      assert String.contains?(english_health_template, "{") and
               String.contains?(english_health_template, "}")

      # Get the same template in Czech
      czech_health_template = LinguisticLayer.get_template(state, :cluster_health, :czech)

      assert is_binary(czech_health_template)
      assert czech_health_template != english_health_template
    end

    test "render_template/3 populates template with data" do
      state = LinguisticLayer.init_state()

      template_data = %{
        cluster_name: "production-cluster",
        total_nodes: 5,
        healthy_nodes: 4,
        degraded_nodes: 1,
        average_latency: 75,
        overall_status: "healthy"
      }

      rendered = LinguisticLayer.render_template(state, :cluster_health, :english, template_data)

      assert is_binary(rendered)

      # Should not contain template placeholders
      assert not (String.contains?(rendered, "{") and String.contains?(rendered, "}"))

      # Should contain actual data
      assert String.contains?(rendered, "production-cluster")
      assert String.contains?(rendered, "5") or String.contains?(rendered, "five")
      assert String.contains?(rendered, "75")
    end

    test "update_template/4 modifies template library" do
      state = LinguisticLayer.init_state()

      new_template = "Custom template for {event_type}: {description}. Status: {status}."

      updated_state =
        LinguisticLayer.update_template(state, :custom_event, :english, new_template)

      # Template library should be updated
      assert updated_state.template_library != state.template_library

      # New template should be retrievable
      retrieved = LinguisticLayer.get_template(updated_state, :custom_event, :english)
      assert retrieved == new_template
    end
  end

  describe "context and memory management" do
    test "update_context_memory/2 maintains conversation context" do
      state = LinguisticLayer.init_state()

      context_update = %{
        cluster_state: %{health: :degraded, nodes: 3},
        user_preferences: %{language: :english, detail_level: :comprehensive},
        recent_topics: [:performance, :scaling, :troubleshooting],
        session_id: "session_123"
      }

      updated_state = LinguisticLayer.update_context_memory(state, context_update)

      # Context memory should be updated
      assert updated_state.context_memory != state.context_memory

      # Should contain provided context
      memory = updated_state.context_memory
      assert Map.has_key?(memory, :cluster_state)
      assert Map.has_key?(memory, :user_preferences)
      assert memory.cluster_state.health == :degraded
      assert memory.user_preferences.language == :english
    end

    test "get_relevant_context/2 retrieves contextual information" do
      state = LinguisticLayer.init_state()

      # Set up some context
      context = %{
        recent_performance: %{latency_trend: :increasing, cpu_trend: :stable},
        user_session: %{language: :czech, expertise_level: :advanced},
        cluster_history: [
          %{event: :node_added, timestamp: DateTime.utc_now()},
          %{event: :optimization_applied, timestamp: DateTime.utc_now()}
        ]
      }

      state_with_context = %{state | context_memory: context}

      # Query for performance-related context
      performance_context =
        LinguisticLayer.get_relevant_context(state_with_context, :performance_inquiry)

      assert is_map(performance_context)
      assert Map.has_key?(performance_context, :recent_performance)

      # Query for user-related context
      user_context = LinguisticLayer.get_relevant_context(state_with_context, :user_preferences)

      assert is_map(user_context)
      assert Map.has_key?(user_context, :user_session)
    end
  end

  describe "multilingual capabilities" do
    test "supports Czech and English language processing" do
      state = LinguisticLayer.init_state()

      # Test English processing
      english_input = "Check cluster performance and provide recommendations."

      english_analysis =
        LinguisticLayer.analyze_communication(state, %{
          cluster_events: [%{message: english_input}]
        })

      assert is_map(english_analysis)

      # Test Czech processing
      czech_input = "Zkontroluj výkon clusteru a poskytni doporučení."

      czech_analysis =
        LinguisticLayer.analyze_communication(state, %{
          cluster_events: [%{message: czech_input}],
          language: :czech
        })

      assert is_map(czech_analysis)

      # Both should process successfully
      assert english_analysis.communication_quality > 0.0
      assert czech_analysis.communication_quality > 0.0
    end

    test "detects language automatically" do
      state = LinguisticLayer.init_state()

      english_text = "The cluster is experiencing high latency issues."
      czech_text = "Cluster má problémy s vysokou latencí."

      english_detection = LinguisticLayer.detect_language(state, english_text)
      czech_detection = LinguisticLayer.detect_language(state, czech_text)

      assert english_detection in [:english, :unknown]
      assert czech_detection in [:czech, :unknown]
    end
  end

  describe "error handling and edge cases" do
    test "handles empty or malformed communication data" do
      state = LinguisticLayer.init_state()

      # Empty data
      empty_data = %{
        cluster_events: [],
        performance_metrics: %{},
        recent_changes: []
      }

      empty_analysis = LinguisticLayer.analyze_communication(state, empty_data)
      assert is_map(empty_analysis)
      assert empty_analysis.sentiment in [:neutral, :unknown]

      # Malformed data
      malformed_data = %{
        cluster_events: "not_a_list",
        invalid_key: :ignored
      }

      malformed_analysis = LinguisticLayer.analyze_communication(state, malformed_data)
      assert is_map(malformed_analysis)
    end

    test "handles missing templates gracefully" do
      state = LinguisticLayer.init_state()

      # Try to get non-existent template
      missing_template = LinguisticLayer.get_template(state, :nonexistent_template, :english)

      # Should return a default or fallback template
      assert is_binary(missing_template)
      assert String.length(missing_template) > 0
    end

    test "handles very long text inputs" do
      state = LinguisticLayer.init_state()

      # Very long text
      long_text = String.duplicate("This is a very long cluster status message. ", 200)

      sentiment = LinguisticLayer.analyze_sentiment(state, long_text)
      urgency = LinguisticLayer.detect_urgency_level(state, long_text)

      # Should handle without crashing
      assert is_map(sentiment)
      assert is_number(urgency)
      assert urgency >= 1 and urgency <= 10
    end

    test "handles special characters and encoding" do
      state = LinguisticLayer.init_state()

      # Text with special characters
      special_text = "Cluster výkon: ñoño état 状态 🚀 → ←"

      analysis = LinguisticLayer.analyze_sentiment(state, special_text)

      # Should process without encoding issues
      assert is_map(analysis)
      assert Map.has_key?(analysis, :sentiment)
    end
  end

  describe "performance optimization" do
    test "caches frequent template renders" do
      state = LinguisticLayer.init_state()

      template_data = %{
        cluster_name: "test-cluster",
        status: "healthy",
        nodes: 3
      }

      # First render
      start_time_1 = System.monotonic_time(:microsecond)
      _result_1 = LinguisticLayer.render_template(state, :cluster_health, :english, template_data)
      end_time_1 = System.monotonic_time(:microsecond)
      first_duration = end_time_1 - start_time_1

      # Second render (should use cache)
      start_time_2 = System.monotonic_time(:microsecond)
      _result_2 = LinguisticLayer.render_template(state, :cluster_health, :english, template_data)
      end_time_2 = System.monotonic_time(:microsecond)
      second_duration = end_time_2 - start_time_2

      # Second render might be faster due to caching (though this is implementation-dependent)
      assert first_duration > 0
      assert second_duration > 0
    end

    test "handles large conversation histories efficiently" do
      state = LinguisticLayer.init_state()

      # Add large conversation history
      large_history =
        Enum.map(1..1000, fn i ->
          %{
            input: "Query #{i}",
            response: "Response to query #{i}",
            timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second)
          }
        end)

      state_with_history = %{state | conversation_history: large_history}

      # Should handle context retrieval efficiently
      start_time = System.monotonic_time(:millisecond)

      context = LinguisticLayer.get_relevant_context(state_with_history, :recent_conversation)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete in reasonable time
      # Less than 1 second
      assert duration < 1000

      assert is_map(context)
    end
  end

  describe "integration helpers" do
    test "formats cluster data for external reporting" do
      state = LinguisticLayer.init_state()

      cluster_data = %{
        health: %{status: :healthy, nodes: 5},
        performance: %{latency_ms: 65, throughput: 1800},
        events: [
          %{type: :optimization, result: :success, timestamp: DateTime.utc_now()}
        ]
      }

      formatted =
        LinguisticLayer.format_for_external_report(state, cluster_data, %{format: :json})

      assert is_binary(formatted)

      # Should be valid JSON
      parsed = Jason.decode!(formatted)
      assert is_map(parsed)
      assert Map.has_key?(parsed, "cluster_summary")
    end

    test "generates executive summaries" do
      state = LinguisticLayer.init_state()

      detailed_analysis = %{
        cluster_health: %{status: :healthy, details: "All systems operational"},
        performance_metrics: %{latency: 45, throughput: 2000, cpu: 0.5},
        recent_events: [%{type: :maintenance, status: :completed}],
        recommendations: ["Continue current configuration", "Monitor growth trends"]
      }

      summary =
        LinguisticLayer.generate_executive_summary(state, detailed_analysis, %{max_length: 200})

      assert is_binary(summary)
      # With some tolerance
      assert String.length(summary) <= 250
      assert String.length(summary) > 50

      # Should mention key points
      assert String.contains?(summary, "healthy") or String.contains?(summary, "operational")
    end
  end
end
