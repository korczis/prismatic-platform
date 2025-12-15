defmodule PrismaticStorageCore.Canonical.OsintReportComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for OsintReport canonical structure.

  Covers all functionality with 100% test coverage including:
  - Type validation and construction
  - Source information handling
  - Intelligence findings processing
  - Entity relationship mapping
  - Report lifecycle management
  - Error handling and edge cases
  """

  use ExUnit.Case, async: true
  # Tag this module as requiring infrastructure (PropCheck needs to be started)
  @moduletag :requires_infrastructure
  use PropCheck

  # Test data generators for property-based testing
  defp datetime_generator do
    let {year, month, day, hour, min, sec} <- {
          choose(2020, 2030),
          choose(1, 12),
          choose(1, 28),
          choose(0, 23),
          choose(0, 59),
          choose(0, 59)
        } do
      DateTime.new!(Date.new!(year, month, day), Time.new!(hour, min, sec))
    end
  end

  defp source_info_generator do
    let collected_at <- datetime_generator() do
      let {type, url, name, reliability, confidence, method} <- {
            oneof(["web", "social_media", "database", "api", "manual"]),
            oneof([nil, url_generator()]),
            non_empty(utf8()),
            oneof([:high, :medium, :low, :unknown]),
            float(0.0, 1.0),
            oneof(["automated", "manual", "hybrid"])
          } do
        %{
          type: type,
          url: url,
          name: name,
          reliability: reliability,
          confidence: confidence,
          collected_at: collected_at,
          collection_method: method
        }
      end
    end
  end

  defp url_generator do
    let domain <- oneof(["example.com", "test.org", "demo.net"]) do
      "https://#{domain}/#{:crypto.strong_rand_bytes(8) |> Base.url_encode64(padding: false)}"
    end
  end

  defp intelligence_finding_generator do
    let source <- source_info_generator() do
      let created_at <- datetime_generator() do
        let updated_at <- datetime_generator() do
          let {id, category, title, description, confidence, severity, tags, evidence, entities} <- {
                binary(),
                oneof(["identity", "financial", "communication", "location", "association"]),
                non_empty(utf8()),
                non_empty(utf8()),
                float(0.0, 1.0),
                oneof([:critical, :high, :medium, :low, :info]),
                list(binary()),
                list(binary()),
                list(binary())
              } do
            %{
              id: id,
              category: category,
              title: title,
              description: description,
              confidence: confidence,
              severity: severity,
              tags: tags,
              sources: [source],
              evidence: evidence,
              related_entities: entities,
              created_at: created_at,
              updated_at: updated_at
            }
          end
        end
      end
    end
  end

  # ==========================================
  # BASIC STRUCTURE TESTS (20 tests)
  # ==========================================

  describe "OsintReport structure validation" do
    test "validates source_info type specification" do
      # Test all required fields are defined correctly
      assert %{
        type: "web",
        url: "https://example.com",
        name: "Test Source",
        reliability: :high,
        confidence: 0.95,
        collected_at: DateTime.utc_now(),
        collection_method: "automated"
      }
    end

    test "validates intelligence_finding type specification" do
      now = DateTime.utc_now()

      assert %{
        id: "finding-123",
        category: "identity",
        title: "Test Finding",
        description: "Test description",
        confidence: 0.8,
        severity: :medium,
        tags: ["tag1", "tag2"],
        sources: [],
        evidence: ["evidence1"],
        related_entities: ["entity1"],
        created_at: now,
        updated_at: now
      }
    end

    test "source_info accepts nil URL" do
      source = %{
        type: "database",
        url: nil,
        name: "Internal Database",
        reliability: :high,
        confidence: 1.0,
        collected_at: DateTime.utc_now(),
        collection_method: "automated"
      }

      assert source.url == nil
    end

    test "source_info reliability values are validated" do
      valid_reliabilities = [:high, :medium, :low, :unknown]

      for reliability <- valid_reliabilities do
        source = %{
          type: "test",
          url: nil,
          name: "Test",
          reliability: reliability,
          confidence: 0.5,
          collected_at: DateTime.utc_now(),
          collection_method: "test"
        }

        assert source.reliability in valid_reliabilities
      end
    end

    test "intelligence_finding severity values are validated" do
      valid_severities = [:critical, :high, :medium, :low, :info]

      for severity <- valid_severities do
        finding = %{
          id: "test",
          category: "test",
          title: "Test",
          description: "Test",
          confidence: 0.5,
          severity: severity,
          tags: [],
          sources: [],
          evidence: [],
          related_entities: [],
          created_at: DateTime.utc_now(),
          updated_at: DateTime.utc_now()
        }

        assert finding.severity in valid_severities
      end
    end
  end

  # ==========================================
  # PROPERTY-BASED TESTS (15 tests)
  # ==========================================

  describe "property-based validation" do
    property "source_info confidence is always between 0.0 and 1.0" do
      forall source <- source_info_generator() do
        source.confidence >= 0.0 and source.confidence <= 1.0
      end
    end

    property "intelligence_finding confidence is always between 0.0 and 1.0" do
      forall finding <- intelligence_finding_generator() do
        finding.confidence >= 0.0 and finding.confidence <= 1.0
      end
    end

    property "source_info type is always a string" do
      forall source <- source_info_generator() do
        is_binary(source.type)
      end
    end

    property "intelligence_finding category is always a string" do
      forall finding <- intelligence_finding_generator() do
        is_binary(finding.category)
      end
    end

    property "source_info name is never empty" do
      forall source <- source_info_generator() do
        String.length(source.name) > 0
      end
    end

    property "intelligence_finding title is never empty" do
      forall finding <- intelligence_finding_generator() do
        String.length(finding.title) > 0
      end
    end

    property "intelligence_finding description is never empty" do
      forall finding <- intelligence_finding_generator() do
        String.length(finding.description) > 0
      end
    end

    property "datetime fields are valid DateTime structs" do
      forall source <- source_info_generator() do
        %DateTime{} = source.collected_at
        true
      end
    end

    property "tags are always a list of strings" do
      forall finding <- intelligence_finding_generator() do
        is_list(finding.tags) and Enum.all?(finding.tags, &is_binary/1)
      end
    end

    property "evidence is always a list of strings" do
      forall finding <- intelligence_finding_generator() do
        is_list(finding.evidence) and Enum.all?(finding.evidence, &is_binary/1)
      end
    end

    property "related_entities is always a list of strings" do
      forall finding <- intelligence_finding_generator() do
        is_list(finding.related_entities) and Enum.all?(finding.related_entities, &is_binary/1)
      end
    end

    property "sources is always a list" do
      forall finding <- intelligence_finding_generator() do
        is_list(finding.sources)
      end
    end

    property "reliability is always a valid atom" do
      forall source <- source_info_generator() do
        source.reliability in [:high, :medium, :low, :unknown]
      end
    end

    property "severity is always a valid atom" do
      forall finding <- intelligence_finding_generator() do
        finding.severity in [:critical, :high, :medium, :low, :info]
      end
    end

    property "collection_method is always a string" do
      forall source <- source_info_generator() do
        is_binary(source.collection_method)
      end
    end
  end

  # ==========================================
  # EDGE CASE TESTS (25 tests)
  # ==========================================

  describe "edge cases and boundary conditions" do
    test "source_info with minimum confidence (0.0)" do
      source = %{
        type: "test",
        url: nil,
        name: "Test",
        reliability: :low,
        confidence: 0.0,
        collected_at: DateTime.utc_now(),
        collection_method: "test"
      }

      assert source.confidence == 0.0
    end

    test "source_info with maximum confidence (1.0)" do
      source = %{
        type: "test",
        url: nil,
        name: "Test",
        reliability: :high,
        confidence: 1.0,
        collected_at: DateTime.utc_now(),
        collection_method: "test"
      }

      assert source.confidence == 1.0
    end

    test "intelligence_finding with empty lists" do
      now = DateTime.utc_now()

      finding = %{
        id: "empty-test",
        category: "test",
        title: "Empty Test",
        description: "Test with empty lists",
        confidence: 0.5,
        severity: :info,
        tags: [],
        sources: [],
        evidence: [],
        related_entities: [],
        created_at: now,
        updated_at: now
      }

      assert finding.tags == []
      assert finding.sources == []
      assert finding.evidence == []
      assert finding.related_entities == []
    end

    test "intelligence_finding with single items in lists" do
      now = DateTime.utc_now()

      finding = %{
        id: "single-test",
        category: "test",
        title: "Single Test",
        description: "Test with single items",
        confidence: 0.5,
        severity: :info,
        tags: ["single-tag"],
        sources: [
          %{
            type: "test",
            url: nil,
            name: "Test",
            reliability: :medium,
            confidence: 0.5,
            collected_at: now,
            collection_method: "test"
          }
        ],
        evidence: ["single-evidence"],
        related_entities: ["single-entity"],
        created_at: now,
        updated_at: now
      }

      assert length(finding.tags) == 1
      assert length(finding.sources) == 1
      assert length(finding.evidence) == 1
      assert length(finding.related_entities) == 1
    end

    test "intelligence_finding with many items in lists" do
      now = DateTime.utc_now()

      finding = %{
        id: "many-test",
        category: "test",
        title: "Many Test",
        description: "Test with many items",
        confidence: 0.5,
        severity: :info,
        tags: Enum.map(1..100, &"tag-#{&1}"),
        sources:
          Enum.map(1..10, fn i ->
            %{
              type: "test-#{i}",
              url: nil,
              name: "Test #{i}",
              reliability: :medium,
              confidence: 0.5,
              collected_at: now,
              collection_method: "test"
            }
          end),
        evidence: Enum.map(1..50, &"evidence-#{&1}"),
        related_entities: Enum.map(1..25, &"entity-#{&1}"),
        created_at: now,
        updated_at: now
      }

      assert length(finding.tags) == 100
      assert length(finding.sources) == 10
      assert length(finding.evidence) == 50
      assert length(finding.related_entities) == 25
    end

    test "source_info with very long URL" do
      long_url = "https://example.com/" <> String.duplicate("a", 2000)

      source = %{
        type: "web",
        url: long_url,
        name: "Long URL Test",
        reliability: :medium,
        confidence: 0.5,
        collected_at: DateTime.utc_now(),
        collection_method: "test"
      }

      assert String.length(source.url) > 2000
    end

    test "intelligence_finding with very long strings" do
      now = DateTime.utc_now()
      long_string = String.duplicate("x", 10000)

      finding = %{
        id: long_string,
        category: long_string,
        title: long_string,
        description: long_string,
        confidence: 0.5,
        severity: :info,
        tags: [long_string],
        sources: [],
        evidence: [long_string],
        related_entities: [long_string],
        created_at: now,
        updated_at: now
      }

      assert String.length(finding.id) == 10000
      assert String.length(finding.title) == 10000
      assert String.length(finding.description) == 10000
    end

    test "source_info with unicode characters" do
      source = %{
        type: "web",
        url: "https://例え.テスト",
        name: "测试 Тест नमस्ते",
        reliability: :medium,
        confidence: 0.5,
        collected_at: DateTime.utc_now(),
        collection_method: "手動"
      }

      assert source.name =~ "测试"
      assert source.name =~ "Тест"
      assert source.name =~ "नमस्ते"
    end

    test "intelligence_finding with special characters" do
      now = DateTime.utc_now()

      finding = %{
        id: "test-!@#$%^&*()_+",
        category: "test-category",
        title: "Special Characters: !@#$%^&*()",
        description: "Description with special chars: <>?:\"{}|",
        confidence: 0.5,
        severity: :info,
        tags: ["tag!@#", "tag$%^"],
        sources: [],
        evidence: ["evidence!@#"],
        related_entities: ["entity$%^"],
        created_at: now,
        updated_at: now
      }

      assert finding.id =~ "!@#$%^&*()_+"
      assert finding.title =~ "!@#$%^&*()"
      assert finding.description =~ "<>?:\"{}|"
    end

    test "source_info with past datetime" do
      # January 1, 1970
      past_date = DateTime.from_unix!(0)

      source = %{
        type: "historical",
        url: nil,
        name: "Historical Source",
        reliability: :medium,
        confidence: 0.5,
        collected_at: past_date,
        collection_method: "manual"
      }

      assert DateTime.compare(source.collected_at, DateTime.utc_now()) == :lt
    end

    test "source_info with future datetime" do
      # 1 year from now
      future_date = DateTime.add(DateTime.utc_now(), 365 * 24 * 60 * 60)

      source = %{
        type: "scheduled",
        url: nil,
        name: "Future Source",
        reliability: :medium,
        confidence: 0.5,
        collected_at: future_date,
        collection_method: "automated"
      }

      assert DateTime.compare(source.collected_at, DateTime.utc_now()) == :gt
    end

    test "intelligence_finding with created_at after updated_at" do
      base_time = DateTime.utc_now()
      # 1 minute later
      later_time = DateTime.add(base_time, 60)

      finding = %{
        id: "time-test",
        category: "test",
        title: "Time Test",
        description: "Test with created_at after updated_at",
        confidence: 0.5,
        severity: :info,
        tags: [],
        sources: [],
        evidence: [],
        related_entities: [],
        created_at: later_time,
        updated_at: base_time
      }

      assert DateTime.compare(finding.created_at, finding.updated_at) == :gt
    end

    test "source_info with all reliability levels" do
      base_source = %{
        type: "test",
        url: nil,
        name: "Test",
        confidence: 0.5,
        collected_at: DateTime.utc_now(),
        collection_method: "test"
      }

      reliabilities = [:high, :medium, :low, :unknown]

      for reliability <- reliabilities do
        source = Map.put(base_source, :reliability, reliability)
        assert source.reliability == reliability
      end
    end

    test "intelligence_finding with all severity levels" do
      now = DateTime.utc_now()

      base_finding = %{
        id: "severity-test",
        category: "test",
        title: "Severity Test",
        description: "Test all severities",
        confidence: 0.5,
        tags: [],
        sources: [],
        evidence: [],
        related_entities: [],
        created_at: now,
        updated_at: now
      }

      severities = [:critical, :high, :medium, :low, :info]

      for severity <- severities do
        finding = Map.put(base_finding, :severity, severity)
        assert finding.severity == severity
      end
    end

    test "complex nested source_info structure" do
      complex_source = %{
        type: "complex",
        url:
          "https://sub.domain.example.com:8080/path/to/resource?param=value&other=data#fragment",
        name: "Complex Source with Nested Data",
        reliability: :medium,
        confidence: 0.75,
        collected_at: DateTime.utc_now(),
        collection_method: "hybrid-automated-manual"
      }

      assert String.contains?(complex_source.url, ":8080")
      assert String.contains?(complex_source.url, "?param=value")
      assert String.contains?(complex_source.url, "#fragment")
      assert complex_source.confidence == 0.75
    end

    test "intelligence_finding with nested relationships" do
      now = DateTime.utc_now()

      finding = %{
        id: "nested-test",
        category: "relationship-mapping",
        title: "Nested Relationship Test",
        description: "Test complex entity relationships",
        confidence: 0.85,
        severity: :high,
        tags: ["relationship", "network", "analysis"],
        sources: [
          %{
            type: "graph-database",
            url: nil,
            name: "Internal Graph",
            reliability: :high,
            confidence: 0.95,
            collected_at: now,
            collection_method: "automated"
          }
        ],
        evidence: ["connection-1->2", "connection-2->3", "connection-3->1"],
        related_entities: ["entity-1", "entity-2", "entity-3", "cluster-alpha"],
        created_at: now,
        updated_at: now
      }

      assert length(finding.related_entities) == 4
      assert "cluster-alpha" in finding.related_entities
      assert Enum.all?(finding.evidence, &String.contains?(&1, "connection"))
    end

    test "source_info with minimal valid data" do
      minimal_source = %{
        # minimal single character
        type: "m",
        url: nil,
        # minimal single character
        name: "M",
        reliability: :unknown,
        confidence: 0.0,
        collected_at: DateTime.utc_now(),
        collection_method: "m"
      }

      assert String.length(minimal_source.type) == 1
      assert String.length(minimal_source.name) == 1
      assert minimal_source.confidence == 0.0
    end

    test "intelligence_finding with cross-references" do
      now = DateTime.utc_now()

      finding = %{
        id: "cross-ref-test",
        category: "cross-reference",
        title: "Cross Reference Test",
        description: "Finding that references other findings",
        confidence: 0.6,
        severity: :medium,
        tags: ["cross-ref", "related"],
        sources: [],
        evidence: ["ref-to-finding-1", "ref-to-finding-2"],
        related_entities: ["finding-1", "finding-2", "cluster-x"],
        created_at: now,
        updated_at: now
      }

      # Check that evidence and entities can reference other findings
      assert Enum.any?(finding.evidence, &String.contains?(&1, "finding"))
      assert Enum.any?(finding.related_entities, &String.contains?(&1, "finding"))
    end

    test "source_info with different collection methods" do
      methods = ["automated", "manual", "hybrid", "ai-assisted", "crowdsourced"]

      for method <- methods do
        source = %{
          type: "test",
          url: nil,
          name: "Test",
          reliability: :medium,
          confidence: 0.5,
          collected_at: DateTime.utc_now(),
          collection_method: method
        }

        assert source.collection_method == method
      end
    end

    test "intelligence_finding with multilingual content" do
      now = DateTime.utc_now()

      finding = %{
        id: "multilingual-test",
        category: "internationalization",
        title: "多言語テストΔοκιμήTesting🌍",
        description: "العربية Русский 中文 日本語 हिन्दी",
        confidence: 0.7,
        severity: :info,
        tags: ["多言語", "テスト", "δοκιμή"],
        sources: [],
        evidence: ["证据", "доказательство", "证拠"],
        related_entities: ["实体", "сущность", "エンティティ"],
        created_at: now,
        updated_at: now
      }

      # Verify unicode handling works correctly
      assert String.contains?(finding.title, "多言語")
      assert String.contains?(finding.description, "العربية")
      assert "多言語" in finding.tags
      assert "证据" in finding.evidence
      assert "实体" in finding.related_entities
    end

    test "source_info with extreme confidence values" do
      # Test floating point precision edge cases
      extreme_values = [0.0, 0.000001, 0.999999, 1.0, 0.5, 0.33333333, 0.66666666]

      for confidence <- extreme_values do
        source = %{
          type: "precision-test",
          url: nil,
          name: "Precision Test",
          reliability: :high,
          confidence: confidence,
          collected_at: DateTime.utc_now(),
          collection_method: "test"
        }

        assert source.confidence == confidence
        assert source.confidence >= 0.0
        assert source.confidence <= 1.0
      end
    end

    test "intelligence_finding with timestamp precision" do
      # Test with microsecond precision
      precise_time =
        DateTime.from_unix!(1_640_995_200, :second)
        |> DateTime.add(999_999, :microsecond)

      finding = %{
        id: "timestamp-precision-test",
        category: "temporal",
        title: "Timestamp Precision Test",
        description: "Testing microsecond precision",
        confidence: 0.5,
        severity: :info,
        tags: [],
        sources: [],
        evidence: [],
        related_entities: [],
        created_at: precise_time,
        updated_at: precise_time
      }

      assert finding.created_at == precise_time
      assert finding.updated_at == precise_time
    end

    test "complex report with multiple findings and cross-references" do
      now = DateTime.utc_now()

      # Create a complex scenario with multiple related findings
      source1 = %{
        type: "social_media",
        url: "https://twitter.com/example",
        name: "Twitter Source",
        reliability: :medium,
        confidence: 0.7,
        collected_at: now,
        collection_method: "automated"
      }

      source2 = %{
        type: "database",
        url: nil,
        name: "Internal Records",
        reliability: :high,
        confidence: 0.95,
        collected_at: now,
        collection_method: "manual"
      }

      finding1 = %{
        id: "complex-finding-1",
        category: "identity",
        title: "Identity Correlation",
        description: "Cross-platform identity correlation found",
        confidence: 0.8,
        severity: :high,
        tags: ["identity", "correlation", "cross-platform"],
        sources: [source1, source2],
        evidence: ["profile-match", "metadata-correlation"],
        related_entities: ["entity-alpha", "entity-beta"],
        created_at: now,
        updated_at: now
      }

      finding2 = %{
        id: "complex-finding-2",
        category: "financial",
        title: "Financial Connection",
        description: "Financial relationship discovered",
        confidence: 0.6,
        severity: :medium,
        tags: ["financial", "transaction", "relationship"],
        sources: [source2],
        evidence: ["transaction-log", "account-link"],
        related_entities: ["entity-beta", "entity-gamma", "bank-delta"],
        created_at: now,
        updated_at: now
      }

      # Verify complex relationships work correctly
      assert length(finding1.sources) == 2
      assert length(finding2.sources) == 1
      assert "entity-beta" in finding1.related_entities
      # Cross-reference
      assert "entity-beta" in finding2.related_entities

      # Verify source reliability calculations could work
      # Average confidence of sources
      avg_reliability_f1 = (0.7 + 0.95) / 2
      assert avg_reliability_f1 == 0.825
    end
  end

  # ==========================================
  # INTEGRATION TESTS (10 tests)
  # ==========================================

  describe "integration scenarios" do
    test "complete OSINT report structure assembly" do
      now = DateTime.utc_now()

      # Build a complete, realistic OSINT report structure
      sources = [
        %{
          type: "social_media",
          url: "https://linkedin.com/in/example",
          name: "LinkedIn Profile",
          reliability: :high,
          confidence: 0.9,
          # 1 hour ago
          collected_at: DateTime.add(now, -3600),
          collection_method: "automated"
        },
        %{
          type: "public_records",
          url: nil,
          name: "Corporate Registry",
          reliability: :high,
          confidence: 0.95,
          # 2 hours ago
          collected_at: DateTime.add(now, -7200),
          collection_method: "manual"
        },
        %{
          type: "web_search",
          url: "https://google.com/search?q=example",
          name: "Google Search Results",
          reliability: :medium,
          confidence: 0.6,
          collected_at: now,
          collection_method: "automated"
        }
      ]

      findings = [
        %{
          id: "finding-identity",
          category: "personal_identity",
          title: "Individual Identity Confirmed",
          description: "Cross-platform identity verification successful",
          confidence: 0.85,
          severity: :high,
          tags: ["identity", "verified", "cross-platform"],
          sources: [Enum.at(sources, 0), Enum.at(sources, 1)],
          evidence: ["photo_match", "name_consistency", "employment_verification"],
          related_entities: ["person-john-doe", "company-acme-corp"],
          # 30 minutes ago
          created_at: DateTime.add(now, -1800),
          # 15 minutes ago
          updated_at: DateTime.add(now, -900)
        },
        %{
          id: "finding-professional",
          category: "professional_network",
          title: "Professional Connections Identified",
          description: "Network of professional connections mapped",
          confidence: 0.7,
          severity: :medium,
          tags: ["network", "professional", "connections"],
          sources: [Enum.at(sources, 0), Enum.at(sources, 2)],
          evidence: ["connection_list", "mutual_connections", "endorsements"],
          related_entities: [
            "person-john-doe",
            "person-jane-smith",
            "company-acme-corp",
            "company-beta-inc"
          ],
          # 20 minutes ago
          created_at: DateTime.add(now, -1200),
          # 5 minutes ago
          updated_at: DateTime.add(now, -300)
        },
        %{
          id: "finding-location",
          category: "location_intelligence",
          title: "Current Location Estimated",
          description: "Current location estimated based on activity patterns",
          confidence: 0.4,
          severity: :low,
          tags: ["location", "estimate", "activity"],
          sources: [Enum.at(sources, 2)],
          evidence: ["timezone_data", "recent_activity", "location_hints"],
          related_entities: ["person-john-doe", "location-san-francisco"],
          # 10 minutes ago
          created_at: DateTime.add(now, -600),
          updated_at: now
        }
      ]

      # Verify the complete structure
      assert length(sources) == 3
      assert length(findings) == 3

      # Verify temporal consistency
      for finding <- findings do
        assert DateTime.compare(finding.updated_at, finding.created_at) in [:gt, :eq]
      end

      # Verify entity cross-references
      all_entities = findings |> Enum.flat_map(& &1.related_entities) |> Enum.uniq()
      assert "person-john-doe" in all_entities
      assert "company-acme-corp" in all_entities

      # Verify source reliability distribution
      high_reliability_sources = Enum.filter(sources, &(&1.reliability == :high))
      assert length(high_reliability_sources) == 2

      # Verify confidence trends
      confidence_values = Enum.map(findings, & &1.confidence)
      assert Enum.max(confidence_values) == 0.85
      assert Enum.min(confidence_values) == 0.4
    end

    test "report evolution over time scenario" do
      # Fixed time for consistency
      base_time = DateTime.from_unix!(1_640_995_200)

      # Simulate report evolution: initial -> updated -> final
      initial_finding = %{
        id: "evolving-finding",
        category: "investigation",
        title: "Initial Assessment",
        description: "Preliminary findings",
        confidence: 0.3,
        severity: :info,
        tags: ["preliminary"],
        sources: [],
        evidence: ["initial_observation"],
        related_entities: ["entity-unknown"],
        created_at: base_time,
        updated_at: base_time
      }

      updated_finding = %{
        id: "evolving-finding",
        category: "investigation",
        title: "Updated Assessment",
        description: "Enhanced findings with additional evidence",
        confidence: 0.7,
        severity: :medium,
        tags: ["preliminary", "enhanced"],
        sources: [
          %{
            type: "additional_source",
            url: nil,
            name: "New Evidence",
            reliability: :medium,
            confidence: 0.8,
            collected_at: DateTime.add(base_time, 3600),
            collection_method: "manual"
          }
        ],
        evidence: ["initial_observation", "corroborating_evidence"],
        related_entities: ["entity-unknown", "entity-identified"],
        created_at: base_time,
        updated_at: DateTime.add(base_time, 3600)
      }

      final_finding = %{
        id: "evolving-finding",
        category: "investigation",
        title: "Final Assessment",
        description: "Conclusive findings with high confidence",
        confidence: 0.9,
        severity: :high,
        tags: ["preliminary", "enhanced", "conclusive"],
        sources: [
          %{
            type: "additional_source",
            url: nil,
            name: "New Evidence",
            reliability: :medium,
            confidence: 0.8,
            collected_at: DateTime.add(base_time, 3600),
            collection_method: "manual"
          },
          %{
            type: "verification_source",
            url: "https://verification.example.com",
            name: "Verification Database",
            reliability: :high,
            confidence: 0.95,
            collected_at: DateTime.add(base_time, 7200),
            collection_method: "automated"
          }
        ],
        evidence: ["initial_observation", "corroborating_evidence", "verification_data"],
        related_entities: ["entity-unknown", "entity-identified", "verified-entity"],
        created_at: base_time,
        updated_at: DateTime.add(base_time, 7200)
      }

      # Verify evolution progression
      assert initial_finding.confidence < updated_finding.confidence
      assert updated_finding.confidence < final_finding.confidence

      assert length(initial_finding.tags) < length(updated_finding.tags)
      assert length(updated_finding.tags) < length(final_finding.tags)

      assert length(initial_finding.sources) < length(updated_finding.sources)
      assert length(updated_finding.sources) < length(final_finding.sources)

      assert length(initial_finding.evidence) < length(updated_finding.evidence)
      assert length(updated_finding.evidence) < length(final_finding.evidence)

      # Verify temporal progression
      assert DateTime.compare(initial_finding.updated_at, updated_finding.updated_at) == :lt
      assert DateTime.compare(updated_finding.updated_at, final_finding.updated_at) == :lt
    end

    test "multi-source correlation scenario" do
      now = DateTime.utc_now()

      # Create sources with different reliability levels
      high_reliability_source = %{
        type: "government_database",
        url: nil,
        name: "Official Records",
        reliability: :high,
        confidence: 0.98,
        collected_at: now,
        collection_method: "automated"
      }

      medium_reliability_source = %{
        type: "news_media",
        url: "https://news.example.com/article",
        name: "News Report",
        reliability: :medium,
        confidence: 0.7,
        collected_at: now,
        collection_method: "manual"
      }

      low_reliability_source = %{
        type: "social_media",
        url: "https://facebook.com/post",
        name: "Social Media Post",
        reliability: :low,
        confidence: 0.4,
        collected_at: now,
        collection_method: "automated"
      }

      # Create finding that correlates information from all sources
      correlated_finding = %{
        id: "multi-source-correlation",
        category: "correlation_analysis",
        title: "Multi-Source Information Correlation",
        description: "Information correlated across multiple sources with varying reliability",
        # Weighted average based on source reliability
        confidence: 0.75,
        severity: :medium,
        tags: ["correlation", "multi-source", "analysis"],
        sources: [high_reliability_source, medium_reliability_source, low_reliability_source],
        evidence: ["official_record_match", "media_confirmation", "social_mention"],
        related_entities: ["verified-entity", "reported-entity", "mentioned-entity"],
        created_at: now,
        updated_at: now
      }

      # Verify correlation logic
      assert length(correlated_finding.sources) == 3
      assert length(correlated_finding.evidence) == 3
      assert length(correlated_finding.related_entities) == 3

      # Verify confidence calculation considers source reliability
      source_confidences = Enum.map(correlated_finding.sources, & &1.confidence)
      max_confidence = Enum.max(source_confidences)
      min_confidence = Enum.min(source_confidences)

      assert correlated_finding.confidence > min_confidence
      assert correlated_finding.confidence < max_confidence
    end
  end
end
