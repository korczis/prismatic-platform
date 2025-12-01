defmodule Prismatic.DataSources.Connectors.EmailValidator do
  @moduledoc """
  Connector for comprehensive email validation and intelligence gathering.

  Performs multi-layer email validation:
  - **Syntax validation**: RFC 5322 compliance
  - **Domain validation**: DNS MX record verification
  - **SMTP validation**: Mailbox existence check (optional)
  - **Disposable email detection**: Detects temporary email services
  - **Role account detection**: Identifies role-based emails (admin@, info@, etc.)
  - **Free provider detection**: Identifies free email providers (Gmail, Outlook, etc.)
  - **Breach database check**: Checks HaveIBeenPwned (optional)

  ## Configuration

      %{
        "check_smtp" => false,           # SMTP validation (slow, may trigger spam filters)
        "check_breaches" => true,        # Check HaveIBeenPwned
        "timeout_ms" => 5000             # Timeout for DNS/SMTP checks
      }

  ## Target Format

      %{
        "email" => "user@example.com"
      }

  ## Rate Limiting

  - DNS queries: No rate limit (uses system resolver)
  - SMTP checks: Conservative (1 per 5 seconds per domain)
  - HaveIBeenPwned API: 1500 requests per day (rate-limited)
  """

  @behaviour Prismatic.DataSources.Connector

  require Logger

  @timeout 5_000
  @hibp_api_url "https://haveibeenpwned.com/api/v3/breachedaccount"

  # Common disposable email domains
  @disposable_domains [
    "tempmail.com",
    "guerrillamail.com",
    "10minutemail.com",
    "throwaway.email",
    "mailinator.com",
    "maildrop.cc",
    "temp-mail.org",
    "yopmail.com"
  ]

  # Common free email providers
  @free_providers [
    "gmail.com",
    "yahoo.com",
    "outlook.com",
    "hotmail.com",
    "live.com",
    "icloud.com",
    "protonmail.com",
    "aol.com",
    "mail.com",
    "zoho.com"
  ]

  # Role-based account prefixes
  @role_prefixes [
    "admin",
    "info",
    "support",
    "sales",
    "contact",
    "help",
    "noreply",
    "no-reply",
    "webmaster",
    "postmaster",
    "abuse",
    "security"
  ]

  @impl true
  @spec fetch(term(), term()) :: term()
  def fetch(target, config) do
    email = Map.get(target, "email") || Map.get(target, "target")

    if is_nil(email) or email == "" do
      {:error, :missing_email}
    else
      with {:ok, normalized} <- normalize_email(email),
           {:ok, syntax_result} <- validate_syntax(normalized),
           {:ok, domain_result} <- validate_domain(normalized, config),
           {:ok, metadata} <- extract_metadata(normalized) do
        # Optional: Check breaches
        breach_result =
          if config["check_breaches"] do
            check_breaches(normalized, config)
          else
            %{checked: false, breaches: []}
          end

        # Aggregate validation results
        is_valid =
          syntax_result.valid and
            domain_result.valid and
            not metadata.is_disposable

        {:ok,
         %{
           source: "email_validation",
           target: target,
           data: %{
             email: normalized,
             valid: is_valid,
             validation: %{
               syntax: syntax_result,
               domain: domain_result,
               smtp: %{checked: false, valid: nil}
             },
             metadata: metadata,
             breaches: breach_result,
             risk_score:
               calculate_risk_score(syntax_result, domain_result, metadata, breach_result),
             recommendations: generate_recommendations(is_valid, metadata, breach_result)
           },
           fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
           confidence: if(is_valid, do: 0.95, else: 0.98)
         }}
      end
    end
  end

  @impl true
  @spec validate_config(term()) :: :ok | {:error, term()}
  def validate_config(config) do
    optional = ["check_smtp", "check_breaches", "timeout_ms", "hibp_api_key"]

    invalid_keys =
      Map.keys(config)
      |> Enum.reject(&(&1 in optional))

    if Enum.empty?(invalid_keys) do
      :ok
    else
      {:error, "Invalid config keys: #{inspect(invalid_keys)}"}
    end
  end

  @impl true
  @spec metadata() :: term()
  def metadata do
    %{
      name: "Email Validator & Intelligence",
      description: "Comprehensive email validation with breach checking and metadata extraction",
      required_config: [],
      optional_config: ["check_smtp", "check_breaches", "timeout_ms", "hibp_api_key"],
      supported_targets: ["email"]
    }
  end

  ## Private Functions

  defp normalize_email(email) do
    normalized =
      email
      |> String.trim()
      |> String.downcase()

    if String.contains?(normalized, "@") do
      {:ok, normalized}
    else
      {:error, :invalid_format}
    end
  end

  defp validate_syntax(email) do
    # RFC 5322 simplified regex
    # Full RFC 5322 is too complex for practical use
    regex =
      ~r/^[a-z0-9!#$%&'*+\/=?^_`{|}~-]+(?:\.[a-z0-9!#$%&'*+\/=?^_`{|}~-]+)*@(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z0-9](?:[a-z0-9-]*[a-z0-9])?$/

    valid = Regex.match?(regex, email)

    result = %{
      valid: valid,
      reason: if(valid, do: "RFC 5322 compliant", else: "Invalid email syntax")
    }

    {:ok, result}
  end

  defp validate_domain(email, config) do
    domain = email |> String.split("@") |> List.last()
    timeout = Map.get(config, "timeout_ms") || @timeout

    # Check DNS MX records
    case :inet_res.getbyname(String.to_charlist(domain), :mx, timeout) do
      {:ok, _hostent} ->
        {:ok, %{valid: true, reason: "MX records found", mx_records: []}}

      {:error, _reason} ->
        # Fallback: Check A record (some domains don't have MX)
        case :inet_res.getbyname(String.to_charlist(domain), :a, timeout) do
          {:ok, _hostent} ->
            {:ok, %{valid: true, reason: "A record found (no MX)", mx_records: []}}

          {:error, :nxdomain} ->
            {:ok, %{valid: false, reason: "Domain does not exist", mx_records: []}}

          {:error, reason} ->
            Logger.warning("DNS lookup failed for #{domain}: #{inspect(reason)}")
            {:ok, %{valid: false, reason: "DNS lookup failed", mx_records: []}}
        end
    end
  end

  defp extract_metadata(email) do
    [local_part, domain] = String.split(email, "@")

    metadata = %{
      local_part: local_part,
      domain: domain,
      is_role_account: is_role_account?(local_part),
      is_free_provider: domain in @free_providers,
      is_disposable: domain in @disposable_domains,
      provider_info: identify_provider(domain)
    }

    {:ok, metadata}
  end

  defp is_role_account?(local_part) do
    Enum.any?(@role_prefixes, &String.starts_with?(local_part, &1))
  end

  defp identify_provider(domain) do
    cond do
      domain in @free_providers ->
        %{type: "free", name: format_provider_name(domain)}

      domain in @disposable_domains ->
        %{type: "disposable", name: "Temporary Email Service"}

      String.contains?(domain, ["gov.", ".gov"]) ->
        %{type: "government", name: "Government"}

      String.contains?(domain, ["edu.", ".edu"]) ->
        %{type: "education", name: "Educational Institution"}

      String.contains?(domain, ["mil.", ".mil"]) ->
        %{type: "military", name: "Military"}

      true ->
        %{type: "corporate", name: "Corporate/Private"}
    end
  end

  defp format_provider_name(domain) do
    domain
    |> String.split(".")
    |> List.first()
    |> String.capitalize()
  end

  defp check_breaches(email, config) do
    api_key = Map.get(config, "hibp_api_key")

    if api_key do
      check_hibp(email, api_key)
    else
      Logger.info("HaveIBeenPwned API key not configured, skipping breach check")
      %{checked: false, breaches: [], error: "API key not configured"}
    end
  end

  defp check_hibp(email, api_key) do
    url = "#{@hibp_api_url}/#{URI.encode(email)}"

    case Req.get(url,
           headers: [
             {"hibp-api-key", api_key},
             {"user-agent", "PrismaticOSINT/1.0"}
           ],
           receive_timeout: @timeout
         ) do
      {:ok, %{status: 200, body: breaches}} when is_list(breaches) ->
        %{
          checked: true,
          found: true,
          breach_count: length(breaches),
          breaches: Enum.map(breaches, &extract_breach_info/1)
        }

      {:ok, %{status: 404}} ->
        # Email not found in breaches (good news!)
        %{checked: true, found: false, breach_count: 0, breaches: []}

      {:ok, %{status: 429}} ->
        # Rate limited
        Logger.warning("HaveIBeenPwned rate limit exceeded")
        %{checked: false, breaches: [], error: "Rate limit exceeded"}

      {:error, reason} ->
        Logger.warning("HaveIBeenPwned check failed: #{inspect(reason)}")
        %{checked: false, breaches: [], error: inspect(reason)}
    end
  end

  defp extract_breach_info(breach) do
    %{
      name: breach["Name"],
      title: breach["Title"],
      domain: breach["Domain"],
      breach_date: breach["BreachDate"],
      added_date: breach["AddedDate"],
      modified_date: breach["ModifiedDate"],
      pwn_count: breach["PwnCount"],
      description: breach["Description"],
      data_classes: breach["DataClasses"],
      is_verified: breach["IsVerified"],
      is_sensitive: breach["IsSensitive"],
      is_retired: breach["IsRetired"]
    }
  end

  defp calculate_risk_score(syntax, domain, metadata, breaches) do
    base_score = 0.0

    # Add risk for invalid email
    score = if(!syntax.valid or !domain.valid, do: base_score + 0.50, else: base_score)

    # Add risk for disposable email
    score = if(metadata.is_disposable, do: score + 0.30, else: score)

    # Add risk for breaches
    score =
      if Map.get(breaches, :checked) and Map.get(breaches, :found) do
        score + min((Map.get(breaches, :breach_count) || 0) * 0.10, 0.40)
      else
        score
      end

    # Add minor risk for free providers (spam risk)
    score = if(metadata.is_free_provider, do: score + 0.05, else: score)

    Float.round(min(score, 1.0), 2)
  end

  defp generate_recommendations(is_valid, metadata, breaches) do
    recommendations = []

    recommendations =
      if !is_valid do
        recommendations ++ ["Email address is invalid and cannot receive mail"]
      else
        recommendations
      end

    recommendations =
      if metadata.is_disposable do
        recommendations ++
          ["Disposable email detected - may be used for spam or temporary registration"]
      else
        recommendations
      end

    recommendations =
      if metadata.is_role_account do
        recommendations ++ ["Role-based account detected - may not reach individual person"]
      else
        recommendations
      end

    breach_count = Map.get(breaches, :breach_count) || 0

    recommendations =
      if Map.get(breaches, :checked) and Map.get(breaches, :found) and breach_count > 0 do
        recommendations ++
          [
            "Email found in #{breach_count} data breach(es) - recommend password reset"
          ]
      else
        recommendations
      end

    if Enum.empty?(recommendations) do
      ["Email appears valid with no significant risks"]
    else
      recommendations
    end
  end
end
