defmodule PrismaticOsintSources.Adapters.Global.Numverify do
  @moduledoc """
  Numverify OSINT adapter for phone number intelligence.

  Numverify provides phone number validation and lookup
  including carrier detection and location data.

  ## Features

  - **Validation**: Verify phone number format
  - **Carrier Lookup**: Mobile/landline detection
  - **Location**: Country, region, city
  - **Line Type**: Mobile, landline, VoIP
  - **Country Codes**: International format parsing

  ## API Documentation

  - https://numverify.com/documentation
  - Rate Limits: Based on subscription

  ## Usage

      {:ok, state} = Numverify.init(api_key: "your-key")
      {:ok, findings} = Numverify.run("+14158586273", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "http://apilayer.net/api"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :numverify

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.Numverify.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Numverify.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.Numverify.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("NUMVERIFY_API_KEY")

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      {:ok,
       %{
         api_key: api_key,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.Numverify.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Numverify.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.Numverify.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("numverify"),
           {:ok, phone} <- parse_subject(subject),
           {:ok, data} <- validate_phone(phone, state) do
        findings = build_findings(phone, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Validate and lookup phone number.
  """
  @spec validate_phone(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Validates phone given phone and given state.

    iex> PrismaticOsintSources.Adapters.Global.Numverify.validate_phone(arg_1, %{})
    {:ok, validated}

    iex> PrismaticOsintSources.Adapters.Global.Numverify.validate_phone(arg_2, %{})
    {:ok, validated}

    iex> PrismaticOsintSources.Adapters.Global.Numverify.validate_phone(arg_3, %{})
    {:ok, validated}
  """
  def validate_phone(phone, state) do
    clean_phone = String.replace(phone, ~r/[^\d+]/, "")
    url = "#{state.base_url}/validate?access_key=#{state.api_key}&number=#{clean_phone}"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        parsed = Jason.decode!(List.to_string(body))

        if Map.get(parsed, "success") == false do
          {:error, Map.get(parsed, "error")}
        else
          {:ok, parsed}
        end

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Numverify API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Numverify HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    {:ok, subject}
  end

  defp parse_subject(%{phone: phone}), do: {:ok, phone}
  defp parse_subject(%{number: number}), do: {:ok, number}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(phone, data) do
    valid = Map.get(data, "valid", false)
    number = Map.get(data, "number")
    local_format = Map.get(data, "local_format")
    international_format = Map.get(data, "international_format")
    country_prefix = Map.get(data, "country_prefix")
    country_code = Map.get(data, "country_code")
    country_name = Map.get(data, "country_name")
    location = Map.get(data, "location")
    carrier = Map.get(data, "carrier")
    line_type = Map.get(data, "line_type")

    [
      Finding.new(
        title:
          "Numverify: #{international_format || phone} - #{if valid, do: "Valid", else: "Invalid"}",
        snippet: build_snippet(valid, country_name, location, carrier, line_type),
        category: :identity,
        risk_level: :low,
        confidence: 0.90,
        source_type: :tech_analysis,
        source_ref: "https://numverify.com/",
        metadata: %{
          provider: "numverify",
          input_number: phone,
          valid: valid,
          number: number,
          local_format: local_format,
          international_format: international_format,
          country_prefix: country_prefix,
          country_code: country_code,
          country_name: country_name,
          location: location,
          carrier: carrier,
          line_type: line_type
        }
      )
    ]
  end

  @spec build_snippet(
          boolean(),
          String.t() | nil,
          String.t() | nil,
          String.t() | nil,
          String.t() | nil
        ) ::
          String.t()
  defp build_snippet(false, _country, _location, _carrier, _type) do
    "❌ Invalid phone number"
  end

  defp build_snippet(true, country, location, carrier, line_type) do
    loc_str = [location, country] |> Enum.filter(& &1) |> Enum.join(", ")
    carrier_str = carrier || "Unknown carrier"
    type_str = line_type || "Unknown type"

    """
    ✅ Valid phone number
    Location: #{loc_str}
    Carrier: #{carrier_str} (#{type_str})
    """
    |> String.trim()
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
      %{provider: :numverify, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
