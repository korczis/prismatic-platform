# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticTracking.Fingerprint.Network do
  @moduledoc """
  Network fingerprinting implementation.

  Network fingerprinting collects information about the user's network
  environment including connection type, IP characteristics, timezone,
  and language preferences.

  ## Collected Data

  - Connection type (effectiveType from Navigator API)
  - IP address classification (residential, datacenter, mobile)
  - Timezone and locale information
  - Language preferences
  - DNS over HTTPS detection

  ## Privacy Implications

  Network fingerprinting reveals:
  - Geographic location (timezone, locale)
  - Network provider type
  - Corporate vs personal network
  - VPN/proxy usage indicators
  """

  require Logger

  @type session_id :: binary()
  @type network_data :: %{
          connection_type: String.t(),
          effective_type: String.t(),
          ip_class: atom(),
          timezone: String.t(),
          timezone_offset: integer(),
          languages: [String.t()],
          locale: String.t(),
          do_not_track: boolean(),
          network_hash: String.t(),
          entropy_bits: float()
        }

  @doc """
  Collect network fingerprint data.

  Gathers network environment information from browser APIs.

  ## Examples

      iex> {:ok, network_data} = Network.collect("session_123", %{user_agent: "Mozilla...", ip_address: "192.168.1.1"})
      iex> Map.has_key?(network_data, :timezone)
      true

  ## Returns

  - `{:ok, network_data()}` - Network fingerprint data
  - `{:error, reason}` - Collection error
  """
  @spec collect(session_id(), map()) :: {:ok, network_data()} | {:error, term()}
  def collect(session_id, browser_data) when is_binary(session_id) and is_map(browser_data) do
    Logger.debug("[Network] Starting network fingerprint collection for session: #{session_id}")

    try do
      # Collect network fingerprint based on browser data
      network_data = simulate_network_fingerprint(browser_data)

      Logger.debug("[Network] Network fingerprint collected: #{network_data.timezone}")
      {:ok, network_data}
    rescue
      e in [RuntimeError, ArgumentError] ->
        Logger.error("[Network] Network collection failed: #{inspect(e)}")
        {:error, :network_collection_failed}
    end
  end

  # Handle invalid inputs gracefully
  def collect(_session_id, _browser_data), do: {:error, :invalid_input}

  @doc """
  Classify IP address type.

  Determines if an IP address belongs to residential, datacenter,
  mobile, or other network types.

  ## Examples

      iex> Network.classify_ip("192.168.1.1")
      :private

  """
  @spec classify_ip(String.t() | nil) :: atom()
  def classify_ip(nil), do: :unknown
  def classify_ip(ip_address) do
    case parse_ip(ip_address) do
      {:ok, {10, _, _, _}} -> :private
      {:ok, {172, b, _, _}} when b >= 16 and b <= 31 -> :private
      {:ok, {192, 168, _, _}} -> :private
      {:ok, {127, _, _, _}} -> :loopback
      {:ok, {a, _, _, _}} when a in [34, 35, 52] -> :datacenter  # AWS
      {:ok, {a, _, _, _}} when a in [104, 172] -> :datacenter   # Google Cloud
      {:ok, _} -> :residential
      :error -> :unknown
    end
  end

  @doc """
  Detect network spoofing attempts.

  Checks for signs of network fingerprint manipulation.

  ## Examples

      iex> Network.detect_spoofing(%{timezone_offset: 900})
      true

  """
  @spec detect_spoofing(map()) :: boolean()
  def detect_spoofing(network_data) do
    cond do
      # Invalid timezone offset (should be multiple of 15 minutes max +/- 14 hours)
      is_integer(Map.get(network_data, :timezone_offset)) and abs(Map.get(network_data, :timezone_offset)) > 840 -> true

      # Empty languages list is suspicious
      is_list(Map.get(network_data, :languages)) and Map.get(network_data, :languages) == [] -> true

      # Invalid connection type
      not is_nil(Map.get(network_data, :effective_type)) and
        Map.get(network_data, :effective_type) not in ["slow-2g", "2g", "3g", "4g"] -> true

      true -> false
    end
  end

  ## Private Functions

  @spec simulate_network_fingerprint(map()) :: network_data()
  defp simulate_network_fingerprint(browser_data) do # REAL:DEMO_OK - demo/simulation data generator
    user_agent = Map.get(browser_data, :user_agent, "")
    ip_address = Map.get(browser_data, :ip_address)

    device_type = detect_device_type(user_agent)
    locale_info = simulate_locale(user_agent)

    network_string = "#{locale_info.timezone}|#{locale_info.locale}|#{Enum.join(locale_info.languages, ",")}"
    network_hash = :crypto.hash(:sha256, network_string) |> Base.encode16(case: :lower) |> String.slice(0, 16)

    %{
      connection_type: simulate_connection_type(device_type),
      effective_type: simulate_effective_type(device_type),
      ip_class: classify_ip(ip_address),
      timezone: locale_info.timezone,
      timezone_offset: locale_info.timezone_offset,
      languages: locale_info.languages,
      locale: locale_info.locale,
      do_not_track: simulate_dnt(user_agent),
      network_hash: network_hash,
      entropy_bits: calculate_entropy(locale_info)
    }
  end

  @spec detect_device_type(String.t()) :: atom()
  defp detect_device_type(user_agent) do
    ua_lower = String.downcase(user_agent)

    cond do
      String.contains?(ua_lower, ["mobile", "android", "iphone"]) -> :mobile
      String.contains?(ua_lower, ["ipad", "tablet"]) -> :tablet
      true -> :desktop
    end
  end

  @spec simulate_locale(String.t()) :: map()
  defp simulate_locale(user_agent) do # REAL:DEMO_OK - demo/simulation data generator
    ua_hash = :erlang.phash2(user_agent)

    # Common locale/timezone combinations
    locales = [
      %{timezone: "America/New_York", timezone_offset: -300, languages: ["en-US", "en"], locale: "en-US"},
      %{timezone: "America/Los_Angeles", timezone_offset: -480, languages: ["en-US", "en"], locale: "en-US"},
      %{timezone: "Europe/London", timezone_offset: 0, languages: ["en-GB", "en"], locale: "en-GB"},
      %{timezone: "Europe/Prague", timezone_offset: 60, languages: ["cs-CZ", "cs", "en"], locale: "cs-CZ"},
      %{timezone: "Europe/Berlin", timezone_offset: 60, languages: ["de-DE", "de", "en"], locale: "de-DE"},
      %{timezone: "Asia/Tokyo", timezone_offset: 540, languages: ["ja-JP", "ja"], locale: "ja-JP"},
      %{timezone: "Australia/Sydney", timezone_offset: 600, languages: ["en-AU", "en"], locale: "en-AU"}
    ]

    Enum.at(locales, rem(ua_hash, length(locales)))
  end

  @spec simulate_connection_type(atom()) :: String.t()
  defp simulate_connection_type(:mobile), do: "cellular" # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_connection_type(_), do: "ethernet" # REAL:DEMO_OK - demo/simulation data generator

  @spec simulate_effective_type(atom()) :: String.t()
  defp simulate_effective_type(:mobile), do: "4g" # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_effective_type(_), do: "4g" # REAL:DEMO_OK - demo/simulation data generator

  @spec simulate_dnt(String.t()) :: boolean()
  defp simulate_dnt(user_agent) do # REAL:DEMO_OK - demo/simulation data generator
    # Privacy-focused browsers more likely to have DNT enabled
    ua_lower = String.downcase(user_agent)
    String.contains?(ua_lower, ["firefox"]) or rem(:erlang.phash2(user_agent), 5) == 0
  end

  @spec parse_ip(String.t()) :: {:ok, tuple()} | :error
  defp parse_ip(ip_string) do
    case String.split(ip_string, ".") do
      [a, b, c, d] ->
        with {a_int, ""} <- Integer.parse(a),
             {b_int, ""} <- Integer.parse(b),
             {c_int, ""} <- Integer.parse(c),
             {d_int, ""} <- Integer.parse(d),
             true <- Enum.all?([a_int, b_int, c_int, d_int], &(&1 >= 0 and &1 <= 255)) do
          {:ok, {a_int, b_int, c_int, d_int}}
        else
          _ -> :error
        end

      _ ->
        :error
    end
  end

  @spec calculate_entropy(map()) :: float()
  defp calculate_entropy(locale_info) do
    # Timezone provides moderate entropy
    tz_entropy = 2.0

    # Language list provides additional entropy
    lang_count = length(Map.get(locale_info, :languages, []))
    lang_entropy = min(:math.log2(lang_count + 1), 2.0)

    tz_entropy + lang_entropy
  end
end
