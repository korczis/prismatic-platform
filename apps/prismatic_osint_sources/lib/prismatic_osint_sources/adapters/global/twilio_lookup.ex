defmodule PrismaticOsintSources.Adapters.Global.TwilioLookup do
  @moduledoc """
  Twilio Lookup OSINT adapter for phone number intelligence.

  Twilio Lookup provides carrier information, caller name,
  and phone number type detection.

  ## Features

  - **Carrier Info**: Network operator data
  - **Caller Name**: CNAM lookup
  - **Line Type**: Mobile, landline, VoIP
  - **Portability**: Number porting status
  - **Formatting**: E.164 standardization

  ## API Documentation

  - https://www.twilio.com/docs/lookup/api
  - Rate Limits: Based on account

  ## Usage

      {:ok, state} = TwilioLookup.init(account_sid: "sid", auth_token: "token")
      {:ok, findings} = TwilioLookup.run("+14158586273", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          account_sid: String.t(),
          auth_token: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://lookups.twilio.com/v1"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :twilio_lookup

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.TwilioLookup.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.TwilioLookup.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.TwilioLookup.init([])
    result
  """
  def init(opts) do
    account_sid = Keyword.get(opts, :account_sid) || System.get_env("TWILIO_ACCOUNT_SID")
    auth_token = Keyword.get(opts, :auth_token) || System.get_env("TWILIO_AUTH_TOKEN")

    cond do
      is_nil(account_sid) or account_sid == "" ->
        {:error, :missing_account_sid}

      is_nil(auth_token) or auth_token == "" ->
        {:error, :missing_auth_token}

      true ->
        {:ok,
         %{
           account_sid: account_sid,
           auth_token: auth_token,
           base_url: Keyword.get(opts, :base_url, @default_base_url),
           timeout: Keyword.get(opts, :timeout, @default_timeout)
         }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.TwilioLookup.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TwilioLookup.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TwilioLookup.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("twilio_lookup"),
           {:ok, phone} <- parse_subject(subject),
           {:ok, data} <- lookup_phone(phone, state) do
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
  Lookup phone number with carrier info.
  """
  @spec lookup_phone(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes lookup phone.

    iex> PrismaticOsintSources.Adapters.Global.TwilioLookup.lookup_phone(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TwilioLookup.lookup_phone(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.TwilioLookup.lookup_phone(arg_3, %{})
    result
  """
  def lookup_phone(phone, state) do
    encoded_phone = URI.encode(phone)
    url = "#{state.base_url}/PhoneNumbers/#{encoded_phone}?Type=carrier&Type=caller-name"
    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    auth = Base.encode64("#{state.account_sid}:#{state.auth_token}")

    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"Authorization", String.to_charlist("Basic #{auth}")},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 404, _}, _, _}} ->
        {:error, :not_found}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("Twilio Lookup API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Twilio Lookup HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    # Ensure E.164 format
    phone =
      if String.starts_with?(subject, "+") do
        subject
      else
        "+" <> String.replace(subject, ~r/[^\d]/, "")
      end

    {:ok, phone}
  end

  defp parse_subject(%{phone: phone}), do: parse_subject(phone)
  defp parse_subject(%{number: number}), do: parse_subject(number)
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(phone, data) do
    phone_number = Map.get(data, "phone_number")
    national_format = Map.get(data, "national_format")
    country_code = Map.get(data, "country_code")

    carrier = Map.get(data, "carrier") || %{}
    carrier_name = Map.get(carrier, "name")
    carrier_type = Map.get(carrier, "type")
    mobile_country_code = Map.get(carrier, "mobile_country_code")
    mobile_network_code = Map.get(carrier, "mobile_network_code")

    caller_name = Map.get(data, "caller_name") || %{}
    caller_name_value = Map.get(caller_name, "caller_name")
    caller_type = Map.get(caller_name, "caller_type")

    [
      Finding.new(
        title: "Twilio: #{phone_number || phone} - #{carrier_name || "Unknown carrier"}",
        snippet:
          build_snippet(phone_number, carrier_name, carrier_type, caller_name_value, country_code),
        category: :identity,
        risk_level: assess_risk(carrier_type),
        confidence: 0.95,
        source_type: :tech_analysis,
        source_ref: "https://www.twilio.com/lookup",
        metadata: %{
          provider: "twilio_lookup",
          input_number: phone,
          phone_number: phone_number,
          national_format: national_format,
          country_code: country_code,
          carrier_name: carrier_name,
          carrier_type: carrier_type,
          mobile_country_code: mobile_country_code,
          mobile_network_code: mobile_network_code,
          caller_name: caller_name_value,
          caller_type: caller_type,
          url: Map.get(data, "url")
        }
      )
    ]
  end

  @spec build_snippet(
          String.t() | nil,
          String.t() | nil,
          String.t() | nil,
          String.t() | nil,
          String.t() | nil
        ) ::
          String.t()
  defp build_snippet(phone, carrier, type, caller_name, country) do
    type_emoji =
      case type do
        "mobile" -> "📱"
        "landline" -> "☎️"
        "voip" -> "💻"
        _ -> "📞"
      end

    caller_str = if caller_name, do: "Name: #{caller_name}", else: "Name: Unknown"

    """
    #{type_emoji} #{phone || "Unknown"} (#{country || "??"})
    Carrier: #{carrier || "Unknown"} (#{type || "Unknown"})
    #{caller_str}
    """
    |> String.trim()
  end

  @spec assess_risk(String.t() | nil) :: atom()
  defp assess_risk("voip"), do: :medium
  defp assess_risk(_), do: :low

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
      %{provider: :twilio_lookup, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
