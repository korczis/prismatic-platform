defmodule Prismatic.E2ECase.MockAgentServer do
  @moduledoc """
  Mock agent server for E2E testing.

  Provides deterministic, consistent responses for agent calls to ensure
  reproducible E2E tests without external dependencies.

  ## Supported Agent Types

  ### OSINT Agents
  - `:email` - Email intelligence (breaches, reputation, verification)
  - `:business` - Czech business registry (IČO lookup, company data)
  - `:social` - Social media and web presence (profiles, search results)

  ### IR/Reasoning Agents
  - `:risk` - Risk assessment and scoring
  - `:identity` - Identity verification and correlation

  ## Usage

      # Get mock OSINT data
      email_data = MockAgentServer.osint_data(:email, "test@example.com")
      business_data = MockAgentServer.osint_data(:business, "12345678")

      # Get mock analysis data
      risk_analysis = MockAgentServer.analyze_risk(osint_results)
      identity_analysis = MockAgentServer.analyze_identity(osint_results)

  ## Mock Data Characteristics

  - **Deterministic**: Same input always produces same output
  - **Realistic**: Mock data resembles real agent responses
  - **Parameterized**: Uses provided identifiers for context
  - **Consistent**: Confidence scores and structure match production
  """

  @doc """
  Returns mock OSINT data for the specified agent type and identifier.

  ## Examples

      iex> osint_data(:email, "test@example.com")
      %{
        confidence: 0.87,
        data: %{email: "test@example.com", breaches: [...]},
        source: "haveibeenpwned"
      }

      iex> osint_data(:business, "12345678")
      %{
        confidence: 0.92,
        data: %{ico: "12345678", name: "Test Company s.r.o.", ...},
        source: "ares-api"
      }
  """
  def osint_data(agent_type, identifier) do
    case agent_type do
      :email -> osint_email(identifier)
      :business -> osint_business(identifier)
      :social -> osint_social(identifier)
      _ -> osint_generic(identifier)
    end
  end

  @doc """
  Returns mock email intelligence data.

  ## Fields
  - `email` - Target email address
  - `breaches` - List of data breach records
  - `reputation_score` - Email reputation (0.0 - 1.0)
  - `verified` - Email verification status
  - `sources` - List of OSINT sources used

  ## Example

      osint_email("jan.hladik@example.com")
  """
  def osint_email(email_address) do
    %{
      confidence: 0.87,
      data: %{
        email: email_address,
        sources: ["haveibeenpwned", "hunter.io", "emailrep.io"],
        breaches: [
          %{
            name: "LinkedIn 2021",
            severity: "high",
            date: "2021-06-01",
            records: 700_000_000,
            compromised_data: ["emails", "passwords", "phone_numbers"]
          },
          %{
            name: "Adobe 2013",
            severity: "medium",
            date: "2013-10-01",
            records: 153_000_000,
            compromised_data: ["emails", "encrypted_passwords"]
          }
        ],
        reputation: %{
          score: 0.65,
          status: "medium",
          flags: ["found_in_breaches", "public_exposure"],
          last_seen: "2024-11-10"
        },
        verification: %{
          verified: true,
          mx_records: true,
          smtp_check: true,
          disposable: false
        },
        domain_info: %{
          domain: email_address |> String.split("@") |> List.last(),
          registrar: "Example Registrar",
          creation_date: "2015-01-01",
          country: "CZ"
        }
      },
      source: "haveibeenpwned"
    }
  end

  @doc """
  Returns mock Czech business registry data (IČO lookup).

  ## Fields
  - `ico` - Czech company identification number
  - `name` - Company legal name
  - `status` - Registration status
  - `legal_form` - Legal entity type
  - `registered` - Registration date
  - `address` - Registered address
  - `court_cases` - List of court cases
  - `insolvency_records` - Insolvency records

  ## Example

      osint_business("12345678")
  """
  def osint_business(ico) do
    %{
      confidence: 0.92,
      data: %{
        ico: ico,
        name: "Example s.r.o.",
        legal_form: "Společnost s ručením omezeným",
        status: :active,
        registered: "2015-03-15",
        address: %{
          street: "Václavské náměstí 1",
          city: "Praha 1",
          zip: "110 00",
          country: "CZ"
        },
        shareholders: [
          %{name: "Jan Novák", share: 60, type: :individual},
          %{name: "Petr Dvořák", share: 40, type: :individual}
        ],
        court_cases: [],
        insolvency_records: [],
        financial_info: %{
          capital: 200_000,
          currency: "CZK",
          last_filing: "2024-03-31"
        },
        activity: %{
          nace: "62.01",
          description: "Počítačové programování"
        }
      },
      source: "ares-api"
    }
  end

  @doc """
  Returns mock social media and web presence data.

  ## Fields
  - `search_results` - Search engine results
  - `social_profiles` - Social media profiles found
  - `web_presence` - Overall web presence assessment

  ## Example

      osint_social("test@example.com")
  """
  def osint_social(identifier) do
    name = extract_name_from_identifier(identifier)

    %{
      confidence: 0.78,
      data: %{
        identifier: identifier,
        search_results: [
          %{
            engine: "google",
            title: "#{name} - LinkedIn Profile",
            url:
              "https://linkedin.com/in/#{name |> String.downcase() |> String.replace(" ", "-")}",
            snippet: "Professional profile for #{name}"
          },
          %{
            engine: "bing",
            title: "#{name} Publications",
            url:
              "https://scholar.google.com/citations?user=#{:crypto.strong_rand_bytes(8) |> Base.encode16()}",
            snippet: "Academic publications and research"
          },
          %{
            engine: "duckduckgo",
            title: "#{name} - GitHub",
            url: "https://github.com/#{name |> String.downcase() |> String.replace(" ", "-")}",
            snippet: "Open source contributions and projects"
          }
        ],
        social_profiles: [
          %{
            platform: "linkedin",
            url:
              "https://linkedin.com/in/#{name |> String.downcase() |> String.replace(" ", "-")}",
            verified: true,
            follower_count: 500,
            activity_level: "medium"
          },
          %{
            platform: "github",
            url: "https://github.com/#{name |> String.downcase() |> String.replace(" ", "-")}",
            verified: true,
            repos_count: 42,
            activity_level: "high"
          },
          %{
            platform: "twitter",
            url: "https://twitter.com/#{name |> String.downcase() |> String.replace(" ", "")}",
            verified: false,
            follower_count: 150,
            activity_level: "low"
          }
        ],
        web_presence: %{
          overall_score: 0.72,
          professional_presence: true,
          academic_presence: true,
          social_media_presence: true,
          last_updated: "2024-11-10"
        }
      },
      source: "multi-engine-search"
    }
  end

  @doc """
  Returns generic OSINT data for unsupported agent types.
  """
  def osint_generic(identifier) do
    %{
      confidence: 0.50,
      data: %{
        identifier: identifier,
        type: "generic",
        info: "Generic mock data for testing"
      },
      source: "mock-generic"
    }
  end

  @doc """
  Returns mock risk analysis based on OSINT results.

  ## Fields
  - `risk_level` - Overall risk level (:low, :medium, :high, :critical)
  - `risk_score` - Numerical risk score (0.0 - 1.0)
  - `risk_factors` - List of identified risk factors
  - `mitigation` - Recommended mitigation strategies

  ## Example

      analyze_risk(osint_results)
  """
  def analyze_risk(osint_results) do
    # Calculate risk based on OSINT findings
    has_breaches = has_email_breaches?(osint_results)
    has_business_issues = has_business_issues?(osint_results)

    {risk_level, risk_score, risk_factors} =
      cond do
        has_breaches and has_business_issues ->
          {:high, 0.82,
           [
             "Email found in multiple data breaches",
             "Business registry issues detected",
             "High public exposure"
           ]}

        has_breaches ->
          {:medium, 0.63,
           [
             "Email found in data breaches",
             "Medium public exposure",
             "Reputation concerns"
           ]}

        has_business_issues ->
          {:medium, 0.55,
           [
             "Business registry concerns",
             "Limited verification sources"
           ]}

        true ->
          {:low, 0.15,
           [
             "Clean business record",
             "No breach history",
             "Good reputation"
           ]}
      end

    mitigation =
      case risk_level do
        :high ->
          [
            "Enable multi-factor authentication immediately",
            "Monitor all accounts for suspicious activity",
            "Consider password reset for all services",
            "Review business relationships and contracts"
          ]

        :medium ->
          [
            "Enable multi-factor authentication",
            "Monitor for phishing attempts",
            "Consider password reset"
          ]

        :low ->
          [
            "Maintain standard security practices",
            "Regular monitoring recommended"
          ]

        _ ->
          []
      end

    %{
      confidence: 0.85,
      data: %{
        risk_level: risk_level,
        risk_score: risk_score,
        risk_factors: risk_factors,
        mitigation: mitigation,
        analysis_date: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  @doc """
  Returns mock identity verification analysis.

  ## Fields
  - `identity_verified` - Verification status
  - `verification_sources` - List of sources used
  - `identity_confidence` - Confidence score (0.0 - 1.0)
  - `identity_attributes` - Extracted identity attributes
  - `correlation_score` - Cross-source correlation score

  ## Example

      analyze_identity(osint_results)
  """
  def analyze_identity(osint_results) do
    source_count = length(osint_results)
    verified = source_count >= 2

    verification_sources =
      osint_results
      |> Enum.map(fn result -> result.source || "unknown" end)
      |> Enum.uniq()

    identity_confidence = min(0.50 + source_count * 0.15, 0.95)

    %{
      confidence: 0.90,
      data: %{
        identity_verified: verified,
        verification_sources: verification_sources,
        identity_confidence: identity_confidence,
        identity_attributes: %{
          name: "Test User",
          location: "Czech Republic",
          professional_network: "IT/Software Development",
          online_presence: "active"
        },
        correlation_score: identity_confidence,
        cross_validation: %{
          sources_checked: source_count,
          sources_matching: max(source_count - 1, 0),
          consistency_score: 0.88
        },
        verification_date: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  # ============================================================================
  # Private Helper Functions
  # ============================================================================

  defp has_email_breaches?(osint_results) do
    Enum.any?(osint_results, fn result ->
      case result.data do
        %{breaches: breaches} when is_list(breaches) -> length(breaches) > 0
        _ -> false
      end
    end)
  end

  defp has_business_issues?(osint_results) do
    Enum.any?(osint_results, fn result ->
      case result.data do
        %{court_cases: cases, insolvency_records: records}
        when is_list(cases) and is_list(records) ->
          length(cases) > 0 or length(records) > 0

        _ ->
          false
      end
    end)
  end

  defp extract_name_from_identifier(identifier) do
    cond do
      String.contains?(identifier, "@") ->
        identifier
        |> String.split("@")
        |> List.first()
        |> String.split(".")
        |> Enum.map(&String.capitalize/1)
        |> Enum.join(" ")

      true ->
        "Test User"
    end
  end
end
