# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.Investigations.MockAgents do
  @moduledoc """
  Mock agent response generator for epistemic investigation testing.

  Generates realistic IRResult data for testing phase execution without
  requiring actual agent implementations. Supports all agent types with
  configurable delays and confidence scores.

  ## Agent Types

  ### OSINT Fetchers
  - `:email_intelligence_specialist` - Email breaches, reputation, WHOIS
  - `:osint_engines_specialist` - Multi-engine OSINT (Google, Bing, etc.)
  - `:czech_business_intelligence_specialist` - Czech business registry (IČO)

  ### Reasoning Agents
  - `:risk_intelligence_commander` - Risk assessment and scoring
  - `:identity_intelligence_commander` - Identity verification
  - `:pattern_analysis_specialist` - Pattern recognition

  ## Examples

      # Generate email intelligence response
      iex> MockAgents.generate_response(:email_intelligence_specialist, "test@example.com")
      %{
        agent_id: "email_intelligence_specialist",
        artifact_type: :osint_data,
        confidence: 0.85,
        data: %{...},
        source: "mock_agent"
      }

      # Generate risk analysis
      iex> MockAgents.generate_response(:risk_intelligence_commander, "test@example.com")
      %{
        agent_id: "risk_intelligence_commander",
        artifact_type: :analysis,
        confidence: 0.78,
        data: %{risk_level: "medium", ...}
      }
  """

  require Logger

  @type agent_id :: atom()
  @type target_identifier :: String.t()
  @type ir_result_data :: map()

  # Configurable delays for realistic simulation (milliseconds)
  @default_delay 500
  @osint_delay 800
  @analysis_delay 1200

  @doc """
  Generate mock IRResult data for specified agent.

  ## Parameters
    - `agent_id` - Agent identifier (atom)
    - `identifier` - Investigation target identifier
    - `opts` - Options (delay_ms, confidence_override)

  ## Returns
    Map with IRResult fields ready for insertion

  ## Examples

      iex> MockAgents.generate_response(:email_intelligence_specialist, "john@example.com")
      %{agent_id: "email_intelligence_specialist", ...}

      iex> MockAgents.generate_response(:risk_intelligence_commander, "test@example.com", delay_ms: 0)
      %{agent_id: "risk_intelligence_commander", ...}
  """
  @spec generate_response(agent_id(), target_identifier(), keyword()) :: ir_result_data()
  def generate_response(agent_id, identifier, opts \\ []) do
    delay_ms = Keyword.get(opts, :delay_ms, get_delay(agent_id))

    # Simulate agent processing time with non-blocking delay
    if delay_ms > 0 do
      receive do
        :cancel_processing -> {:error, :cancelled}
      after
        delay_ms -> :ok
      end
    end

    Logger.info("MockAgent #{agent_id} processing identifier: #{identifier}")

    case agent_id do
      :email_intelligence_specialist ->
        generate_email_intelligence(identifier, opts)

      :osint_engines_specialist ->
        generate_osint_engines(identifier, opts)

      :czech_business_intelligence_specialist ->
        generate_czech_business(identifier, opts)

      :risk_intelligence_commander ->
        generate_risk_assessment(identifier, opts)

      :identity_intelligence_commander ->
        generate_identity_verification(identifier, opts)

      :pattern_analysis_specialist ->
        generate_pattern_analysis(identifier, opts)

      :google_hacking_specialist ->
        generate_google_hacking(identifier, opts)

      :web_crawler_specialist ->
        generate_web_crawler(identifier, opts)

      _unknown ->
        Logger.warning("Unknown agent type: #{agent_id}, returning generic response")
        generate_generic_response(agent_id, identifier, opts)
    end
  end

  @doc """
  Generate multiple mock responses for a list of agents.

  ## Examples

      iex> MockAgents.generate_batch([
      ...>   :email_intelligence_specialist,
      ...>   :risk_intelligence_commander
      ...> ], "test@example.com")
      [%{agent_id: "email_intelligence_specialist", ...}, ...]
  """
  @spec generate_batch([agent_id()], target_identifier(), keyword()) :: [ir_result_data()]
  def generate_batch(agent_ids, identifier, opts \\ []) do
    Enum.map(agent_ids, fn agent_id ->
      generate_response(agent_id, identifier, opts)
    end)
  end

  ## Private Functions - Agent-Specific Generators

  @spec generate_email_intelligence(target_identifier(), keyword()) :: ir_result_data()
  defp generate_email_intelligence(email, opts) do
    confidence = Keyword.get(opts, :confidence_override, 0.85)

    %{
      agent_id: "email_intelligence_specialist",
      artifact_type: :osint_data,
      confidence: confidence,
      data: %{
        email: email,
        breaches: [
          %{
            name: "LinkedIn",
            date: "2021-06-01",
            records_affected: 700_000_000,
            data_types: ["emails", "names", "phone_numbers"]
          },
          %{
            name: "Adobe",
            date: "2013-10-04",
            records_affected: 153_000_000,
            data_types: ["emails", "passwords"]
          }
        ],
        reputation: %{
          score: 0.72,
          deliverability: "good",
          spam_score: 0.15
        },
        whois: %{
          domain: extract_domain(email),
          registrar: "GoDaddy",
          registration_date: "2010-03-15",
          expiration_date: "2026-03-15"
        },
        verification: %{
          valid_format: true,
          mx_records: true,
          smtp_valid: true
        }
      },
      source: "mock_email_intelligence",
      metadata: %{
        mock: true,
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  @spec generate_osint_engines(target_identifier(), keyword()) :: ir_result_data()
  defp generate_osint_engines(identifier, opts) do
    confidence = Keyword.get(opts, :confidence_override, 0.78)

    %{
      agent_id: "osint_engines_specialist",
      artifact_type: :osint_data,
      confidence: confidence,
      data: %{
        identifier: identifier,
        search_results: [
          %{
            engine: "Google",
            results_count: 127,
            top_result: "https://example.com/profile/#{identifier}",
            snippet: "Professional profile and contact information..."
          },
          %{
            engine: "Bing",
            results_count: 89,
            top_result: "https://linkedin.com/in/#{identifier}",
            snippet: "LinkedIn profile with work history..."
          },
          %{
            engine: "DuckDuckGo",
            results_count: 54,
            top_result: "https://github.com/#{identifier}",
            snippet: "Open source contributions and repositories..."
          }
        ],
        social_profiles: [
          %{platform: "LinkedIn", url: "https://linkedin.com/in/#{identifier}", verified: true},
          %{platform: "GitHub", url: "https://github.com/#{identifier}", verified: true},
          %{platform: "Twitter", url: "https://twitter.com/#{identifier}", verified: false}
        ],
        related_entities: [
          %{type: "organization", name: "Acme Corp", relationship: "employment"},
          %{type: "location", name: "Prague, Czech Republic", confidence: 0.85}
        ]
      },
      source: "mock_osint_engines",
      metadata: %{
        mock: true,
        engines_queried: ["Google", "Bing", "DuckDuckGo"],
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  @spec generate_czech_business(target_identifier(), keyword()) :: ir_result_data()
  defp generate_czech_business(ico, opts) do
    confidence = Keyword.get(opts, :confidence_override, 0.92)

    %{
      agent_id: "czech_business_intelligence_specialist",
      artifact_type: :osint_data,
      confidence: confidence,
      data: %{
        ico: ico,
        company_name: "Test s.r.o.",
        legal_form: "s.r.o.",
        registration_date: "2015-06-15",
        status: "active",
        address: %{
          street: "Václavské náměstí 123",
          city: "Praha 1",
          postal_code: "110 00",
          country: "CZ"
        },
        officers: [
          %{
            name: "Jan Novák",
            role: "jednatel",
            appointed: "2015-06-15"
          }
        ],
        financial_data: %{
          revenue_2023: 5_000_000,
          profit_2023: 500_000,
          employees: 12
        },
        court_records: [],
        insolvency: %{status: "none", records: []}
      },
      source: "mock_czech_business",
      metadata: %{
        mock: true,
        registry: "ARES",
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  @spec generate_risk_assessment(target_identifier(), keyword()) :: ir_result_data()
  defp generate_risk_assessment(identifier, opts) do
    confidence = Keyword.get(opts, :confidence_override, 0.88)

    # Determine risk level based on identifier characteristics
    risk_level = determine_mock_risk_level(identifier)
    risk_score = risk_level_to_score(risk_level)

    %{
      agent_id: "risk_intelligence_commander",
      artifact_type: :analysis,
      confidence: confidence,
      data: %{
        identifier: identifier,
        risk_level: risk_level,
        risk_score: risk_score,
        risk_factors: [
          %{factor: "data_breaches", severity: "medium", contribution: 0.3},
          %{factor: "public_exposure", severity: "low", contribution: 0.1},
          %{factor: "suspicious_activity", severity: "low", contribution: 0.05}
        ],
        mitigation_strategies: [
          %{priority: "high", action: "Enable multi-factor authentication"},
          %{priority: "medium", action: "Monitor for suspicious login attempts"},
          %{priority: "low", action: "Regular security audits"}
        ],
        threat_vectors: [
          %{type: "phishing", probability: 0.45, impact: "high"},
          %{type: "credential_stuffing", probability: 0.30, impact: "medium"}
        ]
      },
      source: "mock_risk_assessment",
      metadata: %{
        mock: true,
        assessment_method: "multi-factor_analysis",
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  @spec generate_identity_verification(target_identifier(), keyword()) :: ir_result_data()
  defp generate_identity_verification(identifier, opts) do
    confidence = Keyword.get(opts, :confidence_override, 0.83)

    %{
      agent_id: "identity_intelligence_commander",
      artifact_type: :analysis,
      confidence: confidence,
      data: %{
        identifier: identifier,
        identity_confidence: 0.87,
        verification_sources: [
          %{source: "government_registry", verified: true, confidence: 0.95},
          %{source: "social_media", verified: true, confidence: 0.75},
          %{source: "professional_networks", verified: true, confidence: 0.80}
        ],
        correlations: [
          %{
            type: "email_phone",
            match: true,
            confidence: 0.92,
            source: "contact_database"
          },
          %{
            type: "name_address",
            match: true,
            confidence: 0.85,
            source: "public_records"
          }
        ],
        consistency_score: 0.88,
        anomalies: []
      },
      source: "mock_identity_verification",
      metadata: %{
        mock: true,
        verification_method: "multi_source_correlation",
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  @spec generate_pattern_analysis(target_identifier(), keyword()) :: ir_result_data()
  defp generate_pattern_analysis(identifier, opts) do
    confidence = Keyword.get(opts, :confidence_override, 0.76)

    %{
      agent_id: "pattern_analysis_specialist",
      artifact_type: :analysis,
      confidence: confidence,
      data: %{
        identifier: identifier,
        patterns_detected: [
          %{
            pattern: "consistent_naming_convention",
            frequency: 0.92,
            significance: "high"
          },
          %{
            pattern: "geographic_clustering",
            frequency: 0.78,
            significance: "medium"
          }
        ],
        temporal_analysis: %{
          activity_peaks: ["09:00-12:00", "14:00-17:00"],
          timezone: "Europe/Prague",
          regularity_score: 0.85
        },
        network_analysis: %{
          cluster_id: "cluster_42",
          centrality_score: 0.65,
          connections_count: 47
        }
      },
      source: "mock_pattern_analysis",
      metadata: %{
        mock: true,
        analysis_period: "last_90_days",
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  @spec generate_google_hacking(target_identifier(), keyword()) :: ir_result_data()
  defp generate_google_hacking(identifier, opts) do
    confidence = Keyword.get(opts, :confidence_override, 0.70)

    %{
      agent_id: "google_hacking_specialist",
      artifact_type: :osint_data,
      confidence: confidence,
      data: %{
        identifier: identifier,
        dorks_used: [
          "site:*.com \"#{identifier}\"",
          "filetype:pdf \"#{identifier}\"",
          "intext:\"#{identifier}\" site:linkedin.com"
        ],
        findings: [
          %{
            type: "document",
            url: "https://example.com/docs/#{identifier}.pdf",
            snippet: "Confidential project documentation...",
            risk: "medium"
          },
          %{
            type: "profile",
            url: "https://forum.example.com/user/#{identifier}",
            snippet: "Forum profile with technical discussions...",
            risk: "low"
          }
        ],
        exposed_data_types: ["documents", "forum_posts", "public_profiles"]
      },
      source: "mock_google_hacking",
      metadata: %{
        mock: true,
        dorks_count: 15,
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  @spec generate_web_crawler(target_identifier(), keyword()) :: ir_result_data()
  defp generate_web_crawler(identifier, opts) do
    confidence = Keyword.get(opts, :confidence_override, 0.73)

    %{
      agent_id: "web_crawler_specialist",
      artifact_type: :osint_data,
      confidence: confidence,
      data: %{
        identifier: identifier,
        crawled_urls: 127,
        pages_analyzed: 89,
        mentions: [
          %{
            url: "https://blog.example.com/author/#{identifier}",
            context: "Blog author profile",
            relevance: 0.95
          },
          %{
            url: "https://news.example.com/article/123",
            context: "Mentioned in article",
            relevance: 0.68
          }
        ],
        extracted_emails: ["#{identifier}@example.com"],
        extracted_phone_numbers: ["+420 123 456 789"],
        technologies_detected: ["WordPress", "CloudFlare", "Google Analytics"]
      },
      source: "mock_web_crawler",
      metadata: %{
        mock: true,
        crawl_depth: 3,
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  @spec generate_generic_response(agent_id(), target_identifier(), keyword()) :: ir_result_data()
  defp generate_generic_response(agent_id, identifier, opts) do
    confidence = Keyword.get(opts, :confidence_override, 0.50)

    %{
      agent_id: to_string(agent_id),
      artifact_type: :metadata,
      confidence: confidence,
      data: %{
        identifier: identifier,
        status: "completed",
        message: "Generic mock response for #{agent_id}"
      },
      source: "mock_generic",
      metadata: %{
        mock: true,
        agent_type: "unknown",
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  ## Helper Functions

  @spec get_delay(agent_id()) :: integer()
  defp get_delay(agent_id)
       when agent_id in [
              :email_intelligence_specialist,
              :osint_engines_specialist,
              :czech_business_intelligence_specialist,
              :google_hacking_specialist,
              :web_crawler_specialist
            ] do
    @osint_delay
  end

  defp get_delay(agent_id)
       when agent_id in [
              :risk_intelligence_commander,
              :identity_intelligence_commander,
              :pattern_analysis_specialist
            ] do
    @analysis_delay
  end

  defp get_delay(_), do: @default_delay

  @spec extract_domain(String.t()) :: String.t()
  defp extract_domain(email) do
    case String.split(email, "@") do
      [_user, domain] -> domain
      # REAL:DOCTEST_OK - documentation/test example
      _ -> "example.com"
    end
  end

  @spec determine_mock_risk_level(target_identifier()) :: String.t()
  defp determine_mock_risk_level(identifier) do
    # Simple heuristic for demo purposes
    cond do
      String.contains?(identifier, "admin") or String.contains?(identifier, "root") -> "high"
      String.contains?(identifier, "test") or String.contains?(identifier, "demo") -> "low"
      true -> "medium"
    end
  end

  @spec risk_level_to_score(String.t()) :: float()
  defp risk_level_to_score("low"), do: 0.25
  defp risk_level_to_score("medium"), do: 0.55
  defp risk_level_to_score("high"), do: 0.85
  defp risk_level_to_score("critical"), do: 0.95
  defp risk_level_to_score(_), do: 0.50
end
