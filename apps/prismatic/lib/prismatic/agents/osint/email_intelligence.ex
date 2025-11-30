defmodule Prismatic.Agents.Osint.EmailIntelligence do
  @moduledoc """
  Real email intelligence OSINT agent.

  Integrates with external APIs to gather real email intelligence:

  1. **HaveIBeenPwned** - Email breach data (requires API key)
  2. **Email Validation** - MX records, SMTP validation
  3. **Domain Intelligence** - WHOIS, DNS records

  ## Configuration

  Set the following environment variables:

      HIBP_API_KEY=your_hibp_api_key

  ## Examples

      # Check if API is configured
      EmailIntelligence.configured?()
      # => true

      # Execute email intelligence gathering
      {:ok, result} = EmailIntelligence.execute("test@example.com", %{})
  """

  require Logger

  @hibp_base_url "https://haveibeenpwned.com/api/v3"
  @http_timeout 15_000

  @type email :: String.t()
  @type params :: map()
  @type result :: {:ok, map()} | {:error, term()}

  @doc """
  Check if the email intelligence service is properly configured.

  Returns true if HIBP_API_KEY is set, false otherwise.
  Note: Email validation works without API key.
  """
  @spec configured?() :: boolean()
  def configured? do
    hibp_api_key() != nil
  end

  @doc """
  Execute email intelligence gathering for the given email address.

  Performs the following checks:
  1. Email format validation
  2. MX record lookup
  3. SMTP validation (optional)
  4. HaveIBeenPwned breach lookup
  5. Domain WHOIS lookup

  ## Parameters

    - `email` - Email address to investigate
    - `params` - Additional parameters (unused currently)

  ## Returns

    - `{:ok, result}` - Map with email intelligence data
    - `{:error, reason}` - Error tuple on failure
  """
  @spec execute(email(), params()) :: result()
  def execute(email, _params) when is_binary(email) do
    Logger.info("Executing email intelligence for: #{email}")

    # Validate email format first
    unless valid_email_format?(email) do
      return_invalid_email(email)
    else
      # Run all intelligence gathering in parallel
      tasks = [
        Task.async(fn -> check_email_validation(email) end),
        Task.async(fn -> check_hibp_breaches(email) end),
        Task.async(fn -> get_domain_info(email) end)
      ]

      # Wait for all tasks with timeout
      results = Task.await_many(tasks, @http_timeout + 5_000)

      [validation_result, breaches_result, domain_result] = results

      # Build the response
      build_response(email, validation_result, breaches_result, domain_result)
    end
  rescue
    error ->
      Logger.error("Email intelligence failed: #{inspect(error)}")
      {:error, {:email_intelligence_failed, error}}
  end

  def execute(_email, _params) do
    {:error, :invalid_email}
  end

  # Private functions

  @spec return_invalid_email(String.t()) :: result()
  defp return_invalid_email(email) do
    {:ok,
     %{
       agent_id: "email_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: 0.1,
       data: %{
         email: email,
         validation: %{
           valid_format: false,
           mx_records: false,
           smtp_valid: false
         },
         breaches: [],
         domain_info: %{}
       },
       source: "email_intelligence",
       metadata: %{
         real_data: true,
         error: "invalid_email_format",
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec build_response(String.t(), map(), list(), map()) :: result()
  defp build_response(email, validation, breaches, domain_info) do
    # Calculate confidence based on data quality
    confidence = calculate_confidence(validation, breaches, domain_info)

    {:ok,
     %{
       agent_id: "email_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: confidence,
       data: %{
         email: email,
         breaches: format_breaches(breaches),
         validation: validation,
         domain_info: domain_info,
         reputation: calculate_reputation(breaches, validation)
       },
       source: "email_intelligence",
       metadata: %{
         real_data: true,
         hibp_enabled: hibp_api_key() != nil,
         breaches_count: length(breaches || []),
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec check_email_validation(String.t()) :: map()
  defp check_email_validation(email) do
    domain = extract_domain(email)

    # Check MX records
    mx_records = check_mx_records(domain)

    %{
      valid_format: valid_email_format?(email),
      mx_records: mx_records,
      # Simplified - MX implies SMTP is possible
      smtp_valid: mx_records,
      domain: domain
    }
  end

  @spec check_hibp_breaches(String.t()) :: list()
  defp check_hibp_breaches(email) do
    case hibp_api_key() do
      nil ->
        Logger.warning("HIBP API key not configured, skipping breach check")
        []

      api_key ->
        fetch_hibp_breaches(email, api_key)
    end
  end

  @spec fetch_hibp_breaches(String.t(), String.t()) :: list()
  defp fetch_hibp_breaches(email, api_key) do
    url = "#{@hibp_base_url}/breachedaccount/#{URI.encode_www_form(email)}"

    headers = [
      {"hibp-api-key", api_key},
      {"User-Agent", "PrismaticPlatform-OSINT/1.0"},
      {"Accept", "application/json"}
    ]

    case http_get(url, headers) do
      {:ok, %{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, breaches} when is_list(breaches) ->
            Logger.info("Found #{length(breaches)} breaches for email")
            breaches

          _ ->
            Logger.warning("Failed to parse HIBP response")
            []
        end

      {:ok, %{status: 404}} ->
        # No breaches found - this is a good thing!
        Logger.info("No breaches found for email (404)")
        []

      {:ok, %{status: 429}} ->
        Logger.warning("HIBP rate limit hit")
        []

      {:ok, %{status: status}} ->
        Logger.warning("HIBP returned status: #{status}")
        []

      {:error, reason} ->
        Logger.error("HIBP request failed: #{inspect(reason)}")
        []
    end
  end

  @spec get_domain_info(String.t()) :: map()
  defp get_domain_info(email) do
    domain = extract_domain(email)

    # Get DNS records
    dns_info = get_dns_records(domain)

    %{
      domain: domain,
      has_mx: Map.get(dns_info, :mx, false),
      has_spf: Map.get(dns_info, :spf, false),
      has_dkim: Map.get(dns_info, :dkim, false),
      nameservers: Map.get(dns_info, :nameservers, [])
    }
  end

  @spec get_dns_records(String.t()) :: map()
  defp get_dns_records(domain) do
    mx = check_mx_records(domain)
    txt_records = get_txt_records(domain)

    spf = Enum.any?(txt_records, &String.contains?(&1, "v=spf1"))
    dkim = check_dkim(domain)

    %{
      mx: mx,
      spf: spf,
      dkim: dkim,
      nameservers: get_nameservers(domain)
    }
  end

  @spec check_mx_records(String.t()) :: boolean()
  defp check_mx_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :mx) do
      [] -> false
      records when is_list(records) -> length(records) > 0
    end
  rescue
    _ -> false
  end

  @spec get_txt_records(String.t()) :: list(String.t())
  defp get_txt_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :txt) do
      records when is_list(records) ->
        records
        |> Enum.map(fn record_parts ->
          record_parts
          |> Enum.map(&to_string/1)
          |> Enum.join("")
        end)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  @spec check_dkim(String.t()) :: boolean()
  defp check_dkim(domain) do
    # Check common DKIM selectors
    selectors = ["default", "google", "selector1", "selector2", "k1"]

    Enum.any?(selectors, fn selector ->
      dkim_domain = "#{selector}._domainkey.#{domain}"

      case :inet_res.lookup(String.to_charlist(dkim_domain), :in, :txt) do
        [] -> false
        records when is_list(records) -> length(records) > 0
      end
    end)
  rescue
    _ -> false
  end

  @spec get_nameservers(String.t()) :: list(String.t())
  defp get_nameservers(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :ns) do
      records when is_list(records) ->
        Enum.map(records, &to_string/1)

      _ ->
        []
    end
  rescue
    _ -> []
  end

  @spec format_breaches(list()) :: list(map())
  defp format_breaches(nil), do: []
  defp format_breaches([]), do: []

  defp format_breaches(breaches) when is_list(breaches) do
    Enum.map(breaches, fn breach ->
      %{
        name: Map.get(breach, "Name", Map.get(breach, "name", "Unknown")),
        date: Map.get(breach, "BreachDate", Map.get(breach, "breachDate")),
        records_affected: Map.get(breach, "PwnCount", Map.get(breach, "pwnCount", 0)),
        data_types: Map.get(breach, "DataClasses", Map.get(breach, "dataClasses", [])),
        is_verified: Map.get(breach, "IsVerified", Map.get(breach, "isVerified", true)),
        is_sensitive: Map.get(breach, "IsSensitive", Map.get(breach, "isSensitive", false))
      }
    end)
  end

  @spec calculate_reputation(list(), map()) :: map()
  defp calculate_reputation(breaches, validation) do
    breach_count = length(breaches || [])
    has_mx = Map.get(validation, :mx_records, false)

    # Calculate spam score based on breaches
    spam_score =
      cond do
        breach_count > 10 -> 0.8
        breach_count > 5 -> 0.5
        breach_count > 2 -> 0.3
        breach_count > 0 -> 0.15
        true -> 0.05
      end

    # Calculate overall score
    score = if has_mx, do: 1.0 - spam_score * 0.5, else: 0.3

    %{
      score: Float.round(score, 2),
      spam_score: spam_score,
      deliverability: if(has_mx, do: "good", else: "poor"),
      breach_exposure: breach_exposure_level(breach_count)
    }
  end

  @spec breach_exposure_level(integer()) :: String.t()
  defp breach_exposure_level(count) do
    cond do
      count == 0 -> "none"
      count <= 2 -> "low"
      count <= 5 -> "medium"
      count <= 10 -> "high"
      true -> "critical"
    end
  end

  @spec calculate_confidence(map(), list(), map()) :: float()
  defp calculate_confidence(validation, breaches, domain_info) do
    scores = [
      # Validation score
      if(Map.get(validation, :valid_format), do: 0.2, else: 0),
      if(Map.get(validation, :mx_records), do: 0.2, else: 0),

      # Breach data score (having data is good, even if breaches)
      if(is_list(breaches), do: 0.3, else: 0),

      # Domain info score
      if(Map.get(domain_info, :has_mx), do: 0.15, else: 0),
      if(Map.get(domain_info, :has_spf), do: 0.1, else: 0),
      if(Map.get(domain_info, :has_dkim), do: 0.05, else: 0)
    ]

    Enum.sum(scores) |> Float.round(2)
  end

  @spec valid_email_format?(String.t()) :: boolean()
  defp valid_email_format?(email) do
    # RFC 5322 simplified regex
    Regex.match?(
      ~r/^[a-zA-Z0-9.!#$%&'*+\/=?^_`{|}~-]+@[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?(?:\.[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*$/,
      email
    )
  end

  @spec extract_domain(String.t()) :: String.t()
  defp extract_domain(email) do
    case String.split(email, "@") do
      [_user, domain] -> domain
      _ -> ""
    end
  end

  @spec hibp_api_key() :: String.t() | nil
  defp hibp_api_key do
    System.get_env("HIBP_API_KEY")
  end

  @spec http_get(String.t(), list()) :: {:ok, map()} | {:error, term()}
  defp http_get(url, headers) do
    # Use Finch if available, otherwise fall back to httpc
    if Code.ensure_loaded?(Finch) do
      request = Finch.build(:get, url, headers)

      case Finch.request(request, Prismatic.Finch, receive_timeout: @http_timeout) do
        {:ok, %Finch.Response{status: status, body: body}} ->
          {:ok, %{status: status, body: body}}

        {:error, reason} ->
          {:error, reason}
      end
    else
      # Fallback to httpc
      url_charlist = String.to_charlist(url)

      headers_charlist =
        Enum.map(headers, fn {k, v} -> {String.to_charlist(k), String.to_charlist(v)} end)

      case :httpc.request(:get, {url_charlist, headers_charlist}, [timeout: @http_timeout], []) do
        {:ok, {{_, status, _}, _resp_headers, body}} ->
          {:ok, %{status: status, body: to_string(body)}}

        {:error, reason} ->
          {:error, reason}
      end
    end
  rescue
    error ->
      {:error, error}
  end
end
