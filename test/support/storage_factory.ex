defmodule PrismaticStorage.Test.StorageFactory do
  @moduledoc """
  Factory for generating realistic test data for storage adapter testing.

  Provides various data patterns commonly stored in the Prismatic platform:
  - OSINT investigation data
  - User profiles and preferences
  - Analytics and metrics
  - Business entity information
  - Legal documents and evidence
  """

  import ExMachina

  @doc """
  Generates a simple key-value pair for basic storage testing.
  """
  def key_value_factory do
    %{
      key: "test_#{sequence("key", & &1)}",
      value: %{
        message: "Test value #{sequence("value", & &1)}",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        metadata: %{source: "test", category: "basic"}
      }
    }
  end

  @doc """
  Generates realistic OSINT data similar to investigation artifacts.
  """
  def osint_data_factory do
    %{
      key: "osint_#{Faker.Internet.domain_name()}_#{sequence("osint", & &1)}",
      value: %{
        target: %{
          identifier: Faker.Internet.email(),
          type: "email",
          confidence: Enum.random([0.75, 0.85, 0.92, 0.97])
        },
        sources: [
          %{
            name: "haveibeenpwned",
            url: "https://haveibeenpwned.com",
            data: %{
              breaches: [
                %{
                  name: "Adobe",
                  date: "2013-10-04",
                  description: "Email addresses and encrypted passwords"
                }
              ]
            },
            confidence: 0.95
          },
          %{
            name: "whois",
            url: "https://whois.net",
            data: %{
              domain: Faker.Internet.domain_name(),
              registrar: "GoDaddy",
              created: "2020-01-15",
              expires: "2025-01-15"
            },
            confidence: 0.88
          }
        ],
        analysis: %{
          risk_score: Enum.random([:low, :medium, :high]),
          risk_factors: ["email_breach", "domain_registered_recently"],
          summary: "Email found in 1 breach, domain registered 4 years ago."
        },
        metadata: %{
          investigation_id: "inv_#{sequence("investigation", & &1)}",
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          created_by: "osint_agent_#{sequence("agent", & &1)}",
          version: "1.0"
        }
      }
    }
  end

  @doc """
  Generates user profile data for testing user storage patterns.
  """
  def user_profile_factory do
    %{
      key: "user_#{sequence("user", & &1)}",
      value: %{
        id: sequence("user", & &1),
        name: Faker.Person.name(),
        email: Faker.Internet.email(),
        preferences: %{
          theme: Enum.random(["light", "dark", "auto"]),
          language: Enum.random(["en", "cs", "de", "fr"]),
          notifications: %{
            email: true,
            push: Enum.random([true, false]),
            sms: false
          }
        },
        subscription: %{
          tier: Enum.random(["free", "pro", "enterprise"]),
          expires_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 365, :day),
          features: ["basic_search", "advanced_analytics"]
        },
        metadata: %{
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          last_login: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -Enum.random(1..30), :day),
          login_count: Enum.random(1..500)
        }
      }
    }
  end

  @doc """
  Generates analytics metrics data for testing time-series storage.
  """
  def analytics_data_factory do
    %{
      key: "metrics_#{Date.utc_today()}_#{sequence("metrics", & &1)}",
      value: %{
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
        metrics: %{
          active_users: Enum.random(100..5000),
          investigations_created: Enum.random(10..100),
          api_requests: Enum.random(1000..50_000),
          response_time_ms: Enum.random(50..500),
          error_rate: Enum.random(0..5) / 100
        },
        dimensions: %{
          region: Enum.random(["us-east", "us-west", "eu-central", "ap-southeast"]),
          environment: Enum.random(["prod", "staging", "dev"]),
          version: "0.3.#{Enum.random(0..9)}"
        },
        metadata: %{
          collected_by: "telemetry_agent",
          aggregation_window: "1h",
          data_quality: "high"
        }
      }
    }
  end

  @doc """
  Generates business entity data for testing Czech registry integrations.
  """
  def business_entity_factory do
    ico = Enum.random(10_000_000..99_999_999) |> to_string()

    %{
      key: "entity_ico_#{ico}",
      value: %{
        ico: ico,
        name: Faker.Company.name(),
        legal_form: Enum.random(["s.r.o.", "a.s.", "v.o.s.", "k.s."]),
        address: %{
          street: Faker.Address.street_address(),
          city: Faker.Address.city(),
          zip: Enum.random(10_000..99_999) |> to_string(),
          country: "Česká republika"
        },
        status: Enum.random(["active", "inactive", "liquidation"]),
        founded: Date.add(Date.utc_today(), -Enum.random(365..7300)),
        capital: %{
          amount: Enum.random(1..10_000_000),
          currency: "CZK"
        },
        people: [
          %{
            name: Faker.Person.name(),
            role: Enum.random(["jednatel", "prokurista", "společník"]),
            address: Faker.Address.city()
          }
        ],
        metadata: %{
          source: "ares",
          last_updated: DateTime.utc_now() |> DateTime.truncate(:second),
          confidence: 0.95,
          data_quality: "high"
        }
      }
    }
  end

  @doc """
  Generates large nested document for testing complex data structures.
  """
  def complex_document_factory do
    %{
      key: "complex_doc_#{sequence("doc", & &1)}",
      value: %{
        document_id: "doc_#{sequence("document", & &1)}",
        title: Faker.Lorem.sentence(),
        content: %{
          sections: Enum.map(1..5, fn i ->
            %{
              id: "section_#{i}",
              title: Faker.Lorem.sentence(3),
              content: Faker.Lorem.paragraph(10),
              subsections: Enum.map(1..3, fn j ->
                %{
                  id: "subsection_#{i}_#{j}",
                  title: Faker.Lorem.sentence(2),
                  content: Faker.Lorem.paragraph(5),
                  metadata: %{
                    word_count: Enum.random(50..200),
                    sentiment: Enum.random(["positive", "neutral", "negative"])
                  }
                }
              end)
            }
          end),
          attachments: Enum.map(1..Enum.random(0..3), fn i ->
            %{
              filename: "attachment_#{i}.pdf",
              size_bytes: Enum.random(1024..1_048_576),
              mime_type: "application/pdf",
              checksum: :crypto.strong_rand_bytes(32) |> Base.encode16(case: :lower)
            }
          end)
        },
        tags: Enum.take_random(["legal", "financial", "investigation", "public", "sensitive", "archived"], Enum.random(1..4)),
        classification: Enum.random(["public", "internal", "confidential", "restricted"]),
        metadata: %{
          created_at: DateTime.utc_now() |> DateTime.truncate(:second),
          created_by: Faker.Person.name(),
          version: "1.#{Enum.random(0..9)}",
          size_estimate: "large",
          processing_time_ms: Enum.random(100..5000)
        }
      }
    }
  end

  @doc """
  Generates a batch of data items for bulk operation testing.
  """
  def batch_data_factory(attrs \\ %{}) do
    count = Map.get(attrs, :count, 100)
    type = Map.get(attrs, :type, :mixed)

    items = case type do
      :osint -> build_list(count, :osint_data)
      :users -> build_list(count, :user_profile)
      :analytics -> build_list(count, :analytics_data)
      :entities -> build_list(count, :business_entity)
      :complex -> build_list(count, :complex_document)
      :mixed ->
        [
          build_list(div(count, 5), :osint_data),
          build_list(div(count, 5), :user_profile),
          build_list(div(count, 5), :analytics_data),
          build_list(div(count, 5), :business_entity),
          build_list(div(count, 5), :complex_document)
        ]
        |> List.flatten()
        |> Enum.shuffle()
    end

    Enum.map(items, fn item ->
      {item.key, item.value}
    end)
  end

  # ===========================================================================
  # E2E Testing Factories (With Ecto Schemas)
  # ===========================================================================

  @doc """
  Generates a complete investigation case for E2E testing.
  """
  def investigation_case_factory do
    %{
      identifier: Faker.Internet.email(),
      identifier_type: Enum.random([:email, :ico, :phone, :domain, :ip, :person]),
      status: Enum.random([:pending, :active, :completed, :archived]),
      priority: Enum.random([:low, :normal, :high, :urgent]),
      tags: Enum.take_random(["osint", "email", "business", "czech-registry", "urgent"], Enum.random(1..3)),
      metadata: %{
        source: "E2E Factory",
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        test_run: true
      },
      assigned_to: "test_analyst@example.com"
    }
  end

  @doc """
  Generates an epistemic run for E2E testing.
  """
  def epistemic_run_factory do
    %{
      status: Enum.random([:pending, :initializing, :osint_collection, :ir_analysis, :validation, :synthesis, :completed, :failed, :cancelled]),
      progress: %{
        current_phase: "osint_collection",
        completion_pct: Enum.random(0..100),
        agents_active: Enum.take_random(["agent-1", "agent-2", "agent-3"], Enum.random(1..3)),
        artifacts_collected: Enum.random(0..20)
      },
      agents_used: ["email-intelligence-specialist", "osint-engines-specialist"],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.add(-3600, :second) |> DateTime.truncate(:second),
      completed_at: nil,
      duration_ms: nil,
      mcp_context: %{
        blackboard_key: "epistemic_run:#{Ecto.UUID.generate()}",
        society_id: "osint_society_001"
      },
      metadata: %{
        source: "E2E Factory",
        test_run: true
      }
    }
  end

  @doc """
  Generates an IR result for E2E testing.
  """
  def ir_result_factory do
    result_type = Enum.random([:osint_data, :analysis, :evidence, :metadata])

    base = %{
      agent_id: "test-agent-#{sequence("agent", & &1)}",
      result_type: result_type,
      confidence_score: Enum.random(75..99) / 100,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        source: "E2E Factory",
        test_run: true
      }
    }

    case result_type do
      :osint_data ->
        Map.put(base, :osint_data, %{
          source: Enum.random(["haveibeenpwned", "whois", "ares"]),
          data_type: Enum.random(["email_breaches", "domain_info", "business_registry"]),
          data: %{
            test_field: "test_value_#{sequence("osint", & &1)}",
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        })

      :analysis ->
        Map.put(base, :analysis, %{
          analysis_type: "risk_assessment",
          risk_level: Enum.random(["low", "medium", "high"]),
          risk_score: Enum.random(0..100) / 100,
          risk_factors: [
            %{
              factor: "test_factor",
              severity: Enum.random(["low", "medium", "high"]),
              weight: 0.3
            }
          ]
        })

      :evidence ->
        Map.put(base, :evidence, %{
          evidence_type: "screenshot",
          description: "Test evidence item #{sequence("evidence", & &1)}",
          url: "https://example.com/evidence/#{sequence("evidence", & &1)}.png",
          collected_at: DateTime.utc_now() |> DateTime.truncate(:second)
        })

      :metadata ->
        Map.put(base, :metadata, %{
          test_metadata: true,
          sequence: sequence("metadata", & &1)
        })
    end
  end

  @doc """
  Generates an epistemic report for E2E testing.
  """
  def epistemic_report_factory do
    %{
      summary: """
      Test epistemic report generated by E2E factory.

      This report contains synthesized findings from multiple agents
      and demonstrates the complete investigation pipeline.
      """,
      confidence_score: Enum.random(75..95) / 100,
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
      sources: [
        %{
          type: "test_source",
          url: "https://example.com/source/#{sequence("source", & &1)}",
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
          reliability: "high",
          agent_id: "test-agent"
        }
      ],
      risk_assessment: %{
        level: Enum.random(["low", "medium", "high"]),
        score: Enum.random(0..100) / 100,
        factors: [
          %{
            factor: "test_risk_factor",
            severity: "medium",
            weight: 0.5,
            description: "Test risk factor for E2E testing"
          }
        ],
        mitigation: [
          %{
            priority: "high",
            action: "Test mitigation action",
            impact: "Test impact assessment"
          }
        ]
      },
      evidence: [
        %{
          type: "test_evidence",
          description: "Test evidence item",
          url: "https://example.com/evidence/test.png",
          source: "test_source",
          confidence: 0.95,
          collected_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      ],
      recommendations: [
        %{
          priority: "high",
          category: "security",
          action: "Test recommendation",
          rationale: "Test rationale",
          expected_impact: "High impact",
          implementation_notes: "Test implementation notes"
        }
      ],
      metadata: %{
        source: "E2E Factory",
        test_run: true,
        agents_contributed: 3,
        total_artifacts: Enum.random(10..20)
      }
    }
  end

  @doc """
  Generates a complete investigation workflow (case + run + results + report).
  """
  def complete_investigation_factory do
    case_data = build(:investigation_case)
    run_data = build(:epistemic_run)
    results_data = build_list(Enum.random(3..8), :ir_result)
    report_data = build(:epistemic_report)

    %{
      case: case_data,
      run: run_data,
      results: results_data,
      report: report_data
    }
  end

  @doc """
  Generates realistic search queries for testing query operations.
  """
  def search_query_factory do
    %{
      type: Enum.random([:exact_match, :pattern_match, :range_query, :complex_filter]),
      params: case Enum.random([:exact_match, :pattern_match, :range_query, :complex_filter]) do
        :exact_match ->
          %{key: "user_#{Enum.random(1..1000)}"}

        :pattern_match ->
          %{pattern: "osint_*#{Faker.Internet.domain_suffix()}*"}

        :range_query ->
          %{
            field: "metadata.created_at",
            from: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -30, :day),
            to: DateTime.utc_now() |> DateTime.truncate(:second)
          }

        :complex_filter ->
          %{
            filters: %{
              "analysis.risk_score" => Enum.random([:low, :medium, :high]),
              "metadata.confidence" => %{gte: 0.8},
              "sources.name" => ["haveibeenpwned", "whois"]
            },
            sort: "metadata.created_at",
            limit: Enum.random(10..100)
          }
      end
    }
  end
end
