defmodule PrismaticOsintSources.Adapters.Global.HIBP do
  @moduledoc """
  Have I Been Pwned (HIBP) OSINT provider for data breach detection.

  HIBP provides intelligence on:
  - Email breach exposure
  - Password exposure (via k-anonymity)
  - Data breach details
  - Paste site exposure

  ## Configuration

      config :prismatic_osint_sources, :hibp,
        api_key: System.get_env("HIBP_API_KEY"),
        base_url: "https://haveibeenpwned.com/api/v3",
        timeout: 30_000

  ## API Endpoints Used

  - `/breachedaccount/{email}` - Breaches for email
  - `/pasteaccount/{email}` - Pastes for email
  - `/breach/{name}` - Breach details
  - `/breaches` - All breaches
  - Password check via k-anonymity (pwnedpasswords.com)

  ## Rate Limits

  - 1 request per 1500ms (paid API key required)
  - Password API: No rate limit (k-anonymity)

  ## Usage

      {:ok, state} = HIBP.init(api_key: "***REMOVED***")
      {:ok, findings} = HIBP.run("test@example.com", state)
      {:ok, findings} = HIBP.run(%{email: "test@example.com"}, state)
      {:ok, findings} = HIBP.run(%{password: "password123"}, state)
      {:ok, findings} = HIBP.run(%{breach: "LinkedIn"}, state)

  ## AIAD Compliance

  - NMND Doctrine: Complete implementation, no stubs
  - Quality: Zero warnings, comprehensive error handling
  - Testing: Full test coverage required
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-hibp",
    name: "Have I Been Pwned",
    description: "Data breach notification service for compromised accounts",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{
        name: :query,
        type: :email,
        label: "Email Address",
        required: true,
        placeholder: "user@example.com"
      }
    ],
    requires_auth: true,
    auth_env_var: "HIBP_API_KEY",
    tags: ["global", "breach", "password", "hibp", "email"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @base_url "https://haveibeenpwned.com/api/v3"
  @password_api_url "https://api.pwnedpasswords.com"
  @default_timeout 30_000
  @source_name "hibp"

  @type state :: %{
          api_key: String.t() | nil,
          base_url: String.t(),
          password_api_url: String.t(),
          timeout: pos_integer()
        }

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || get_config(:api_key)

    state = %{
      api_key: api_key,
      base_url: Keyword.get(opts, :base_url, @base_url),
      password_api_url: Keyword.get(opts, :password_api_url, @password_api_url),
      timeout: Keyword.get(opts, :timeout, @default_timeout)
    }

    {:ok, state}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit(@source_name) do
        case determine_query_type(subject) do
          {:email, email} -> check_email(email, state)
          {:password, password} -> check_password(password, state)
          {:breach, name} -> get_breach_details(name, state)
          {:domain, domain} -> check_domain_breaches(domain, state)
          {:error, reason} -> {:error, reason}
        end
      end

    emit_telemetry(result, start_time)
    result
  end

  @impl true
  @spec name() :: atom()
  def name, do: :hibp

  # Private Functions

  @spec determine_query_type(String.t() | map()) ::
          {:email, String.t()}
          | {:password, String.t()}
          | {:breach, String.t()}
          | {:domain, String.t()}
          | {:error, term()}
  defp determine_query_type(subject) when is_binary(subject) do
    cond do
      valid_email?(subject) -> {:email, subject}
      valid_domain?(subject) -> {:domain, subject}
      true -> {:error, :invalid_subject}
    end
  end

  defp determine_query_type(%{email: email}) when is_binary(email), do: {:email, email}

  defp determine_query_type(%{password: password}) when is_binary(password),
    do: {:password, password}

  defp determine_query_type(%{breach: name}) when is_binary(name), do: {:breach, name}
  defp determine_query_type(%{domain: domain}) when is_binary(domain), do: {:domain, domain}
  defp determine_query_type(_), do: {:error, :invalid_subject}

  @spec check_email(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp check_email(email, state) do
    if is_nil(state.api_key) or state.api_key == "" do
      {:error, :missing_api_key}
    else
      breach_result = fetch_email_breaches(email, state)
      paste_result = fetch_email_pastes(email, state)

      case {breach_result, paste_result} do
        {{:ok, breaches}, {:ok, pastes}} ->
          findings = parse_email_breaches(breaches, email) ++ parse_email_pastes(pastes, email)

          if Enum.empty?(findings) do
            {:ok, [create_clean_finding(email)]}
          else
            {:ok, findings}
          end

        {{:error, reason}, _} ->
          {:error, reason}

        {_, {:error, reason}} ->
          {:error, reason}
      end
    end
  end

  @spec fetch_email_breaches(String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  defp fetch_email_breaches(email, state) do
    encoded_email = URI.encode(email)
    url = "#{state.base_url}/breachedaccount/#{encoded_email}?truncateResponse=false"

    case make_authenticated_request(url, state) do
      {:ok, breaches} when is_list(breaches) -> {:ok, breaches}
      {:ok, _} -> {:ok, []}
      {:error, :not_found} -> {:ok, []}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec fetch_email_pastes(String.t(), state()) :: {:ok, [map()]} | {:error, term()}
  defp fetch_email_pastes(email, state) do
    encoded_email = URI.encode(email)
    url = "#{state.base_url}/pasteaccount/#{encoded_email}"

    case make_authenticated_request(url, state) do
      {:ok, pastes} when is_list(pastes) -> {:ok, pastes}
      {:ok, _} -> {:ok, []}
      {:error, :not_found} -> {:ok, []}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec check_password(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp check_password(password, state) do
    hash = :crypto.hash(:sha, password) |> Base.encode16()
    prefix = String.slice(hash, 0, 5)
    suffix = String.slice(hash, 5, String.length(hash) - 5)

    url = "#{state.password_api_url}/range/#{prefix}"

    case make_password_request(url, state) do
      {:ok, response_body} ->
        count = find_password_count(response_body, suffix)
        findings = [create_password_finding(password, count)]
        {:ok, findings}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec get_breach_details(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp get_breach_details(name, state) do
    url = "#{state.base_url}/breach/#{URI.encode(name)}"

    case make_request(url, state) do
      {:ok, breach} when is_map(breach) ->
        findings = [parse_breach_details(breach)]
        {:ok, findings}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec check_domain_breaches(String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp check_domain_breaches(domain, state) do
    url = "#{state.base_url}/breaches?domain=#{URI.encode(domain)}"

    case make_request(url, state) do
      {:ok, breaches} when is_list(breaches) ->
        findings = Enum.map(breaches, &parse_breach_details/1)
        {:ok, findings}

      {:ok, _} ->
        {:ok, []}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec parse_email_breaches([map()], String.t()) :: [Finding.t()]
  defp parse_email_breaches(breaches, email) do
    breaches
    |> Enum.map(fn breach ->
      Finding.new(
        title: "Data Breach: #{Map.get(breach, "Name", "Unknown")}",
        snippet: build_breach_snippet(breach),
        category: :identity,
        risk_level: assess_breach_risk(breach),
        confidence: 0.98,
        source_type: :registry,
        source_ref: "https://haveibeenpwned.com/account/#{URI.encode(email)}",
        metadata: %{
          provider: "hibp",
          email: email,
          breach_name: Map.get(breach, "Name"),
          breach_title: Map.get(breach, "Title"),
          breach_domain: Map.get(breach, "Domain"),
          breach_date: Map.get(breach, "BreachDate"),
          added_date: Map.get(breach, "AddedDate"),
          pwn_count: Map.get(breach, "PwnCount"),
          data_classes: Map.get(breach, "DataClasses", []),
          is_verified: Map.get(breach, "IsVerified"),
          is_fabricated: Map.get(breach, "IsFabricated"),
          is_sensitive: Map.get(breach, "IsSensitive"),
          is_retired: Map.get(breach, "IsRetired"),
          is_spam_list: Map.get(breach, "IsSpamList")
        }
      )
    end)
  end

  @spec parse_email_pastes([map()], String.t()) :: [Finding.t()]
  defp parse_email_pastes(pastes, email) do
    pastes
    |> Enum.take(10)
    |> Enum.map(fn paste ->
      Finding.new(
        title: "Paste Exposure: #{Map.get(paste, "Source", "Unknown")}",
        snippet: build_paste_snippet(paste),
        category: :identity,
        risk_level: :high,
        confidence: 0.95,
        source_type: :registry,
        source_ref: Map.get(paste, "Id", "https://haveibeenpwned.com"),
        metadata: %{
          provider: "hibp",
          email: email,
          paste_id: Map.get(paste, "Id"),
          source: Map.get(paste, "Source"),
          title: Map.get(paste, "Title"),
          date: Map.get(paste, "Date"),
          email_count: Map.get(paste, "EmailCount")
        }
      )
    end)
  end

  @spec parse_breach_details(map()) :: Finding.t()
  defp parse_breach_details(breach) do
    Finding.new(
      title: "Breach Details: #{Map.get(breach, "Title", "Unknown")}",
      snippet: build_breach_detail_snippet(breach),
      category: :identity,
      risk_level: assess_breach_risk(breach),
      confidence: 0.99,
      source_type: :registry,
      source_ref: "https://haveibeenpwned.com/PwnedWebsites##{Map.get(breach, "Name")}",
      metadata: %{
        provider: "hibp",
        breach_name: Map.get(breach, "Name"),
        breach_title: Map.get(breach, "Title"),
        breach_domain: Map.get(breach, "Domain"),
        breach_date: Map.get(breach, "BreachDate"),
        added_date: Map.get(breach, "AddedDate"),
        modified_date: Map.get(breach, "ModifiedDate"),
        pwn_count: Map.get(breach, "PwnCount"),
        description: truncate_string(Map.get(breach, "Description", ""), 500),
        data_classes: Map.get(breach, "DataClasses", []),
        is_verified: Map.get(breach, "IsVerified"),
        is_fabricated: Map.get(breach, "IsFabricated"),
        is_sensitive: Map.get(breach, "IsSensitive"),
        is_retired: Map.get(breach, "IsRetired"),
        is_spam_list: Map.get(breach, "IsSpamList"),
        logo_path: Map.get(breach, "LogoPath")
      }
    )
  end

  @spec create_password_finding(String.t(), integer()) :: Finding.t()
  defp create_password_finding(_password, count) do
    risk_level =
      cond do
        count >= 100_000 -> :critical
        count >= 10_000 -> :high
        count >= 1000 -> :high
        count >= 1 -> :medium
        true -> :low
      end

    snippet =
      if count > 0 do
        "Password has been seen #{format_number(count)} times in data breaches"
      else
        "Password has not been found in known data breaches"
      end

    Finding.new(
      title:
        if(count > 0, do: "Password Exposed in Breaches", else: "Password Not Found in Breaches"),
      snippet: snippet,
      category: :identity,
      risk_level: risk_level,
      confidence: 0.99,
      source_type: :registry,
      source_ref: "https://haveibeenpwned.com/Passwords",
      metadata: %{
        provider: "hibp",
        exposure_count: count,
        check_method: "k-anonymity",
        is_exposed: count > 0
      }
    )
  end

  @spec create_clean_finding(String.t()) :: Finding.t()
  defp create_clean_finding(email) do
    Finding.new(
      title: "No Breaches Found",
      snippet: "Email '#{mask_email(email)}' was not found in any known data breaches",
      category: :identity,
      risk_level: :low,
      confidence: 0.99,
      source_type: :registry,
      source_ref: "https://haveibeenpwned.com",
      metadata: %{
        provider: "hibp",
        email: email,
        breach_count: 0,
        paste_count: 0,
        status: "clean"
      }
    )
  end

  @spec find_password_count(String.t(), String.t()) :: integer()
  defp find_password_count(response_body, suffix) do
    response_body
    |> String.split("\n")
    |> Enum.find_value(0, fn line ->
      case String.split(line, ":") do
        [hash_suffix, count] ->
          if String.upcase(String.trim(hash_suffix)) == String.upcase(suffix) do
            String.trim(count) |> String.to_integer()
          else
            nil
          end

        _ ->
          nil
      end
    end)
  end

  @spec build_breach_snippet(map()) :: String.t()
  defp build_breach_snippet(breach) do
    data_classes = Map.get(breach, "DataClasses", []) |> Enum.take(3) |> Enum.join(", ")
    date = Map.get(breach, "BreachDate", "Unknown")
    count = Map.get(breach, "PwnCount", 0)

    "#{Map.get(breach, "Title", "Unknown")} (#{date}) - #{format_number(count)} accounts | Data: #{data_classes}"
  end

  @spec build_breach_detail_snippet(map()) :: String.t()
  defp build_breach_detail_snippet(breach) do
    domain = Map.get(breach, "Domain", "Unknown")
    date = Map.get(breach, "BreachDate", "Unknown")
    count = Map.get(breach, "PwnCount", 0)
    data_classes = Map.get(breach, "DataClasses", []) |> length()

    "Domain: #{domain} | Date: #{date} | Accounts: #{format_number(count)} | Data types: #{data_classes}"
  end

  @spec build_paste_snippet(map()) :: String.t()
  defp build_paste_snippet(paste) do
    source = Map.get(paste, "Source", "Unknown")
    date = Map.get(paste, "Date", "Unknown")
    email_count = Map.get(paste, "EmailCount", 0)

    "Source: #{source} | Date: #{date} | Emails: #{format_number(email_count)}"
  end

  @spec assess_breach_risk(map()) :: :low | :medium | :high | :critical
  defp assess_breach_risk(breach) do
    data_classes = Map.get(breach, "DataClasses", [])
    is_sensitive = Map.get(breach, "IsSensitive", false)
    is_verified = Map.get(breach, "IsVerified", false)
    pwn_count = Map.get(breach, "PwnCount", 0)

    has_passwords = "Passwords" in data_classes
    has_financial = Enum.any?(data_classes, &String.contains?(String.downcase(&1), "credit"))
    has_ssn = "Social security numbers" in data_classes

    cond do
      has_ssn or has_financial -> :critical
      is_sensitive and has_passwords -> :critical
      has_passwords and is_verified -> :high
      has_passwords or pwn_count > 1_000_000 -> :high
      is_verified -> :medium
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

  @spec format_number(integer()) :: String.t()
  defp format_number(num) when num >= 1_000_000_000 do
    "#{Float.round(num / 1_000_000_000, 1)}B"
  end

  defp format_number(num) when num >= 1_000_000 do
    "#{Float.round(num / 1_000_000, 1)}M"
  end

  defp format_number(num) when num >= 1_000 do
    "#{Float.round(num / 1_000, 1)}K"
  end

  defp format_number(num), do: to_string(num)

  @spec truncate_string(String.t() | nil, integer()) :: String.t()
  defp truncate_string(nil, _), do: ""

  defp truncate_string(string, max) when byte_size(string) > max do
    "#{String.slice(string, 0, max)}..."
  end

  defp truncate_string(string, _), do: string

  @spec valid_email?(String.t()) :: boolean()
  defp valid_email?(string) do
    String.match?(string, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
  end

  @spec make_authenticated_request(String.t(), state()) :: {:ok, term()} | {:error, term()}
  defp make_authenticated_request(url, state) do
    with_circuit_breaker(
      fn ->
        headers = [
          {"hibp-api-key", state.api_key},
          {"User-Agent", "Prismatic-OSINT/1.0"},
          {"Accept", "application/json"}
        ]

        case Req.get(url, headers: headers, receive_timeout: state.timeout) do
          {:ok, %{status: 200, body: body}} ->
            {:ok, body}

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

  @spec make_request(String.t(), state()) :: {:ok, term()} | {:error, term()}
  defp make_request(url, state) do
    with_circuit_breaker(
      fn ->
        headers = [
          {"User-Agent", "Prismatic-OSINT/1.0"},
          {"Accept", "application/json"}
        ]

        case Req.get(url, headers: headers, receive_timeout: state.timeout) do
          {:ok, %{status: 200, body: body}} ->
            {:ok, body}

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

  @spec make_password_request(String.t(), state()) :: {:ok, String.t()} | {:error, term()}
  defp make_password_request(url, state) do
    with_circuit_breaker(
      fn ->
        headers = [
          {"User-Agent", "Prismatic-OSINT/1.0"},
          {"Accept", "text/plain"}
        ]

        case Req.get(url, headers: headers, receive_timeout: state.timeout) do
          {:ok, %{status: 200, body: body}} when is_binary(body) ->
            {:ok, body}

          {:ok, %{status: 429}} ->
            {:error, :rate_limited}

          {:ok, %{status: status}} ->
            {:error, {:api_error, status, "Password check failed"}}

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
    Application.get_env(:prismatic_osint_sources, :hibp, [])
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
      Map.merge(metadata, %{provider: :hibp, result: status})
    )

    :ok
  end
end
