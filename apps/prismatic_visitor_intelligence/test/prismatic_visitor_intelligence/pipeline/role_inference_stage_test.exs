defmodule PrismaticVisitorIntelligence.Pipeline.RoleInferenceStageTest do
  @moduledoc """
  Comprehensive unit tests for RoleInferenceStage.
  Tests AI integration, confidence scoring, and inference pipeline.
  """

  use PrismaticVisitorIntelligence.DataCase, async: true
  import Mox
  import ExUnit.CaptureLog

  alias PrismaticVisitorIntelligence.Pipeline.RoleInferenceStage
  alias PrismaticVisitorIntelligence.SafeCandidate

  # Setup mocks
  setup :verify_on_exit!

  describe "process_visitor_data/1" do
    setup do
      visitor_data = %{
        session_id: Ecto.UUID.generate(),
        visitor_id: "visitor_123",
        ip_address: "192.168.1.100",
        company_domain: "techcorp.com",
        events: [
          %{type: "page_view", url: "/products/enterprise", duration: 120},
          %{type: "page_view", url: "/pricing", duration: 60},
          %{type: "download", url: "/whitepapers/roi-guide.pdf"},
          %{type: "page_view", url: "/case-studies", duration: 90}
        ],
        enrichment_data: %{
          company: "TechCorp Inc.",
          industry: "Technology",
          size: "1000-5000"
        }
      }

      {:ok, visitor_data: visitor_data}
    end

    test "successful role inference with high confidence", %{visitor_data: visitor_data} do
      # Mock AI service response
      expect(AIServiceMock, :infer_role, fn _data ->
        {:ok, %{
          role: "VP of Engineering",
          confidence: 0.85,
          reasoning: %{
            "behavioral_signals" => ["enterprise_focus", "technical_content"],
            "engagement_level" => "high",
            "decision_stage" => "evaluation"
          }
        }}
      end)

      assert {:ok, inference} = RoleInferenceStage.process_visitor_data(visitor_data)

      assert inference.inference_type == "role"
      assert inference.confidence == 0.85
      assert inference.value["role"] == "VP of Engineering"
      assert inference.reasoning["behavioral_signals"] != nil
    end

    test "handles low confidence with abstention", %{visitor_data: visitor_data} do
      # Mock AI service response with low confidence
      expect(AIServiceMock, :infer_role, fn _data ->
        {:ok, %{
          role: "Unknown",
          confidence: 0.25,
          reasoning: %{
            "insufficient_signals" => true,
            "abstention_reason" => "below_threshold"
          }
        }}
      end)

      assert {:ok, inference} = RoleInferenceStage.process_visitor_data(visitor_data)

      assert inference.confidence == 0.25
      assert inference.epistemic_metadata["should_abstain"] == true
      assert inference.epistemic_metadata["abstention_reason"] == "below_threshold"
    end

    test "enriches inference with company context", %{visitor_data: visitor_data} do
      expect(AIServiceMock, :infer_role, fn data ->
        assert data.enrichment_data.company == "TechCorp Inc."

        {:ok, %{
          role: "Technical Decision Maker",
          confidence: 0.75,
          reasoning: %{
            "company_context" => "large_enterprise",
            "industry_patterns" => "technology_buying_cycle"
          }
        }}
      end)

      assert {:ok, inference} = RoleInferenceStage.process_visitor_data(visitor_data)

      assert inference.value["role"] == "Technical Decision Maker"
      assert inference.reasoning["company_context"] == "large_enterprise"
    end

    test "handles AI service errors gracefully", %{visitor_data: visitor_data} do
      expect(AIServiceMock, :infer_role, fn _data ->
        {:error, "AI service unavailable"}
      end)

      log = capture_log(fn ->
        assert {:error, reason} = RoleInferenceStage.process_visitor_data(visitor_data)
        assert reason =~ "AI service" || reason =~ "unavailable"
      end)

      assert log =~ "Error" || log =~ "Failed"
    end

    test "handles missing enrichment data", %{visitor_data: visitor_data} do
      minimal_data = Map.delete(visitor_data, :enrichment_data)

      # Should still process with reduced confidence
      expect(AIServiceMock, :infer_role, fn _data ->
        {:ok, %{
          role: "Visitor",
          confidence: 0.4,
          reasoning: %{
            "limited_context" => true,
            "based_on" => "behavioral_patterns_only"
          }
        }}
      end)

      assert {:ok, inference} = RoleInferenceStage.process_visitor_data(minimal_data)
      assert inference.confidence == 0.4
      assert inference.reasoning["limited_context"] == true
    end
  end

  describe "confidence scoring" do
    test "calculates composite confidence from multiple factors" do
      factors = %{
        behavioral_confidence: 0.8,
        company_match: 0.9,
        engagement_score: 0.7,
        temporal_patterns: 0.85
      }

      composite = RoleInferenceStage.calculate_composite_confidence(factors)

      # Weighted average or other algorithm
      assert composite >= 0.7
      assert composite <= 0.9
    end

    test "adjusts confidence based on data completeness" do
      complete_data = %{
        events: List.duplicate(%{type: "page_view"}, 10),
        enrichment_data: %{company: "Test"},
        candidate_email: "test@example.com"
      }

      partial_data = %{
        events: [%{type: "page_view"}]
      }

      complete_confidence = RoleInferenceStage.data_completeness_factor(complete_data)
      partial_confidence = RoleInferenceStage.data_completeness_factor(partial_data)

      assert complete_confidence > partial_confidence
      assert complete_confidence <= 1.0
      assert partial_confidence >= 0.0
    end

    test "applies epistemic uncertainty adjustments" do
      base_confidence = 0.75

      # High uncertainty scenario
      high_uncertainty = %{
        contradictory_signals: true,
        limited_data_points: true
      }

      adjusted_high = RoleInferenceStage.apply_epistemic_adjustment(
        base_confidence,
        high_uncertainty
      )

      # Low uncertainty scenario
      low_uncertainty = %{
        contradictory_signals: false,
        limited_data_points: false
      }

      adjusted_low = RoleInferenceStage.apply_epistemic_adjustment(
        base_confidence,
        low_uncertainty
      )

      assert adjusted_high < base_confidence
      assert adjusted_low >= base_confidence
    end
  end

  describe "behavioral pattern analysis" do
    test "identifies decision-maker patterns" do
      events = [
        %{type: "page_view", url: "/pricing", duration: 180},
        %{type: "page_view", url: "/roi-calculator", duration: 300},
        %{type: "download", url: "/contracts/terms.pdf"},
        %{type: "page_view", url: "/implementation", duration: 120}
      ]

      patterns = RoleInferenceStage.analyze_behavioral_patterns(events)

      assert patterns.decision_maker_score >= 0.7
      assert "pricing_interest" in patterns.identified_behaviors
      assert "evaluation_stage" in patterns.identified_behaviors
    end

    test "identifies researcher patterns" do
      events = [
        %{type: "page_view", url: "/blog/technical-guide", duration: 300},
        %{type: "page_view", url: "/docs/api", duration: 600},
        %{type: "page_view", url: "/tutorials", duration: 450},
        %{type: "download", url: "/whitepapers/technical.pdf"}
      ]

      patterns = RoleInferenceStage.analyze_behavioral_patterns(events)

      assert patterns.researcher_score >= 0.7
      assert "technical_depth" in patterns.identified_behaviors
      assert "learning_focus" in patterns.identified_behaviors
    end

    test "identifies casual visitor patterns" do
      events = [
        %{type: "page_view", url: "/", duration: 10},
        %{type: "page_view", url: "/about", duration: 5}
      ]

      patterns = RoleInferenceStage.analyze_behavioral_patterns(events)

      assert patterns.engagement_score < 0.3
      assert "low_engagement" in patterns.identified_behaviors
    end
  end

  describe "role hypothesis generation" do
    test "generates multiple role hypotheses with probabilities" do
      context = %{
        behavioral_patterns: %{
          decision_maker_score: 0.7,
          technical_score: 0.8
        },
        company_context: %{
          industry: "Technology",
          size: "Enterprise"
        }
      }

      hypotheses = RoleInferenceStage.generate_role_hypotheses(context)

      assert is_list(hypotheses)
      assert length(hypotheses) >= 1

      top_hypothesis = hd(hypotheses)
      assert Map.has_key?(top_hypothesis, :role)
      assert Map.has_key?(top_hypothesis, :probability)
      assert top_hypothesis.probability >= 0.0
      assert top_hypothesis.probability <= 1.0
    end

    test "ranks hypotheses by probability" do
      context = %{
        behavioral_patterns: %{decision_maker_score: 0.9},
        enrichment: %{title: "VP"}
      }

      hypotheses = RoleInferenceStage.generate_role_hypotheses(context)

      probabilities = Enum.map(hypotheses, & &1.probability)
      assert probabilities == Enum.sort(probabilities, :desc)
    end
  end

  describe "SafeCandidate integration" do
    test "converts inference to SafeCandidate when email available" do
      inference_data = %{
        role: "Engineering Manager",
        confidence: 0.8,
        email: "john.doe@techcorp.com",
        name: "John Doe"
      }

      safe_candidate = RoleInferenceStage.to_safe_candidate(inference_data)

      assert %SafeCandidate{} = safe_candidate
      assert safe_candidate.email == "john.doe@techcorp.com"
      assert safe_candidate.name == "John Doe"
      assert safe_candidate.title == "Engineering Manager"
      assert safe_candidate.confidence == 0.8
    end

    test "handles missing email in SafeCandidate" do
      inference_data = %{
        role: "Technical User",
        confidence: 0.6
      }

      safe_candidate = RoleInferenceStage.to_safe_candidate(inference_data)

      assert safe_candidate == nil ||
             (safe_candidate.email == nil && safe_candidate.confidence < 0.7)
    end
  end

  describe "multi-stage inference pipeline" do
    test "processes through complete inference pipeline" do
      input = %{
        session_id: Ecto.UUID.generate(),
        events: [
          %{type: "page_view", url: "/enterprise"},
          %{type: "download", url: "/roi-guide.pdf"}
        ]
      }

      # Stage 1: Behavioral Analysis
      {:ok, stage1} = RoleInferenceStage.stage1_behavioral_analysis(input)
      assert Map.has_key?(stage1, :behavioral_patterns)

      # Stage 2: Context Enrichment
      {:ok, stage2} = RoleInferenceStage.stage2_context_enrichment(stage1)
      assert Map.has_key?(stage2, :enriched_context)

      # Stage 3: Role Inference
      {:ok, stage3} = RoleInferenceStage.stage3_role_inference(stage2)
      assert Map.has_key?(stage3, :inferred_role)
      assert Map.has_key?(stage3, :confidence)

      # Stage 4: Epistemic Validation
      {:ok, final} = RoleInferenceStage.stage4_epistemic_validation(stage3)
      assert Map.has_key?(final, :epistemic_metadata)
    end

    test "handles pipeline stage failures gracefully" do
      invalid_input = %{
        session_id: nil,  # Invalid
        events: []
      }

      result = RoleInferenceStage.run_inference_pipeline(invalid_input)

      assert {:error, reason} = result
      assert reason =~ "stage" || reason =~ "failed" || reason =~ "invalid"
    end
  end

  describe "performance and optimization" do
    test "caches inference results for same session" do
      session_id = Ecto.UUID.generate()
      visitor_data = %{
        session_id: session_id,
        events: [%{type: "page_view", url: "/test"}]
      }

      # First call - should compute
      expect(AIServiceMock, :infer_role, fn _data ->
        {:ok, %{role: "User", confidence: 0.7, reasoning: %{}}}
      end)

      {:ok, result1} = RoleInferenceStage.process_with_cache(visitor_data)

      # Second call - should use cache (no mock expectation)
      {:ok, result2} = RoleInferenceStage.process_with_cache(visitor_data)

      assert result1 == result2
    end

    test "processes batch of visitors efficiently" do
      visitors = for i <- 1..10 do
        %{
          session_id: Ecto.UUID.generate(),
          visitor_id: "visitor_#{i}",
          events: [%{type: "page_view", url: "/page-#{i}"}]
        }
      end

      expect(AIServiceMock, :batch_infer_roles, fn batch ->
        results = Enum.map(batch, fn _visitor ->
          %{role: "User", confidence: 0.5 + :rand.uniform() * 0.4, reasoning: %{}}
        end)
        {:ok, results}
      end)

      {time, results} = :timer.tc(fn ->
        RoleInferenceStage.process_batch(visitors)
      end)

      assert length(results) == 10
      assert Enum.all?(results, fn {:ok, _} -> true; _ -> false end)

      # Should be reasonably fast for batch
      assert time < 1_000_000  # Less than 1 second for 10 visitors
    end
  end

  describe "edge cases and error scenarios" do
    test "handles empty event list" do
      visitor_data = %{
        session_id: Ecto.UUID.generate(),
        events: []
      }

      expect(AIServiceMock, :infer_role, fn _data ->
        {:ok, %{
          role: "Unknown Visitor",
          confidence: 0.1,
          reasoning: %{"no_events" => true}
        }}
      end)

      {:ok, inference} = RoleInferenceStage.process_visitor_data(visitor_data)
      assert inference.confidence == 0.1
    end

    test "handles malformed event data" do
      visitor_data = %{
        session_id: Ecto.UUID.generate(),
        events: [
          %{},  # Missing type and url
          %{type: nil, url: "/test"},
          %{type: "page_view"}  # Missing url
        ]
      }

      # Should filter out invalid events and continue
      expect(AIServiceMock, :infer_role, fn data ->
        # Should receive filtered valid events
        assert length(data.events) <= 1

        {:ok, %{
          role: "Visitor",
          confidence: 0.3,
          reasoning: %{"limited_valid_events" => true}
        }}
      end)

      {:ok, inference} = RoleInferenceStage.process_visitor_data(visitor_data)
      assert inference.confidence <= 0.5
    end

    test "handles timeout from AI service" do
      expect(AIServiceMock, :infer_role, fn _data ->
        Process.sleep(100)  # Simulate delay
        {:error, :timeout}
      end)

      visitor_data = %{
        session_id: Ecto.UUID.generate(),
        events: [%{type: "page_view", url: "/test"}]
      }

      log = capture_log(fn ->
        result = RoleInferenceStage.process_with_timeout(visitor_data, timeout: 50)
        assert {:error, :timeout} = result
      end)

      assert log =~ "timeout" || log =~ "Timeout"
    end

    test "handles concurrent inference requests" do
      # Test that concurrent requests don't interfere
      tasks = for i <- 1..5 do
        Task.async(fn ->
          visitor_data = %{
            session_id: Ecto.UUID.generate(),
            visitor_id: "concurrent_#{i}",
            events: [%{type: "page_view", url: "/page-#{i}"}]
          }

          expect(AIServiceMock, :infer_role, fn _data ->
            {:ok, %{
              role: "User #{i}",
              confidence: 0.5 + i * 0.1,
              reasoning: %{}
            }}
          end)

          RoleInferenceStage.process_visitor_data(visitor_data)
        end)
      end

      results = Task.await_many(tasks)
      assert length(results) == 5
      assert Enum.all?(results, fn {:ok, _} -> true; _ -> false end)
    end
  end
end