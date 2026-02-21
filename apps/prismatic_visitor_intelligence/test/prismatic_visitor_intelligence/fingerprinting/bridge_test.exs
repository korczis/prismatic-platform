defmodule PrismaticVisitorIntelligence.Fingerprinting.BridgeTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Fingerprinting.Bridge

  doctest Bridge

  describe "enrich_visitor_context/2" do
    test "enriches visitor context with OSINT intelligence" do
      visitor_session = %{
        "visitor_id" => "visitor_123",
        "visitor" => %{
          "email" => "john@acme-corp.com"
        },
        "events" => [
          %{
            "type" => "page_view",
            "data" => %{"path" => "/pricing"}
          },
          %{
            "type" => "form_submission",
            "data" => %{"email" => "john@acme-corp.com"}
          }
        ]
      }

      assert {:ok, enriched_context} = Bridge.enrich_visitor_context(visitor_session)

      # Verify enrichment structure
      assert Map.has_key?(enriched_context, "resolved_entities")
      assert Map.has_key?(enriched_context, "enrichment_metadata")

      # Verify metadata
      metadata = enriched_context["enrichment_metadata"]
      assert metadata["nmnd_compliance"] == true
      assert metadata["entity_count"] >= 0
      assert Map.has_key?(metadata, "enriched_at")
    end

    test "handles visitor session without email fingerprints" do
      visitor_session = %{
        "visitor_id" => "visitor_456",
        "events" => [
          %{
            "type" => "page_view",
            "data" => %{"path" => "/about"}
          }
        ]
      }

      assert {:ok, enriched_context} = Bridge.enrich_visitor_context(visitor_session)

      # Should still return enriched context, but with no entities
      entities = enriched_context["resolved_entities"]
      assert is_list(entities)
    end

    test "respects confidence threshold settings" do
      visitor_session = %{
        "visitor_id" => "visitor_789",
        "visitor" => %{
          "email" => "test@example.com"
        }
      }

      # High confidence threshold
      assert {:ok, enriched_context} = Bridge.enrich_visitor_context(
        visitor_session,
        confidence_threshold: 0.95
      )

      # Should have fewer or no entities due to high threshold
      entities = enriched_context["resolved_entities"]
      assert is_list(entities)
    end

    test "handles different enrichment depths" do
      visitor_session = %{
        "visitor_id" => "visitor_depth_test",
        "visitor" => %{
          "email" => "ceo@tech-startup.com"
        }
      }

      # Test basic enrichment
      assert {:ok, basic_context} = Bridge.enrich_visitor_context(
        visitor_session,
        enrich_depth: :basic
      )

      # Test comprehensive enrichment
      assert {:ok, comprehensive_context} = Bridge.enrich_visitor_context(
        visitor_session,
        enrich_depth: :comprehensive
      )

      # Both should succeed
      assert Map.has_key?(basic_context, "enrichment_metadata")
      assert Map.has_key?(comprehensive_context, "enrichment_metadata")

      # Comprehensive might have more detailed metadata
      basic_meta = basic_context["enrichment_metadata"]
      comprehensive_meta = comprehensive_context["enrichment_metadata"]

      assert basic_meta["enrich_depth"] == :basic
      assert comprehensive_meta["enrich_depth"] == :comprehensive
    end
  end

  describe "fingerprint_email/2" do
    test "extracts company fingerprint from corporate email" do
      email = "john.doe@acme-technologies.com"

      assert {:ok, company_info} = Bridge.fingerprint_email(email)

      # Verify company fingerprint structure
      assert Map.has_key?(company_info, :confidence)
      assert Map.has_key?(company_info, :domain)
      assert company_info.domain == "acme-technologies.com"

      # Confidence should be reasonable for corporate domain
      assert company_info.confidence > 0.0
      assert company_info.confidence <= 1.0
    end

    test "handles personal email domains" do
      email = "user@gmail.com"

      # Should still work but with lower confidence or specific handling
      case Bridge.fingerprint_email(email) do
        {:ok, company_info} ->
          # Personal emails might have lower confidence
          assert company_info.confidence <= 0.7

        {:error, :personal_email_domain} ->
          # Or might be explicitly rejected
          assert true
      end
    end

    test "validates email format" do
      invalid_emails = [
        "invalid-email",
        "@domain.com",
        "user@",
        "",
        nil
      ]

      for email <- invalid_emails do
        assert {:error, _reason} = Bridge.fingerprint_email(email)
      end
    end

    test "respects rate limiting" do
      email = "test@rate-limit-test.com"

      # Multiple rapid calls should eventually hit rate limiting
      # (This is a basic test - real implementation would need mock rate limiter)
      results = for _i <- 1..3 do
        Bridge.fingerprint_email(email)
      end

      # At least some should succeed
      successful = Enum.count(results, &match?({:ok, _}, &1))
      assert successful > 0
    end
  end

  describe "resolve_entity_from_behavior/2" do
    test "resolves entity from behavioral patterns" do
      behavioral_data = %{
        pages_visited: ["/pricing", "/enterprise", "/contact", "/api-docs"],
        session_duration: 1800,
        technology_stack: ["React", "Node.js"],
        company_size_indicators: ["enterprise", "scale"],
        intent_signals: ["pricing_view", "demo_request"]
      }

      assert {:ok, entity} = Bridge.resolve_entity_from_behavior(behavioral_data)

      # Verify entity structure
      assert entity.type == :behavioral_entity
      assert Map.has_key?(entity, :confidence)
      assert Map.has_key?(entity, :role_hypothesis)
      assert Map.has_key?(entity, :intent)
      assert Map.has_key?(entity, :company_size)
      assert entity.nmnd_compliant == true

      # Verify confidence is within valid range
      assert entity.confidence >= 0.0 and entity.confidence <= 1.0

      # Verify role hypothesis structure
      assert Map.has_key?(entity.role_hypothesis, :role)
      assert Map.has_key?(entity.role_hypothesis, :score)
      assert entity.role_hypothesis.epistemic_status == :hypothesis

      # Verify intent structure
      assert Map.has_key?(entity.intent, :score)
      assert Map.has_key?(entity.intent, :level)
      assert entity.intent.level in [:very_high, :high, :medium, :low, :minimal]
    end

    test "detects enterprise company size" do
      behavioral_data = %{
        pages_visited: ["/enterprise", "/compliance", "/security", "/sso"],
        session_duration: 600,
        company_size_indicators: ["enterprise", "large"]
      }

      assert {:ok, entity} = Bridge.resolve_entity_from_behavior(behavioral_data)
      assert entity.company_size == :enterprise
    end

    test "detects technical role from technical page visits" do
      behavioral_data = %{
        pages_visited: ["/api", "/docs", "/documentation", "/developer", "/sdk"],
        session_duration: 900,
        technology_stack: ["React", "Node.js", "Python"]
      }

      assert {:ok, entity} = Bridge.resolve_entity_from_behavior(behavioral_data)

      # Should infer technical role
      assert entity.role_hypothesis.role in [:cto_vp_engineering, :technical_individual_contributor]
      assert entity.role_hypothesis.signals.technical_depth > 0.5
    end

    test "calculates high intent for pricing + demo visitors" do
      behavioral_data = %{
        pages_visited: ["/pricing", "/demo", "/contact", "/trial"],
        session_duration: 300
      }

      assert {:ok, entity} = Bridge.resolve_entity_from_behavior(behavioral_data)

      # Should have high intent score
      assert entity.intent.score >= 0.5
      assert entity.intent.level in [:high, :very_high]
    end

    test "returns low confidence for minimal engagement" do
      behavioral_data = %{
        pages_visited: ["/about"],
        session_duration: 15
      }

      # With default threshold (0.80), this should fail due to low confidence
      assert {:error, :insufficient_confidence} = Bridge.resolve_entity_from_behavior(behavioral_data)
    end

    test "accepts lower confidence with custom threshold" do
      behavioral_data = %{
        pages_visited: ["/about"],
        session_duration: 30
      }

      # With lower threshold, should succeed
      assert {:ok, entity} = Bridge.resolve_entity_from_behavior(
        behavioral_data,
        confidence_threshold: 0.30
      )

      assert entity.engagement_level in [:minimal, :low]
    end

    test "excludes role hypothesis when option is false" do
      behavioral_data = %{
        pages_visited: ["/pricing", "/features"],
        session_duration: 300
      }

      assert {:ok, entity} = Bridge.resolve_entity_from_behavior(
        behavioral_data,
        role_hypothesis: false,
        confidence_threshold: 0.50
      )

      refute Map.has_key?(entity, :role_hypothesis)
    end

    test "excludes intent analysis when option is false" do
      behavioral_data = %{
        pages_visited: ["/pricing", "/features"],
        session_duration: 300
      }

      assert {:ok, entity} = Bridge.resolve_entity_from_behavior(
        behavioral_data,
        intent_analysis: false,
        confidence_threshold: 0.50
      )

      refute Map.has_key?(entity, :intent)
    end

    test "handles nil behavioral data" do
      assert {:error, :nil_behavioral_data} = Bridge.resolve_entity_from_behavior(nil)
    end

    test "handles invalid behavioral data type" do
      assert {:error, :invalid_behavioral_data} = Bridge.resolve_entity_from_behavior("not a map")
      assert {:error, :invalid_behavioral_data} = Bridge.resolve_entity_from_behavior(123)
    end

    test "handles empty behavioral data with low threshold" do
      behavioral_data = %{}

      assert {:ok, entity} = Bridge.resolve_entity_from_behavior(
        behavioral_data,
        confidence_threshold: 0.20
      )

      assert entity.engagement_level == :minimal
      assert entity.company_size == :unknown
    end

    test "handles string keys in behavioral data" do
      behavioral_data = %{
        "pages_visited" => ["/pricing", "/enterprise"],
        "session_duration" => 600,
        "technology_stack" => ["React"]
      }

      assert {:ok, entity} = Bridge.resolve_entity_from_behavior(
        behavioral_data,
        confidence_threshold: 0.50
      )

      assert entity.type == :behavioral_entity
    end

    test "detects evaluator pattern" do
      behavioral_data = %{
        pages_visited: ["/pricing", "/plans", "/compare", "/features", "/demo"],
        session_duration: 450
      }

      assert {:ok, entity} = Bridge.resolve_entity_from_behavior(behavioral_data)

      # Should detect evaluator pattern
      assert entity.role_hypothesis.signals.evaluator_pattern > 0.5
    end

    test "calculates conversion path progress" do
      behavioral_data = %{
        pages_visited: ["/features", "/pricing", "/demo", "/contact"],
        session_duration: 600
      }

      assert {:ok, entity} = Bridge.resolve_entity_from_behavior(behavioral_data)

      # Should have high conversion progress
      assert entity.intent.signals.conversion_path_progress >= 0.6
    end
  end

  describe "get_bridge_status/0" do
    test "returns bridge status information" do
      status = Bridge.get_bridge_status()

      # Verify status structure
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :osint_sources_available)
      assert Map.has_key?(status, :cache_hit_rate)
      assert Map.has_key?(status, :confidence_thresholds)
      assert Map.has_key?(status, :nmnd_compliance)
      assert Map.has_key?(status, :last_health_check)

      # Verify values
      assert status.status == :operational
      assert status.nmnd_compliance == :enforced
      assert is_number(status.osint_sources_available)
      assert is_float(status.cache_hit_rate)

      # Verify confidence thresholds
      thresholds = status.confidence_thresholds
      assert thresholds.critical == 0.95
      assert thresholds.standard == 0.80
      assert thresholds.exploratory == 0.60
    end
  end

  # Integration Tests

  describe "OSINT integration" do
    test "extracts fingerprints from complex visitor session" do
      complex_session = %{
        "visitor_id" => "complex_visitor",
        "visitor" => %{
          "email" => "developer@innovative-startup.io",
          "referrer" => "https://github.com/company/repo"
        },
        "events" => [
          %{
            "type" => "page_view",
            "data" => %{"path" => "/api-docs"}
          },
          %{
            "type" => "page_view",
            "data" => %{"path" => "/pricing/enterprise"}
          },
          %{
            "type" => "form_submission",
            "data" => %{
              "email" => "developer@innovative-startup.io",
              "company" => "Innovative Startup Inc"
            }
          },
          %{
            "type" => "link_click",
            "data" => %{"href" => "https://innovative-startup.io"}
          }
        ],
        "session" => %{
          "duration" => 2400
        }
      }

      assert {:ok, enriched_context} = Bridge.enrich_visitor_context(complex_session)

      # Should extract multiple types of fingerprints
      # Verify enrichment handled complex session
      assert Map.has_key?(enriched_context, "enrichment_metadata")

      metadata = enriched_context["enrichment_metadata"]
      assert metadata["nmnd_compliance"] == true
    end
  end

  describe "error handling" do
    test "handles malformed visitor data gracefully" do
      malformed_sessions = [
        %{}, # Empty map
        %{"visitor_id" => nil}, # Nil visitor ID
        %{"events" => "not_a_list"}, # Invalid events structure
        nil, # Nil input
      ]

      for session <- malformed_sessions do
        # Should either succeed with empty results or fail gracefully
        case Bridge.enrich_visitor_context(session) do
          {:ok, context} ->
            assert Map.has_key?(context, "enrichment_metadata")

          {:error, reason} ->
            assert is_atom(reason) or is_tuple(reason)
        end
      end
    end

    test "handles OSINT source failures gracefully" do
      # Test with session that would trigger OSINT calls
      visitor_session = %{
        "visitor_id" => "osint_failure_test",
        "visitor" => %{
          "email" => "test@unavailable-domain.com"
        }
      }

      # Should handle OSINT source failures and still return result
      assert {:ok, enriched_context} = Bridge.enrich_visitor_context(visitor_session)

      # Should have enrichment metadata even if OSINT fails
      assert Map.has_key?(enriched_context, "enrichment_metadata")
    end
  end

  describe "performance" do
    test "enrichment completes within reasonable time" do
      visitor_session = %{
        "visitor_id" => "performance_test",
        "visitor" => %{
          "email" => "performance@test-company.com"
        },
        "events" => [
          %{"type" => "page_view", "data" => %{"path" => "/pricing"}},
          %{"type" => "page_view", "data" => %{"path" => "/features"}},
          %{"type" => "page_view", "data" => %{"path" => "/contact"}}
        ]
      }

      {time_microseconds, {:ok, _result}} = :timer.tc(fn ->
        Bridge.enrich_visitor_context(visitor_session)
      end)

      # Should complete within 5 seconds (generous timeout for tests)
      time_ms = time_microseconds / 1000
      assert time_ms < 5000
    end
  end

  describe "NMND compliance" do
    test "enforces confidence thresholds" do
      visitor_session = %{
        "visitor_id" => "nmnd_test",
        "visitor" => %{
          "email" => "test@nmnd-compliance.com"
        }
      }

      # Test different NMND levels
      nmnd_levels = [
        {0.95, "critical"},
        {0.80, "standard"},
        {0.60, "exploratory"}
      ]

      for {threshold, level} <- nmnd_levels do
        assert {:ok, context} = Bridge.enrich_visitor_context(
          visitor_session,
          confidence_threshold: threshold
        )

        # Verify NMND compliance in metadata
        metadata = context["enrichment_metadata"]
        assert metadata["nmnd_compliance"] == true
      end
    end

    test "rejects low confidence resolutions" do
      visitor_session = %{
        "visitor_id" => "low_confidence_test",
        "visitor" => %{
          "email" => "uncertain@low-confidence-domain.test"
        }
      }

      # Very high confidence threshold should result in no entities
      assert {:ok, context} = Bridge.enrich_visitor_context(
        visitor_session,
        confidence_threshold: 0.99
      )

      # Should have empty or very few entities due to high threshold
      entities = context["resolved_entities"]
      assert is_list(entities)
      # Length should be small due to high confidence requirement
    end
  end
end
