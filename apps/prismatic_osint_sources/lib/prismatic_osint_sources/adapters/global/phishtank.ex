defmodule PrismaticOsintSources.Adapters.Global.PhishTank do
  @moduledoc """
  PhishTank OSINT adapter for phishing URL detection.

  PhishTank is a free community site where anyone can submit, verify, track
  and share phishing data. It's operated by Cisco Talos Intelligence Group.

  ## Features

  - **URL Check**: Check if a URL is a known phishing site
  - **Phish Details**: Get details about reported phishing sites
  - **Database Access**: Access to phishing database

  ## API Documentation

  - https://phishtank.org/api_info.php
  - Rate Limits: No official limit, but rate limiting recommended

  ## Usage

      {:ok, state} = PhishTank.init(api_key: "***REMOVED***")
      {:ok, findings} = PhishTank.run("http://suspicious-site.com", state)

  """

  use PrismaticOsintCore.Tool

  register_tool(%{
    slug: "global-phishtank",
    name: "PhishTank",
    description: "Community-driven phishing URL verification database",
    category: :global,
    api_style: :provider,
    input_fields: [
      %{
        name: :query,
        type: :url,
        label: "URL",
        required: true,
        placeholder: "https://suspicious-site.com"
      }
    ],
    requires_auth: false,
    auth_env_var: nil,
    tags: ["global", "phishing", "url", "phishtank", "verification"]
  })

  @behaviour PrismaticOsintCore.Behaviours.Provider

  use PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  alias PrismaticOsintCore.Schemas.Finding

  require Logger

  @type state :: %{
          api_key: String.t() | nil,
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://checkurl.phishtank.com/checkurl/"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :phishtank

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("PHISHTANK_API_KEY")

    {:ok,
     %{
       api_key: api_key,
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("phishtank"),
           {:ok, url} <- extract_url(subject),
           {:ok, data} <- check_url(url, state) do
        findings = build_findings(url, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # URL Check
  # ============================================================================

  @spec check_url(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp check_url(url, state) do
    # PhishTank uses POST with URL-encoded data
    encoded_url = Base.encode64(url)

    body =
      if state.api_key do
        "format=json&url=#{URI.encode_www_form(encoded_url)}&app_key=#{state.api_key}"
      else
        "format=json&url=#{URI.encode_www_form(encoded_url)}"
      end

    headers = [
      {"Content-Type", "application/x-www-form-urlencoded"},
      {"User-Agent", "phishtank/PrismaticOSINT"}
    ]

    case :httpc.request(
           :post,
           {String.to_charlist(state.base_url), headers, ~c"application/x-www-form-urlencoded",
            String.to_charlist(body)},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, response_body}} ->
        data = Jason.decode!(List.to_string(response_body))

        if Map.get(data, "meta", %{}) |> Map.get("status") == "success" do
          {:ok, Map.get(data, "results", %{})}
        else
          {:error, Map.get(data, "errortext", "Unknown error")}
        end

      {:ok, {{_, 509, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("PhishTank API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("PhishTank HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Extraction
  # ============================================================================

  @spec extract_url(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp extract_url(subject) when is_binary(subject) do
    if valid_url?(subject) do
      {:ok, subject}
    else
      # Try to construct URL from domain
      if valid_domain?(subject) do
        {:ok, "http://#{subject}"}
      else
        {:error, :invalid_url}
      end
    end
  end

  defp extract_url(%{url: url}), do: {:ok, url}
  defp extract_url(%{domain: domain}), do: {:ok, "http://#{domain}"}
  defp extract_url(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(url, data) do
    in_database = Map.get(data, "in_database", false)
    phish_detail_page = Map.get(data, "phish_detail_page")

    if in_database do
      verified = Map.get(data, "verified", false)
      verified_at = Map.get(data, "verified_at")
      valid = Map.get(data, "valid", false)
      phish_id = Map.get(data, "phish_id")

      risk_level =
        cond do
          valid and verified -> :critical
          valid -> :high
          verified -> :medium
          true -> :low
        end

      [
        Finding.new(
          title: "PhishTank: PHISHING DETECTED - #{truncate_url(url)}",
          snippet: build_snippet(data),
          category: :technical,
          risk_level: risk_level,
          confidence: calculate_confidence(verified, valid),
          source_type: :tech_analysis,
          source_ref: phish_detail_page || "https://phishtank.org",
          metadata: %{
            provider: "phishtank",
            url: url,
            phish_id: phish_id,
            in_database: true,
            verified: verified,
            verified_at: verified_at,
            valid: valid,
            looking_for_type: Map.get(data, "looking_for_type"),
            target: Map.get(data, "target"),
            submission_time: Map.get(data, "submission_time"),
            phish_detail_url: phish_detail_page
          }
        )
      ]
    else
      [
        Finding.new(
          title: "PhishTank: No Phishing Record - #{truncate_url(url)}",
          snippet:
            "URL not found in PhishTank database. This does not guarantee the URL is safe.",
          category: :technical,
          risk_level: :low,
          confidence: 0.70,
          source_type: :tech_analysis,
          source_ref: "https://phishtank.org",
          metadata: %{
            provider: "phishtank",
            url: url,
            in_database: false
          }
        )
      ]
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  @spec build_snippet(map()) :: String.t()
  defp build_snippet(data) do
    verified = Map.get(data, "verified", false)
    valid = Map.get(data, "valid", false)
    target = Map.get(data, "target", "Unknown")
    submission_time = Map.get(data, "submission_time", "Unknown")

    status =
      cond do
        valid and verified -> "CONFIRMED PHISHING"
        valid -> "ACTIVE PHISHING"
        verified -> "VERIFIED SUBMISSION"
        true -> "REPORTED"
      end

    """
    Status: #{status}
    Target: #{target}
    Submitted: #{submission_time}
    Verified: #{if verified, do: "Yes", else: "No"}
    """
    |> String.trim()
  end

  @spec calculate_confidence(boolean(), boolean()) :: float()
  defp calculate_confidence(verified, valid) do
    cond do
      valid and verified -> 0.99
      valid -> 0.95
      verified -> 0.85
      true -> 0.70
    end
  end

  @spec truncate_url(String.t()) :: String.t()
  defp truncate_url(url) do
    if String.length(url) > 50 do
      String.slice(url, 0, 50) <> "..."
    else
      url
    end
  end

  @spec valid_url?(String.t()) :: boolean()
  defp valid_url?(string) do
    String.starts_with?(string, "http://") or String.starts_with?(string, "https://")
  end

  @spec valid_domain?(String.t()) :: boolean()
  defp valid_domain?(string) do
    String.match?(string, ~r/^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?\.[a-zA-Z]{2,}/)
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
      %{provider: :phishtank, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
