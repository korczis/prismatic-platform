# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticOsintSources.Adapters.Global.Hunter do
  @moduledoc """
  Hunter.io OSINT provider for email intelligence and verification.

  Hunter.io provides email discovery and verification capabilities:
  - Domain email search
  - Email finder (name + domain)
  - Email verification
  - Company data
  - Email pattern detection

  ## Configuration

      config :prismatic_osint_sources, :hunter,
        api_key: System.get_env("HUNTER_API_KEY"),
        base_url: "https://api.hunter.io/v2",
        timeout: 30_000

  ## API Endpoints Used

  - `/domain-search` - Find emails by domain
  - `/email-finder` - Find email by name + domain
  - `/email-verifier` - Verify email address
  - `/email-count` - Count emails for domain

  ## Rate Limits

  - Free: 25 searches/month, 50 verifications/month
  - Starter: 500 searches/month
  - Growth: 10,000 searches/month

  ## Usage

      {:ok, state} = Hunter.init(api_key: "***REMOVED***")
      {:ok, findings} = Hunter.run("example.com", state) # REAL:DOCTEST_OK - documentation/test example
      {:ok, findings} = Hunter.run(%{domain: "example.com"}, state) # REAL:DOCTEST_OK - documentation/test example
      {:ok, findings} = Hunter.run(%{email: "john@example.com"}, state)
      {:ok, findings} = Hunter.run(%{name: "John Doe", domain: "example.com"}, state) # REAL:DOCTEST_OK - documentation/test example

  ## AIAD Compliance

  - NMND Doctrine: Complete implementation, no stubs
  - Quality: Zero warnings, comprehensive error handling
  - Testing: Full test coverage required
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-hunter",
    name: "Hunter.io",
    description: "Email intelligence and verification for domain email discovery",
    category: :global,
    api_style: :provider,
    input_fields: [
      # REAL:DOCTEST_OK - documentation/test example
      %{name: :query, type: :domain, label: "Domain", placeholder: "example.com", required: true}
    ],
    requires_auth: true,
    auth_env_var: "HUNTER_API_KEY",
    tags: ["global", "email", "hunter", "verification", "domain"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @base_url "https://api.hunter.io/v2"
  @default_timeout 30_000
  @source_name "hunter"

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: pos_integer()
        }

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || get_config(:api_key)

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      state = %{
        api_key: api_key,
        base_url: Keyword.get(opts, :base_url, @base_url),
        timeout: Keyword.get(opts, :timeout, @default_timeout)
      }

      {:ok, state}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit(@source_name) do
        case determine_query_type(subject) do
          {:domain, domain} -> search_domain(domain, state)
          {:email, email} -> verify_email(email, state)
          {:find, name, domain} -> find_email(name, domain, state)
          {:error, reason} -> {:error, reason}
        end
      end

    emit_telemetry(result, start_time)
    result
  end

  @impl true
  @spec name() :: atom()
  def name, do: :hunter

  # Private Functions

  @spec determine_query_type(String.t() | map()) ::
          {:domain, String.t()}
          | {:email, String.t()}
          | {:find, String.t(), String.t()}
          | {:error, term()}
  defp determine_query_type(subject) when is_binary(subject) do
    cond do
      valid_email?(subject) -> {:email, subject}
      valid_domain?(subject) -> {:domain, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp determine_query_type(%{domain: domain}) when is_binary(domain), do: {:domain, domain}
  defp determine_query_type(%{email: email}) when is_binary(email), do: {:email, email}

  defp determine_query_type(%{name: name, domain: domain})
       when is_binary(name) and is_binary(domain) do
    {:find, name, domain}
  end

  defp determine_query_type(%{first_name: first, last_name: last, domain: domain})
       when is_binary(first) and is_binary(last) and is_binary(domain) do
    {:find, "#{first} #{last}", domain}
  end

  defp determine_query_type(_), do: {:error, :invalid_subject}

  @spec search_domain(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp search_domain(domain, state) do
    url = "#{state.base_url}/domain-search?domain=#{URI.encode(domain)}&api_key=#{state.api_key}"

    case make_request(url, state) do
      {:ok, %{"data" => data}} ->
        findings = parse_domain_search(data, domain)
        {:ok, findings}

      {:ok, %{"errors" => errors}} ->
        {:error, {:api_error, errors}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec verify_email(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp verify_email(email, state) do
    url = "#{state.base_url}/email-verifier?email=#{URI.encode(email)}&api_key=#{state.api_key}"

    case make_request(url, state) do
      {:ok, %{"data" => data}} ->
        findings = [parse_email_verification(data, email)]
        {:ok, findings}

      {:ok, %{"errors" => errors}} ->
        {:error, {:api_error, errors}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec find_email(String.t(), String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp find_email(name, domain, state) do
    [first_name | rest] = String.split(name, " ", parts: 2)
    last_name = if Enum.empty?(rest), do: "", else: hd(rest)

    params = [
      "domain=#{URI.encode(domain)}",
      "first_name=#{URI.encode(first_name)}",
      "last_name=#{URI.encode(last_name)}",
      "api_key=#{state.api_key}"
    ]

    url = "#{state.base_url}/email-finder?#{Enum.join(params, "&")}"

    case make_request(url, state) do
      {:ok, %{"data" => data}} ->
        findings = [parse_email_finder(data, name, domain)]
        {:ok, findings}

      {:ok, %{"errors" => errors}} ->
        {:error, {:api_error, errors}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec parse_domain_search(map(), String.t()) :: [Finding.t()]
  defp parse_domain_search(data, domain) do
    emails = Map.get(data, "emails", [])
    organization = Map.get(data, "organization")
    pattern = Map.get(data, "pattern")
    disposable = Map.get(data, "disposable", false)
    webmail = Map.get(data, "webmail", false)

    # Organization finding
    org_finding =
      if organization do
        Finding.new(
          title: "Hunter.io Domain Profile: #{domain}",
          snippet: build_domain_snippet(data, domain),
          category: :identity,
          risk_level: assess_domain_risk(data),
          confidence: 0.90,
          source_type: :registry,
          source_ref: "https://hunter.io/companies/#{domain}",
          metadata: %{
            provider: "hunter",
            domain: domain,
            organization: organization,
            email_pattern: pattern,
            total_emails: length(emails),
            disposable: disposable,
            webmail: webmail,
            country: Map.get(data, "country"),
            state: Map.get(data, "state"),
            city: Map.get(data, "city"),
            twitter: Map.get(data, "twitter"),
            linkedin: Map.get(data, "linkedin"),
            facebook: Map.get(data, "facebook")
          }
        )
      else
        Finding.new(
          title: "Hunter.io Domain Analysis: #{domain}",
          snippet: "Found #{length(emails)} email addresses for #{domain}",
          category: :identity,
          risk_level: :low,
          confidence: 0.85,
          source_type: :registry,
          source_ref: "https://hunter.io/search/#{domain}",
          metadata: %{
            provider: "hunter",
            domain: domain,
            email_pattern: pattern,
            total_emails: length(emails),
            disposable: disposable,
            webmail: webmail
          }
        )
      end

    # Email findings
    email_findings =
      emails
      |> Enum.take(15)
      |> Enum.map(fn email_data ->
        email = Map.get(email_data, "value", "unknown")
        confidence = Map.get(email_data, "confidence", 0)
        sources = Map.get(email_data, "sources", [])

        Finding.new(
          title: "Email Found: #{mask_email(email)}",
          snippet: build_email_snippet(email_data),
          category: :identity,
          risk_level: assess_email_risk(email_data),
          confidence: confidence / 100,
          source_type: :registry,
          source_ref: "https://hunter.io/verify/#{email}",
          metadata: %{
            provider: "hunter",
            email: email,
            type: Map.get(email_data, "type"),
            confidence: confidence,
            first_name: Map.get(email_data, "first_name"),
            last_name: Map.get(email_data, "last_name"),
            position: Map.get(email_data, "position"),
            seniority: Map.get(email_data, "seniority"),
            department: Map.get(email_data, "department"),
            linkedin: Map.get(email_data, "linkedin"),
            twitter: Map.get(email_data, "twitter"),
            phone_number: Map.get(email_data, "phone_number"),
            sources_count: length(sources),
            verification_status: Map.get(email_data, "verification", %{}) |> Map.get("status")
          }
        )
      end)

    [org_finding | email_findings]
  end

  @spec parse_email_verification(map(), String.t()) :: Finding.t()
  defp parse_email_verification(data, email) do
    status = Map.get(data, "status")
    result = Map.get(data, "result")
    score = Map.get(data, "score", 0)
    disposable = Map.get(data, "disposable", false)
    webmail = Map.get(data, "webmail", false)
    mx_records = Map.get(data, "mx_records", false)
    smtp_server = Map.get(data, "smtp_server", false)
    smtp_check = Map.get(data, "smtp_check", false)
    accept_all = Map.get(data, "accept_all", false)
    block = Map.get(data, "block", false)

    Finding.new(
      title: "Email Verification: #{mask_email(email)}",
      snippet: build_verification_snippet(data),
      category: :identity,
      risk_level: assess_verification_risk(data),
      confidence: score / 100,
      source_type: :registry,
      source_ref: "https://hunter.io/email-verifier",
      metadata: %{
        provider: "hunter",
        email: email,
        status: status,
        result: result,
        score: score,
        disposable: disposable,
        webmail: webmail,
        mx_records: mx_records,
        smtp_server: smtp_server,
        smtp_check: smtp_check,
        accept_all: accept_all,
        blocked: block,
        regexp: Map.get(data, "regexp"),
        gibberish: Map.get(data, "gibberish"),
        sources: Map.get(data, "sources", 0)
      }
    )
  end

  @spec parse_email_finder(map(), String.t(), String.t()) :: Finding.t()
  defp parse_email_finder(data, name, domain) do
    email = Map.get(data, "email")
    confidence = Map.get(data, "score", 0)
    sources = Map.get(data, "sources", [])

    if email do
      Finding.new(
        title: "Email Found for #{name}",
        snippet: "Found email #{mask_email(email)} with #{confidence}% confidence",
        category: :identity,
        risk_level: :low,
        confidence: confidence / 100,
        source_type: :registry,
        source_ref: "https://hunter.io/email-finder",
        metadata: %{
          provider: "hunter",
          email: email,
          name: name,
          domain: domain,
          confidence: confidence,
          first_name: Map.get(data, "first_name"),
          last_name: Map.get(data, "last_name"),
          position: Map.get(data, "position"),
          linkedin: Map.get(data, "linkedin"),
          twitter: Map.get(data, "twitter"),
          sources_count: length(sources),
          accept_all: Map.get(data, "accept_all"),
          webmail: Map.get(data, "webmail"),
          pattern: Map.get(data, "pattern"),
          verification: Map.get(data, "verification", %{}) |> Map.get("status")
        }
      )
    else
      Finding.new(
        title: "No Email Found for #{name}",
        snippet: "Could not find email for #{name} at #{domain}",
        category: :identity,
        risk_level: :low,
        confidence: 0.99,
        source_type: :registry,
        source_ref: "https://hunter.io/email-finder",
        metadata: %{
          provider: "hunter",
          name: name,
          domain: domain,
          status: "not_found"
        }
      )
    end
  end

  @spec build_domain_snippet(map(), String.t()) :: String.t()
  defp build_domain_snippet(data, domain) do
    org = Map.get(data, "organization", domain)
    pattern = Map.get(data, "pattern", "unknown")
    emails_count = length(Map.get(data, "emails", []))

    "#{org} | Pattern: #{pattern} | #{emails_count} emails found"
  end

  @spec build_email_snippet(map()) :: String.t()
  defp build_email_snippet(email_data) do
    first_name = Map.get(email_data, "first_name", "")
    last_name = Map.get(email_data, "last_name", "")
    position = Map.get(email_data, "position", "")
    confidence = Map.get(email_data, "confidence", 0)

    name_part = String.trim("#{first_name} #{last_name}")

    parts =
      [
        if(name_part != "", do: name_part, else: nil),
        if(position != "", do: position, else: nil),
        "#{confidence}% confidence"
      ]
      |> Enum.reject(&is_nil/1)

    Enum.join(parts, " | ")
  end

  @spec build_verification_snippet(map()) :: String.t()
  defp build_verification_snippet(data) do
    status = Map.get(data, "status", "unknown")
    result = Map.get(data, "result", "unknown")
    score = Map.get(data, "score", 0)

    status_emoji =
      case result do
        "deliverable" -> "✓"
        "undeliverable" -> "✗"
        "risky" -> "⚠"
        "unknown" -> "?"
        _ -> "•"
      end

    "#{status_emoji} #{String.capitalize(result)} (#{status}) | Score: #{score}%"
  end

  @spec assess_domain_risk(map()) :: :low | :medium | :high | :critical
  defp assess_domain_risk(data) do
    disposable = Map.get(data, "disposable", false)
    webmail = Map.get(data, "webmail", false)

    cond do
      disposable -> :high
      webmail -> :medium
      true -> :low
    end
  end

  @spec assess_email_risk(map()) :: :low | :medium | :high | :critical
  defp assess_email_risk(email_data) do
    confidence = Map.get(email_data, "confidence", 0)
    verification = Map.get(email_data, "verification", %{})
    status = Map.get(verification, "status")

    cond do
      status == "invalid" -> :high
      status == "unknown" and confidence < 50 -> :medium
      confidence < 30 -> :medium
      true -> :low
    end
  end

  @spec assess_verification_risk(map()) :: :low | :medium | :high | :critical
  defp assess_verification_risk(data) do
    result = Map.get(data, "result")
    disposable = Map.get(data, "disposable", false)
    gibberish = Map.get(data, "gibberish", false)
    block = Map.get(data, "block", false)

    cond do
      result == "undeliverable" -> :high
      block -> :high
      disposable -> :high
      gibberish -> :medium
      result == "risky" -> :medium
      result == "unknown" -> :medium
      true -> :low
    end
  end

  @spec mask_email(String.t()) :: String.t()
  defp mask_email(email) do
    case String.split(email, "@") do
      [local, domain] ->
        masked_local =
          if String.length(local) > 2 do
            String.first(local) <> "***" <> String.last(local)
          else
            "***"
          end

        "#{masked_local}@#{domain}"

      _ ->
        "***"
    end
  end

  @spec valid_email?(String.t()) :: boolean()
  defp valid_email?(string) do
    String.match?(string, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
  end

  @spec make_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp make_request(url, state) do
    with_circuit_breaker(
      fn ->
        headers = [
          {"Accept", "application/json"},
          {"User-Agent", "Prismatic-OSINT/1.0"}
        ]

        case Req.get(url, headers: headers, receive_timeout: state.timeout) do
          {:ok, %{status: 200, body: body}} when is_map(body) ->
            {:ok, body}

          {:ok, %{status: 200, body: body}} when is_binary(body) ->
            case Jason.decode(body) do
              {:ok, decoded} -> {:ok, decoded}
              {:error, _} -> {:error, :invalid_json}
            end

          {:ok, %{status: 401}} ->
            {:error, :invalid_credentials}

          {:ok, %{status: 403}} ->
            {:error, :forbidden}

          {:ok, %{status: 404}} ->
            {:error, :not_found}

          {:ok, %{status: 429}} ->
            {:error, :rate_limited}

          {:ok, %{status: status, body: body}} ->
            {:error, {:api_error, status, inspect(body)}}

          {:error, %Req.TransportError{reason: :timeout}} ->
            {:error, :timeout}

          {:error, reason} ->
            {:error, {:request_failed, reason}}
        end
      end,
      fallback: fn -> {:error, :circuit_open} end
    )
  end

  @spec get_config(atom()) :: term()
  defp get_config(key) do
    Application.get_env(:prismatic_osint_sources, :hunter, [])
    |> Keyword.get(key)
  end

  @spec emit_telemetry({:ok, [Finding.t()]} | {:error, term()}, integer()) :: :ok
  defp emit_telemetry(result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      Map.merge(metadata, %{provider: :hunter, result: status})
    )

    :ok
  end
end
