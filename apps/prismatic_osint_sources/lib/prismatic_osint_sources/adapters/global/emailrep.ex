defmodule PrismaticOsintSources.Adapters.Global.EmailRep do
  @moduledoc """
  EmailRep OSINT adapter for email reputation intelligence.

  EmailRep provides email reputation and risk scoring including
  breach detection, disposable email detection, and domain age.

  ## Features

  - **Email Reputation**: Risk scoring for email addresses
  - **Breach Detection**: Check if email was in data breaches
  - **Disposable Detection**: Identify temporary email providers
  - **Domain Analysis**: Domain age and reputation

  ## API Documentation

  - https://emailrep.io/docs/
  - Rate Limits: 500/day for free tier

  ## Usage

      {:ok, state} = EmailRep.init(api_key: "your-key")
      {:ok, findings} = EmailRep.run("test@example.com", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t() | nil,
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://emailrep.io"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :emailrep

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.EmailRep.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.EmailRep.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.EmailRep.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("EMAILREP_API_KEY")

    {:ok,
     %{
       api_key: api_key,
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.EmailRep.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.EmailRep.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.EmailRep.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("emailrep"),
           {:ok, email} <- extract_email(subject),
           {:ok, data} <- lookup_email(email, state) do
        findings = build_findings(email, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Query email reputation.
  """
  @spec query(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes query.

    iex> PrismaticOsintSources.Adapters.Global.EmailRep.query("user1@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.EmailRep.query("user2@example.com", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.EmailRep.query("user3@example.com", %{})
    result
  """
  def query(email, state) do
    lookup_email(email, state)
  end

  @doc """
  Report an email address.
  """
  @spec report(String.t(), map(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes report.

    iex> PrismaticOsintSources.Adapters.Global.EmailRep.report("user1@example.com", arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.EmailRep.report("user2@example.com", arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.EmailRep.report("user3@example.com", arg_3, %{})
    result
  """
  def report(email, report_data, state) do
    if state.api_key do
      url = "#{state.base_url}/report"

      body =
        Jason.encode!(%{
          email: email,
          tags: Map.get(report_data, :tags, []),
          description: Map.get(report_data, :description, ""),
          timestamp: DateTime.utc_now() |> DateTime.to_unix(),
          expires: Map.get(report_data, :expires)
        })

      headers = [
        {"Content-Type", "application/json"},
        {"Key", state.api_key},
        {"User-Agent", "PrismaticOSINT/1.0"}
      ]

      case :httpc.request(
             :post,
             {String.to_charlist(url), headers, ~c"application/json", body},
             [timeout: state.timeout],
             []
           ) do
        {:ok, {{_, 200, _}, _headers, resp_body}} ->
          {:ok, Jason.decode!(List.to_string(resp_body))}

        {:ok, {{_, status, _}, _, _}} ->
          {:error, {:api_error, status}}

        {:error, reason} ->
          {:error, {:http_error, reason}}
      end
    else
      {:error, :api_key_required}
    end
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec lookup_email(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp lookup_email(email, state) do
    url = "#{state.base_url}/#{URI.encode(email)}"

    headers =
      [
        {"Accept", "application/json"},
        {"User-Agent", "PrismaticOSINT/1.0"}
      ] ++
        if state.api_key do
          [{"Key", state.api_key}]
        else
          []
        end

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 400, _}, _, _}} ->
        {:error, :invalid_email}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("EmailRep API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("EmailRep HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Extraction
  # ============================================================================

  @spec extract_email(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_email(subject) when is_binary(subject) do
    if valid_email?(subject) do
      {:ok, String.downcase(subject)}
    else
      {:error, :invalid_email}
    end
  end

  defp extract_email(%{email: email}), do: extract_email(email)
  defp extract_email(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(email, data) do
    reputation = Map.get(data, "reputation", "none")
    suspicious = Map.get(data, "suspicious", false)
    malicious_activity = Map.get(data, "details", %{}) |> Map.get("malicious_activity", false)
    credentials_leaked = Map.get(data, "details", %{}) |> Map.get("credentials_leaked", false)
    data_breach = Map.get(data, "details", %{}) |> Map.get("data_breach", false)
    disposable = Map.get(data, "details", %{}) |> Map.get("disposable", false)
    free_provider = Map.get(data, "details", %{}) |> Map.get("free_provider", false)
    domain_reputation = Map.get(data, "details", %{}) |> Map.get("domain_reputation", "none")

    risk_level = calculate_risk_level(reputation, suspicious, malicious_activity)

    [
      Finding.new(
        title: "EmailRep: #{mask_email(email)} - #{String.capitalize(reputation)} Reputation",
        snippet: build_snippet(data),
        category: :identity,
        risk_level: risk_level,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://emailrep.io/query/#{email}",
        metadata: %{
          provider: "emailrep",
          email: mask_email(email),
          reputation: reputation,
          suspicious: suspicious,
          malicious_activity: malicious_activity,
          credentials_leaked: credentials_leaked,
          data_breach: data_breach,
          disposable: disposable,
          free_provider: free_provider,
          domain_reputation: domain_reputation,
          domain_exists: Map.get(data, "details", %{}) |> Map.get("domain_exists", true),
          deliverable: Map.get(data, "details", %{}) |> Map.get("deliverable", false),
          accept_all: Map.get(data, "details", %{}) |> Map.get("accept_all", false),
          spam: Map.get(data, "details", %{}) |> Map.get("spam", false),
          profiles: Map.get(data, "details", %{}) |> Map.get("profiles", []),
          last_seen: Map.get(data, "details", %{}) |> Map.get("last_seen"),
          first_seen: Map.get(data, "details", %{}) |> Map.get("first_seen")
        }
      )
    ] ++ build_breach_finding(email, data) ++ build_profile_finding(email, data)
  end

  @spec build_breach_finding(String.t(), map()) :: [Finding.t()]
  defp build_breach_finding(email, data) do
    details = Map.get(data, "details", %{})
    credentials_leaked = Map.get(details, "credentials_leaked", false)
    data_breach = Map.get(details, "data_breach", false)

    if credentials_leaked or data_breach do
      [
        Finding.new(
          title: "EmailRep: #{mask_email(email)} - Breach Detected",
          snippet:
            "Email found in #{if credentials_leaked, do: "credential leak", else: "data breach"}",
          category: :identity,
          risk_level: :high,
          confidence: 0.95,
          source_type: :tech_analysis,
          source_ref: "https://emailrep.io/query/#{email}",
          metadata: %{
            provider: "emailrep",
            email: mask_email(email),
            credentials_leaked: credentials_leaked,
            data_breach: data_breach
          }
        )
      ]
    else
      []
    end
  end

  @spec build_profile_finding(String.t(), map()) :: [Finding.t()]
  defp build_profile_finding(email, data) do
    profiles = Map.get(data, "details", %{}) |> Map.get("profiles", [])

    if Enum.empty?(profiles) do
      []
    else
      [
        Finding.new(
          title: "EmailRep: #{mask_email(email)} - #{length(profiles)} Social Profile(s)",
          snippet: "Profiles: #{Enum.join(profiles, ", ")}",
          category: :identity,
          risk_level: :low,
          confidence: 0.85,
          source_type: :tech_analysis,
          source_ref: "https://emailrep.io/query/#{email}",
          metadata: %{
            provider: "emailrep",
            email: mask_email(email),
            profiles: profiles
          }
        )
      ]
    end
  end

  # ============================================================================
  # Risk Calculation
  # ============================================================================

  @spec calculate_risk_level(String.t(), boolean(), boolean()) :: atom()
  defp calculate_risk_level(reputation, suspicious, malicious_activity) do
    cond do
      malicious_activity -> :critical
      suspicious -> :high
      reputation == "low" -> :medium
      reputation == "none" -> :medium
      true -> :low
    end
  end

  # ============================================================================
  # Snippet Builder
  # ============================================================================

  @spec build_snippet(map()) :: String.t()
  defp build_snippet(data) do
    reputation = Map.get(data, "reputation", "none")
    details = Map.get(data, "details", %{})
    profiles = Map.get(details, "profiles", [])

    flags = []
    flags = if Map.get(data, "suspicious", false), do: ["Suspicious" | flags], else: flags
    flags = if Map.get(details, "data_breach", false), do: ["Breached" | flags], else: flags
    flags = if Map.get(details, "disposable", false), do: ["Disposable" | flags], else: flags
    flags = if Map.get(details, "spam", false), do: ["Spam" | flags], else: flags

    flag_str = if Enum.empty?(flags), do: "", else: " [#{Enum.join(flags, ", ")}]"

    """
    Reputation: #{String.capitalize(reputation)}#{flag_str}
    Profiles: #{if Enum.empty?(profiles), do: "None", else: Enum.join(profiles, ", ")}
    """
    |> String.trim()
  end

  # ============================================================================
  # Validation
  # ============================================================================

  @spec valid_email?(String.t()) :: boolean()
  defp valid_email?(string) do
    String.match?(string, ~r/^[^\s@]+@[^\s@]+\.[^\s@]+$/)
  end

  @spec mask_email(String.t()) :: String.t()
  defp mask_email(email) do
    case String.split(email, "@") do
      [local, domain] when byte_size(local) > 2 ->
        "#{String.first(local)}***#{String.last(local)}@#{domain}"

      _ ->
        "***@***"
    end
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_telemetry(term(), integer()) :: :ok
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
      %{provider: :emailrep, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
