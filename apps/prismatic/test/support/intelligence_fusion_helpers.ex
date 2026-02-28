defmodule Prismatic.IntelligenceFusionHelpers do
  @moduledoc """
  Test helper functions for Intelligence Fusion integration tests.

  Provides utilities for setting up test environment, mocking external services,
  and asserting complex workflow behaviors across OSINT/DD/Academy systems.
  """

  import ExUnit.Assertions

  alias Prismatic.Intelligence.Fusion.SessionCoordinator
  alias Phoenix.PubSub

  @doc """
  Setup test environment with mocked external services.
  """
  def setup_test_environment do
    # Mock OSINT tools
    Application.put_env(:prismatic, :test_osint_tools, %{
      "email-intelligence-specialist" => &mock_email_intelligence/1,
      "osint-engines-specialist" => &mock_osint_engines/1,
      "czech-business-intelligence-specialist" => &mock_czech_business/1,
      "domain-intelligence-specialist" => &mock_domain_intelligence/1
    })

    # Mock DD entity creation
    Application.put_env(:prismatic, :test_dd_adapter, &mock_dd_adapter/1)

    # Mock Academy case generation
    Application.put_env(:prismatic, :test_academy_adapter, &mock_academy_adapter/1)

    :ok
  end

  @doc """
  Cleanup test environment.
  """
  def cleanup_test_environment do
    Application.delete_env(:prismatic, :test_osint_tools)
    Application.delete_env(:prismatic, :test_dd_adapter)
    Application.delete_env(:prismatic, :test_academy_adapter)
    :ok
  end

  @doc """
  Simulate OSINT completion by sending appropriate events to session coordinator.
  """
  def simulate_osint_completion(session_id, findings) do
    # Send OSINT completion event
    osint_event = %{
      event_type: "osint_collection_complete",
      session_id: session_id,
      findings: findings,
      total_tools: length(findings),
      successful_tools: length(findings),
      failed_tools: 0,
      timestamp: DateTime.utc_now()
    }

    :ok = SessionCoordinator.handle_osint_event(osint_event)
  end

  @doc """
  Assert that session has complete data lineage from OSINT → DD → Academy.
  """
  def assert_session_data_lineage(session) do
    # Should have OSINT findings
    osint_findings = session.workflow_state.metadata.osint_findings || []
    assert length(osint_findings) > 0, "Expected OSINT findings in session lineage"

    # Should have DD entity
    dd_entity = session.workflow_state.metadata.dd_entity
    assert dd_entity != nil, "Expected DD entity in session lineage"
    assert dd_entity.id != nil, "Expected DD entity to have ID"

    # Should have Academy case
    academy_case = session.workflow_state.metadata.academy_case
    assert academy_case != nil, "Expected Academy case in session lineage"
    assert academy_case.case_id != nil, "Expected Academy case to have case_id"

    # Verify data lineage connections
    assert dd_entity.identifier == session.target_entity,
           "DD entity identifier should match session target"

    assert academy_case.identifier == session.target_entity,
           "Academy case identifier should match session target"

    # Verify timestamps are in correct order
    osint_timestamp = get_earliest_finding_timestamp(osint_findings)
    dd_timestamp = dd_entity.created_at
    academy_timestamp = academy_case.created_at

    assert DateTime.compare(osint_timestamp, dd_timestamp) in [:lt, :eq],
           "OSINT should complete before or at DD creation"

    assert DateTime.compare(dd_timestamp, academy_timestamp) in [:lt, :eq],
           "DD should complete before or at Academy creation"

    :ok
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp mock_email_intelligence(email) do
    %{
      tool: "email-intelligence-specialist",
      data: %{
        email: email,
        domain: extract_domain(email),
        breach_count: 2,
        breaches: [
          %{
            name: "LinkedIn 2021",
            date: "2021-06-01",
            severity: "high",
            data_classes: ["email", "name", "phone"]
          },
          %{
            name: "Adobe 2013",
            date: "2013-10-01",
            severity: "medium",
            data_classes: ["email", "password"]
          }
        ],
        reputation: %{
          score: 0.7,
          sources: ["VirusTotal", "MXToolbox"],
          blacklisted: false
        },
        whois: %{
          registrar: "GoDaddy",
          creation_date: "2019-03-15",
          expiration_date: "2025-03-15"
        }
      },
      confidence: 0.85,
      timestamp: DateTime.utc_now()
    }
  end

  defp mock_osint_engines(identifier) do
    %{
      tool: "osint-engines-specialist",
      data: %{
        identifier: identifier,
        search_results: %{
          google: [
            %{
              title: "Professional Profile",
              url: "https://linkedin.com/in/#{identifier}",
              snippet: "..."
            },
            %{title: "Social Media", url: "https://twitter.com/#{identifier}", snippet: "..."}
          ],
          bing: [
            %{
              title: "News Article",
              url: "https://news.example.com/#{identifier}",
              snippet: "..."
            }
          ],
          duckduckgo: [
            %{title: "Forum Post", url: "https://forum.example.com/#{identifier}", snippet: "..."}
          ]
        },
        social_profiles: [
          %{platform: "LinkedIn", url: "https://linkedin.com/in/#{identifier}", confidence: 0.9},
          %{platform: "Twitter", url: "https://twitter.com/#{identifier}", confidence: 0.7}
        ],
        related_domains: ["example.com", "test.com"]
      },
      confidence: 0.78,
      timestamp: DateTime.utc_now()
    }
  end

  defp mock_czech_business(ico) do
    %{
      tool: "czech-business-intelligence-specialist",
      data: %{
        ico: ico,
        business_name: "Test Business s.r.o.",
        legal_form: "s.r.o.",
        address: %{
          street: "Václavské náměstí 1",
          city: "Praha 1",
          postal_code: "110 00",
          country: "Česká republika"
        },
        registration: %{
          court: "Městský soud v Praze",
          section: "C",
          insert: "123456",
          registration_date: "2020-01-15"
        },
        officers: [
          %{
            name: "Jan Novák",
            role: "jednatel",
            appointment_date: "2020-01-15"
          }
        ],
        activity: %{
          nace_code: "62010",
          description: "Činnosti v oblasti informačních technologií"
        },
        financial_info: %{
          share_capital: %{amount: 1, currency: "CZK"},
          last_filing: "2023-12-31"
        }
      },
      confidence: 0.92,
      timestamp: DateTime.utc_now()
    }
  end

  defp mock_domain_intelligence(domain) do
    %{
      tool: "domain-intelligence-specialist",
      data: %{
        domain: domain,
        whois: %{
          registrar: "GoDaddy",
          creation_date: "2019-03-15",
          expiration_date: "2025-03-15",
          nameservers: ["ns1.godaddy.com", "ns2.godaddy.com"],
          status: ["clientTransferProhibited", "clientUpdateProhibited"]
        },
        dns_records: %{
          a: ["192.168.1.1"],
          mx: [%{priority: 10, exchange: "mail.#{domain}"}],
          ns: ["ns1.godaddy.com", "ns2.godaddy.com"]
        },
        subdomains: ["www.#{domain}", "mail.#{domain}", "api.#{domain}"],
        ssl_info: %{
          valid: true,
          issuer: "Let's Encrypt",
          expires: "2025-06-15",
          san_domains: ["#{domain}", "www.#{domain}"]
        },
        reputation: %{
          safe_browsing: "safe",
          virus_total_score: 0,
          blacklist_status: false
        },
        technologies: [
          %{name: "Apache", version: "2.4.41", category: "Web server"},
          %{name: "PHP", version: "8.1", category: "Programming language"}
        ]
      },
      confidence: 0.88,
      timestamp: DateTime.utc_now()
    }
  end

  defp mock_dd_adapter(osint_findings) do
    # Create a mock DD entity based on OSINT findings
    primary_finding = List.first(osint_findings)

    %{
      id: "dd_entity_#{System.unique_integer()}",
      identifier:
        primary_finding[:data][:identifier] || primary_finding[:data][:email] ||
          primary_finding[:data][:domain] || primary_finding[:data][:ico],
      identifier_type: determine_identifier_type(primary_finding),
      metadata: aggregate_osint_metadata(osint_findings),
      created_at: DateTime.utc_now(),
      confidence_score: calculate_average_confidence(osint_findings),
      sources: Enum.map(osint_findings, & &1[:tool])
    }
  end

  defp mock_academy_adapter(dd_entity) do
    # Create a mock Academy case based on DD entity
    case_type =
      case dd_entity.identifier_type do
        :email -> :email_investigation
        :domain -> :domain_investigation
        :ico -> :company_investigation
        _ -> :general_investigation
      end

    %{
      case_id: "academy_case_#{System.unique_integer()}",
      identifier: dd_entity.identifier,
      case_type: case_type,
      difficulty: determine_difficulty(dd_entity),
      investigation_template: create_investigation_template(case_type),
      learning_objectives: create_learning_objectives(case_type),
      created_at: DateTime.utc_now(),
      source_entity_id: dd_entity.id,
      confidence_score: dd_entity.confidence_score
    }
  end

  defp extract_domain(email) when is_binary(email) do
    case String.split(email, "@") do
      [_user, domain] -> domain
      _ -> "unknown-domain.com"
    end
  end

  defp get_earliest_finding_timestamp(findings) do
    findings
    |> Enum.map(&(&1[:timestamp] || DateTime.utc_now()))
    |> Enum.min(DateTime, fn -> DateTime.utc_now() end)
  end

  defp determine_identifier_type(finding) do
    data = finding[:data] || %{}

    cond do
      Map.has_key?(data, :email) ->
        :email

      Map.has_key?(data, :domain) ->
        :domain

      Map.has_key?(data, :ico) ->
        :ico

      Map.has_key?(data, :identifier) ->
        identifier = data.identifier

        cond do
          String.contains?(identifier, "@") -> :email
          String.match?(identifier, ~r/^\d{8}$/) -> :ico
          String.contains?(identifier, ".") -> :domain
          true -> :unknown
        end

      true ->
        :unknown
    end
  end

  defp aggregate_osint_metadata(findings) do
    Enum.reduce(findings, %{}, fn finding, acc ->
      tool_data = Map.put(%{}, finding[:tool], finding[:data])
      Map.merge(acc, tool_data)
    end)
  end

  defp calculate_average_confidence(findings) do
    confidences = Enum.map(findings, &(&1[:confidence] || 0.5))
    Enum.sum(confidences) / length(confidences)
  end

  defp determine_difficulty(dd_entity) do
    case dd_entity.confidence_score do
      score when score >= 0.9 -> :advanced
      score when score >= 0.7 -> :intermediate
      _ -> :beginner
    end
  end

  defp create_investigation_template(case_type) do
    base_template = %{
      "phases" => ["collection", "analysis", "verification", "reporting"],
      "estimated_duration" => "45-60 minutes",
      "required_tools" => []
    }

    case case_type do
      :email_investigation ->
        Map.merge(base_template, %{
          "email_analysis_required" => true,
          "breach_verification" => true,
          "domain_reputation_check" => true,
          "required_tools" => ["email-intel", "breach-check", "domain-analysis"]
        })

      :domain_investigation ->
        Map.merge(base_template, %{
          "domain_analysis_required" => true,
          "whois_verification" => true,
          "subdomain_enumeration" => true,
          "required_tools" => ["whois", "subdomain-enum", "ssl-check"]
        })

      :company_investigation ->
        Map.merge(base_template, %{
          "company_analysis_required" => true,
          "registry_verification" => true,
          "financial_analysis" => true,
          "required_tools" => ["business-registry", "financial-check", "court-records"]
        })

      _ ->
        base_template
    end
  end

  defp create_learning_objectives(case_type) do
    base_objectives = [
      "Understand data collection techniques",
      "Apply analytical thinking to gathered intelligence",
      "Evaluate source reliability and confidence"
    ]

    case case_type do
      :email_investigation ->
        base_objectives ++
          [
            "Identify email breach exposure",
            "Assess email reputation and deliverability",
            "Correlate email with associated domains"
          ]

      :domain_investigation ->
        base_objectives ++
          [
            "Analyze domain registration patterns",
            "Identify potential security vulnerabilities",
            "Map domain infrastructure and relationships"
          ]

      :company_investigation ->
        base_objectives ++
          [
            "Navigate business registry systems",
            "Understand corporate structure and ownership",
            "Assess business risk factors"
          ]

      _ ->
        base_objectives
    end
  end
end
