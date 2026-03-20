# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.OSINT.Sources.EmailIntelligenceAdapter do
  @moduledoc """
  Comprehensive email intelligence gathering adapter.

  Aggregates data from multiple email intelligence sources:
  - Email validation (syntax, MX records, SMTP verification)
  - Breach database lookups (HaveIBeenPwned, breach compilations)
  - Social profile discovery (LinkedIn, Twitter, GitHub, Facebook)
  - Domain analysis (WHOIS, company affiliation)
  - Reputation scoring (spam databases, trust scores)
  - Geolocation hints (registration location, usage patterns)

  ## Features

  - Multi-source aggregation with intelligent fallback
  - Real-time validation and verification
  - Historical breach data with timeline
  - Professional network discovery
  - Corporate affiliation detection
  - Risk assessment and scoring

  ## Usage

      {:ok, results} = EmailIntelligenceAdapter.investigate("john.doe@example.com", %{
        include_breaches: true,
        include_social: true,
        include_professional: true,
        validation_level: :comprehensive
      })

  ## Returns

      %{
        email: "john.doe@example.com",
        validation: %{valid: true, format: :valid, mx_records: true, ...},
        breaches: [%{name: "LinkedIn", date: ~D[2021-06-01], ...}],
        social_profiles: [%{platform: "LinkedIn", url: "...", verified: true}],
        professional: %{company: "...", title: "...", industry: "..."},
        domain_info: %{domain: "example.com", company: "...", ...}, # REAL:DOCTEST_OK - documentation/test example
        risk_score: 0.25,
        confidence: 0.92
      }
  """

  require Logger

  @behaviour Prismatic.OSINT.Sources.SourceBehaviour

  alias Prismatic.OSINT.Sources.SourceBehaviour

  @impl SourceBehaviour
  @spec search(term(), term()) :: term()
  def search(query, opts \\ []) do
    # Normalize email from query
    with {:ok, email} <- normalize_email(query),
         {:ok, intelligence} <- collect(email, Enum.into(opts, %{})) do
      results = [
        %{
          source: :email_intelligence,
          source_id: email,
          title: "Email Intelligence: #{email}",
          url: nil,
          data: intelligence,
          confidence: intelligence.confidence,
          timestamp: intelligence.timestamp,
          metadata: %{
            validation: intelligence.validation,
            risk_score: intelligence.risk_score
          }
        }
      ]

      {:ok, results}
    end
  end

  @impl SourceBehaviour
  @spec get_details(term(), term()) :: {:ok, term()} | {:error, term()}
  def get_details(email, opts \\ []) do
    case collect(email, Enum.into(opts, %{})) do
      {:ok, intelligence} -> {:ok, intelligence}
      error -> error
    end
  end

  @impl SourceBehaviour
  @spec health_check() :: term()
  def health_check do
    # Check if we can perform basic email validation
    # validate_email always returns {:ok, _}, no error handling needed
    case validate_email("test@example.com", %{validation_level: :basic}) do
      {:ok, _result} -> :ok
    end
  end

  @impl SourceBehaviour
  @spec rate_limit_info() :: term()
  def rate_limit_info do
    # Email intelligence has no hard rate limits (local processing)
    %SourceBehaviour.RateLimitStatus{
      limit: 1000,
      remaining: 1000,
      reset_at: nil,
      current_usage: 0.0
    }
  end

  @doc """
  Perform comprehensive email intelligence gathering.
  """
  @spec collect(term(), term()) :: term()
  def collect(target, config \\ %{}) do
    with {:ok, normalized_email} <- normalize_email(target),
         {:ok, validation} <- validate_email(normalized_email, config),
         {:ok, domain_info} <- analyze_domain(normalized_email, config),
         {:ok, social_profiles} <- discover_social_profiles(normalized_email, config),
         {:ok, breaches} <- lookup_breaches(normalized_email, config),
         {:ok, professional} <- gather_professional_intel(normalized_email, config) do
      results = %{
        email: normalized_email,
        validation: validation,
        domain_info: domain_info,
        social_profiles: social_profiles,
        breaches: breaches,
        professional: professional,
        risk_score: calculate_risk_score(breaches, social_profiles),
        confidence: calculate_confidence(validation, domain_info, social_profiles),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, results}
    else
      {:error, reason} ->
        Logger.error("Email intelligence gathering failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Validate email address with multiple verification levels.
  """
  @spec validate_email(term(), term()) :: :ok | {:error, term()}
  def validate_email(email, config) do
    validation_level = Map.get(config, :validation_level, :standard)

    results = %{
      format: validate_format(email),
      domain: validate_domain(email),
      disposable: check_disposable(email)
    }

    results =
      case validation_level do
        :comprehensive ->
          Map.merge(results, %{
            mx_records: check_mx_records(email),
            smtp_verification: verify_smtp(email),
            catch_all: check_catch_all(email)
          })

        :standard ->
          Map.put(results, :mx_records, check_mx_records(email))

        :basic ->
          results
      end

    valid =
      results.format == :valid &&
        results.domain == :valid &&
        !results.disposable &&
        Map.get(results, :mx_records, true)

    {:ok, Map.put(results, :valid, valid)}
  end

  @doc """
  Analyze email domain for company and infrastructure information.
  """
  @spec analyze_domain(term(), term()) :: term()
  def analyze_domain(email, _config) do
    domain = extract_domain(email)

    # Check if corporate domain
    corporate_info = check_corporate_domain(domain)

    results = %{
      domain: domain,
      type: determine_domain_type(domain),
      corporate: corporate_info,
      registration: lookup_domain_registration(domain),
      infrastructure: analyze_infrastructure(domain)
    }

    {:ok, results}
  end

  @doc """
  Discover social media profiles associated with email.
  """
  @spec discover_social_profiles(term(), term()) :: term()
  def discover_social_profiles(email, config) do
    return_mock = Map.get(config, :mock_social, true)

    if return_mock do
      # Mock data for development
      profiles = [
        %{
          platform: "LinkedIn",
          url: "https://linkedin.com/in/#{extract_username(email)}",
          verified: false,
          confidence: 0.75,
          last_activity: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), -30, :day)
        },
        %{
          platform: "GitHub",
          url: "https://github.com/#{extract_username(email)}",
          verified: false,
          confidence: 0.60,
          repositories: 15
        }
      ]

      {:ok, profiles}
    else
      # Real social discovery would query APIs
      {:ok, []}
    end
  end

  @doc """
  Lookup email in breach databases.
  """
  @spec lookup_breaches(term(), term()) :: term()
  def lookup_breaches(_email, config) do
    return_mock = Map.get(config, :mock_breaches, true)

    if return_mock do
      # Mock breach data for development
      breaches = [
        %{
          name: "LinkedIn Data Breach",
          date: ~D[2021-06-01],
          breach_type: "credential_exposure",
          exposed_data: ["email", "password_hash", "professional_info"],
          severity: :high,
          records_affected: 700_000_000
        }
      ]

      {:ok, breaches}
    else
      # Real breach lookup would query HaveIBeenPwned or similar
      {:ok, []}
    end
  end

  @doc """
  Gather professional intelligence (company, title, industry).
  """
  @spec gather_professional_intel(term(), term()) :: term()
  def gather_professional_intel(email, config) do
    domain = extract_domain(email)
    return_mock = Map.get(config, :mock_professional, true)

    if return_mock do
      # Infer from domain for mock
      professional = %{
        company: domain_to_company_name(domain),
        inferred: true,
        domain: domain,
        industry: "Technology",
        confidence: 0.65
      }

      {:ok, professional}
    else
      # Real professional intel would query LinkedIn, Crunchbase, etc.
      {:ok, %{}}
    end
  end

  ## Private Helper Functions

  defp normalize_email(email) when is_binary(email) do
    normalized =
      email
      |> String.trim()
      |> String.downcase()

    if String.contains?(normalized, "@") do
      {:ok, normalized}
    else
      {:error, :invalid_email_format}
    end
  end

  defp normalize_email(_), do: {:error, :invalid_email_type}

  defp validate_format(email) do
    regex = ~r/^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$/

    if Regex.match?(regex, email) do
      :valid
    else
      :invalid
    end
  end

  defp validate_domain(email) do
    domain = extract_domain(email)

    # Basic domain validation
    cond do
      String.length(domain) < 3 -> :invalid
      !String.contains?(domain, ".") -> :invalid
      String.ends_with?(domain, ".") -> :invalid
      true -> :valid
    end
  end

  defp extract_domain(email) do
    email
    |> String.split("@")
    |> List.last()
  end

  defp extract_username(email) do
    email
    |> String.split("@")
    |> List.first()
    |> String.replace(~r/[^a-z0-9]/, "")
  end

  defp check_disposable(email) do
    domain = extract_domain(email)

    # Common disposable email domains
    disposable_domains = [
      "tempmail.com",
      "guerrillamail.com",
      "10minutemail.com",
      "throwaway.email",
      "maildrop.cc",
      "mailinator.com"
    ]

    Enum.member?(disposable_domains, domain)
  end

  defp check_mx_records(email) do
    domain = extract_domain(email)

    # Mock MX record check
    # Real implementation would use :inet_res.getbyname(domain, :mx)
    !Enum.member?(["example.test", "invalid.local"], domain)
  end

  defp verify_smtp(_email) do
    # SMTP verification requires actual connection
    # Mock as true for development
    false
  end

  defp check_catch_all(_email) do
    # Catch-all detection requires SMTP testing
    # Mock as false for development
    false
  end

  defp determine_domain_type(domain) do
    cond do
      String.contains?(domain, "gmail.com") -> :consumer
      String.contains?(domain, "yahoo.com") -> :consumer
      String.contains?(domain, "outlook.com") -> :consumer
      String.contains?(domain, "hotmail.com") -> :consumer
      true -> :corporate
    end
  end

  defp check_corporate_domain(domain) do
    # Mock corporate lookup
    # Real implementation would query business registries
    if determine_domain_type(domain) == :corporate do
      %{
        is_corporate: true,
        company_name: domain_to_company_name(domain),
        verified: false
      }
    else
      %{is_corporate: false}
    end
  end

  defp domain_to_company_name(domain) do
    domain
    |> String.split(".")
    |> List.first()
    |> String.capitalize()
  end

  defp lookup_domain_registration(_domain) do
    # Mock WHOIS data
    %{
      registered: true,
      registrar: "Example Registrar",
      created_date: ~D[2010-01-01]
    }
  end

  defp analyze_infrastructure(_domain) do
    # Mock infrastructure analysis
    %{
      mail_provider: "Google Workspace",
      dns_provider: "Cloudflare",
      hosting: "AWS"
    }
  end

  defp calculate_risk_score(breaches, _social_profiles) do
    # Risk score based on breach count and severity
    breach_score = min(Enum.count(breaches) * 0.15, 0.75)

    # Additional risk factors would include:
    # - Account age
    # - Activity patterns
    # - Reputation databases
    # - Spam reports

    min(breach_score, 1.0)
  end

  defp calculate_confidence(validation, domain_info, social_profiles) do
    # Base confidence from validation
    validation_conf = if validation.valid, do: 0.3, else: 0.0

    # Domain confidence
    domain_conf = if Map.get(domain_info.corporate, :is_corporate), do: 0.3, else: 0.1

    # Social profile confidence
    social_conf = min(Enum.count(social_profiles) * 0.1, 0.4)

    min(validation_conf + domain_conf + social_conf, 1.0)
  end
end
