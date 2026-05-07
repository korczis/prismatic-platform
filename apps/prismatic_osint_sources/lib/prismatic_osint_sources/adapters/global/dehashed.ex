defmodule PrismaticOsintSources.Adapters.Global.Dehashed do
  @moduledoc """
  Dehashed OSINT provider for data breach and leak database search.

  Dehashed provides access to compromised credential databases:
  - Email breach search
  - Username search
  - IP address search
  - Password hash search
  - Name search
  - Phone number search

  ## Configuration

      config :prismatic_osint_sources, :dehashed,
        api_key: System.get_env("DEHASHED_API_KEY"),
        email: System.get_env("DEHASHED_EMAIL"),
        base_url: "https://api.dehashed.com",
        timeout: 30_000

  ## API Endpoints Used

  - `/search` - Main search endpoint

  ## Rate Limits

  - Free: Limited queries
  - Pro: 5,000 queries/month

  ## Search Fields

  - email, ip_address, username, password, hashed_password
  - name, vin, address, phone, database_name

  ## Usage

      {:ok, state} = Dehashed.init(api_key: "key", email: "user@example.com")
      {:ok, findings} = Dehashed.run("test@example.com", state)
      {:ok, findings} = Dehashed.run(%{email: "test@example.com"}, state)
      {:ok, findings} = Dehashed.run(%{username: "johndoe"}, state)
      {:ok, findings} = Dehashed.run(%{ip: "1.2.3.4"}, state)

  ## AIAD Compliance

  - NMND Doctrine: Complete implementation, no stubs
  - Quality: Zero warnings, comprehensive error handling
  - Testing: Full test coverage required
  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-dehashed",
    name: "DeHashed",
    description: "Breach data search engine for compromised credentials",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{
        name: :query,
        type: :text,
        label: "Email, Username or Domain",
        required: true,
        placeholder: "user@example.com"
      }
    ],
    requires_auth: true,
    auth_env_var: "DEHASHED_API_KEY",
    tags: ["global", "breach", "credentials", "dehashed", "search"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @base_url "https://api.dehashed.com"
  @default_timeout 30_000
  @source_name "dehashed"

  @type state :: %{
          api_key: String.t(),
          email: String.t(),
          base_url: String.t(),
          timeout: pos_integer()
        }

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || get_config(:api_key)
    email = Keyword.get(opts, :email) || get_config(:email)

    cond do
      is_nil(api_key) or api_key == "" ->
        {:error, :missing_api_key}

      is_nil(email) or email == "" ->
        {:error, :missing_email}

      true ->
        state = %{
          api_key: api_key,
          email: email,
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
          {:email, email} -> search("email", email, state)
          {:username, username} -> search("username", username, state)
          {:ip, ip} -> search("ip_address", ip, state)
          {:name, name} -> search("name", name, state)
          {:phone, phone} -> search("phone", phone, state)
          {:password, password} -> search("password", password, state)
          {:hash, hash} -> search("hashed_password", hash, state)
          {:domain, domain} -> search("email", "@#{domain}", state)
          {:query, field, value} -> search(field, value, state)
          {:error, reason} -> {:error, reason}
        end
      end

    emit_telemetry(result, start_time)
    result
  end

  @impl true
  @spec name() :: atom()
  def name, do: :dehashed

  # Private Functions

  @spec determine_query_type(String.t() | map()) ::
          {:email, String.t()}
          | {:username, String.t()}
          | {:ip, String.t()}
          | {:name, String.t()}
          | {:phone, String.t()}
          | {:password, String.t()}
          | {:hash, String.t()}
          | {:domain, String.t()}
          | {:query, String.t(), String.t()}
          | {:error, term()}
  defp determine_query_type(subject) when is_binary(subject) do
    cond do
      valid_email?(subject) -> {:email, subject}
      valid_ip?(subject) -> {:ip, subject}
      valid_domain?(subject) -> {:domain, subject}
      valid_hash?(subject) -> {:hash, subject}
      String.match?(subject, ~r/^\+?[0-9\s\-\(\)]{7,}$/) -> {:phone, subject}
      true -> {:username, subject}
    end
  end

  defp determine_query_type(%{email: email}) when is_binary(email), do: {:email, email}

  defp determine_query_type(%{username: username}) when is_binary(username),
    do: {:username, username}

  defp determine_query_type(%{ip: ip}) when is_binary(ip), do: {:ip, ip}
  defp determine_query_type(%{ip_address: ip}) when is_binary(ip), do: {:ip, ip}
  defp determine_query_type(%{name: name}) when is_binary(name), do: {:name, name}
  defp determine_query_type(%{phone: phone}) when is_binary(phone), do: {:phone, phone}

  defp determine_query_type(%{password: password}) when is_binary(password),
    do: {:password, password}

  defp determine_query_type(%{hash: hash}) when is_binary(hash), do: {:hash, hash}
  defp determine_query_type(%{hashed_password: hash}) when is_binary(hash), do: {:hash, hash}
  defp determine_query_type(%{domain: domain}) when is_binary(domain), do: {:domain, domain}

  defp determine_query_type(%{field: field, value: value})
       when is_binary(field) and is_binary(value),
       do: {:query, field, value}

  defp determine_query_type(_), do: {:error, :invalid_subject}

  @spec search(String.t(), String.t(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  defp search(field, value, state) do
    query = "#{field}:#{value}"
    url = "#{state.base_url}/search?query=#{URI.encode(query)}&size=100"

    case make_request(url, state) do
      {:ok, %{"entries" => entries, "total" => total, "balance" => balance}}
      when is_list(entries) ->
        findings = parse_entries(entries, field, value, total, balance)
        {:ok, findings}

      {:ok, %{"entries" => nil, "total" => 0}} ->
        {:ok, [create_no_results_finding(field, value)]}

      {:ok, %{"error" => error}} ->
        {:error, {:api_error, error}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec parse_entries([map()], String.t(), String.t(), integer(), integer()) :: [Finding.t()]
  defp parse_entries(entries, field, value, total, balance) do
    summary_finding =
      Finding.new(
        title: "Dehashed Search: #{field}=#{mask_value(value, field)}",
        snippet: build_summary_snippet(total, balance, entries),
        category: :identity,
        risk_level: assess_summary_risk(total, entries),
        confidence: 0.95,
        source_type: :registry,
        source_ref: "https://dehashed.com",
        metadata: %{
          provider: "dehashed",
          search_field: field,
          search_value: value,
          total_results: total,
          balance_remaining: balance,
          unique_databases:
            entries |> Enum.map(&Map.get(&1, "database_name")) |> Enum.uniq() |> length()
        }
      )

    entry_findings =
      entries
      |> Enum.take(20)
      |> Enum.map(&parse_entry(&1, field, value))

    [summary_finding | entry_findings]
  end

  @spec parse_entry(map(), String.t(), String.t()) :: Finding.t()
  defp parse_entry(entry, field, value) do
    database = Map.get(entry, "database_name", "Unknown")
    email = Map.get(entry, "email")
    username = Map.get(entry, "username")
    name = Map.get(entry, "name")
    password = Map.get(entry, "password")
    hashed_password = Map.get(entry, "hashed_password")
    ip_address = Map.get(entry, "ip_address")
    phone = Map.get(entry, "phone")
    address = Map.get(entry, "address")
    obtained_from = Map.get(entry, "obtained_from")

    Finding.new(
      title: "Breach Entry: #{database}",
      snippet: build_entry_snippet(entry),
      category: :identity,
      risk_level: assess_entry_risk(entry),
      confidence: 0.92,
      source_type: :registry,
      source_ref: "https://dehashed.com",
      metadata: %{
        provider: "dehashed",
        search_field: field,
        search_value: value,
        database_name: database,
        email: mask_if_present(email),
        username: username,
        name: name,
        has_password: not is_nil(password),
        has_hashed_password: not is_nil(hashed_password),
        password_type: determine_password_type(password, hashed_password),
        ip_address: ip_address,
        phone: mask_phone(phone),
        address: truncate_string(address, 100),
        obtained_from: obtained_from
      }
    )
  end

  @spec create_no_results_finding(String.t(), String.t()) :: Finding.t()
  defp create_no_results_finding(field, value) do
    Finding.new(
      title: "Dehashed: No Results Found",
      snippet: "No breach data found for #{field}=#{mask_value(value, field)}",
      category: :identity,
      risk_level: :low,
      confidence: 0.99,
      source_type: :registry,
      source_ref: "https://dehashed.com",
      metadata: %{
        provider: "dehashed",
        search_field: field,
        search_value: value,
        total_results: 0,
        status: "clean"
      }
    )
  end

  @spec build_summary_snippet(integer(), integer(), [map()]) :: String.t()
  defp build_summary_snippet(total, balance, entries) do
    databases =
      entries
      |> Enum.map(&Map.get(&1, "database_name"))
      |> Enum.uniq()

    has_passwords =
      Enum.any?(entries, fn e ->
        not is_nil(Map.get(e, "password")) or not is_nil(Map.get(e, "hashed_password"))
      end)

    password_warning = if has_passwords, do: " | ⚠ Passwords exposed", else: ""

    "#{total} entries found in #{length(databases)} databases#{password_warning} | Balance: #{balance}"
  end

  @spec build_entry_snippet(map()) :: String.t()
  defp build_entry_snippet(entry) do
    parts =
      [
        if(Map.get(entry, "email"),
          do: "Email: #{mask_if_present(Map.get(entry, "email"))}",
          else: nil
        ),
        if(Map.get(entry, "username"), do: "User: #{Map.get(entry, "username")}", else: nil),
        if(Map.get(entry, "password"), do: "⚠ Password exposed", else: nil),
        if(Map.get(entry, "hashed_password"), do: "Hash exposed", else: nil)
      ]
      |> Enum.reject(&is_nil/1)

    if Enum.empty?(parts) do
      "Data breach entry from #{Map.get(entry, "database_name", "Unknown")}"
    else
      Enum.join(parts, " | ")
    end
  end

  @spec assess_summary_risk(integer(), [map()]) :: :low | :medium | :high | :critical
  defp assess_summary_risk(total, entries) do
    has_passwords =
      Enum.any?(entries, fn e ->
        not is_nil(Map.get(e, "password"))
      end)

    has_hashes =
      Enum.any?(entries, fn e ->
        not is_nil(Map.get(e, "hashed_password"))
      end)

    cond do
      total >= 10 and has_passwords -> :critical
      has_passwords -> :critical
      total >= 10 and has_hashes -> :high
      has_hashes -> :high
      total >= 10 -> :high
      total >= 5 -> :medium
      total >= 1 -> :medium
      true -> :low
    end
  end

  @spec assess_entry_risk(map()) :: :low | :medium | :high | :critical
  defp assess_entry_risk(entry) do
    has_password = not is_nil(Map.get(entry, "password"))
    has_hash = not is_nil(Map.get(entry, "hashed_password"))
    has_address = not is_nil(Map.get(entry, "address"))
    has_phone = not is_nil(Map.get(entry, "phone"))

    cond do
      has_password and (has_address or has_phone) -> :critical
      has_password -> :critical
      has_hash and (has_address or has_phone) -> :high
      has_hash -> :high
      has_address or has_phone -> :medium
      true -> :medium
    end
  end

  @spec determine_password_type(String.t() | nil, String.t() | nil) :: String.t()
  defp determine_password_type(password, hashed_password) do
    cond do
      not is_nil(password) -> "plaintext"
      not is_nil(hashed_password) -> detect_hash_type(hashed_password)
      true -> "none"
    end
  end

  @spec detect_hash_type(String.t()) :: String.t()
  defp detect_hash_type(hash) when is_binary(hash) do
    len = String.length(hash)

    cond do
      len == 32 and String.match?(hash, ~r/^[a-fA-F0-9]+$/) -> "md5"
      len == 40 and String.match?(hash, ~r/^[a-fA-F0-9]+$/) -> "sha1"
      len == 64 and String.match?(hash, ~r/^[a-fA-F0-9]+$/) -> "sha256"
      String.starts_with?(hash, "$2") -> "bcrypt"
      String.starts_with?(hash, "$6$") -> "sha512crypt"
      String.starts_with?(hash, "$5$") -> "sha256crypt"
      String.starts_with?(hash, "$1$") -> "md5crypt"
      String.contains?(hash, ":") -> "salted"
      true -> "unknown"
    end
  end

  defp detect_hash_type(_), do: "unknown"

  @spec mask_value(String.t(), String.t()) :: String.t()
  defp mask_value(value, "email"), do: mask_email(value)
  defp mask_value(value, "phone"), do: mask_phone(value)
  defp mask_value(_value, "password"), do: "****"
  defp mask_value(value, "hashed_password"), do: truncate_string(value, 16) <> "..."
  defp mask_value(value, _), do: value

  @spec mask_email(String.t() | nil) :: String.t()
  defp mask_email(nil), do: ""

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

  @spec mask_if_present(String.t() | nil) :: String.t() | nil
  defp mask_if_present(nil), do: nil
  defp mask_if_present(email), do: mask_email(email)

  @spec mask_phone(String.t() | nil) :: String.t() | nil
  defp mask_phone(nil), do: nil

  defp mask_phone(phone) when byte_size(phone) > 4 do
    "***" <> String.slice(phone, -4, 4)
  end

  defp mask_phone(phone), do: phone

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

  @spec valid_ip?(String.t()) :: boolean()
  defp valid_ip?(string) do
    case :inet.parse_address(String.to_charlist(string)) do
      {:ok, _} -> true
      _ -> false
    end
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}$/)
  end

  @spec valid_hash?(String.t()) :: boolean()
  defp valid_hash?(string) do
    String.match?(string, ~r/^[a-fA-F0-9]{32,}$/) or
      String.starts_with?(string, "$")
  end

  @spec make_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp make_request(url, state) do
    auth = Base.encode64("#{state.email}:#{state.api_key}")

    headers = [
      {"Authorization", "Basic #{auth}"},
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

      {:ok, %{status: 402}} ->
        {:error, :payment_required}

      {:ok, %{status: 429}} ->
        {:error, :rate_limited}

      {:ok, %{status: status, body: body}} ->
        {:error, {:api_error, status, inspect(body)}}

      {:error, %Req.TransportError{reason: :timeout}} ->
        {:error, :timeout}

      {:error, reason} ->
        {:error, {:request_failed, reason}}
    end
  end

  @spec get_config(atom()) :: term()
  defp get_config(key) do
    Application.get_env(:prismatic_osint_sources, :dehashed, [])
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
      Map.merge(metadata, %{provider: :dehashed, result: status})
    )

    :ok
  end
end
