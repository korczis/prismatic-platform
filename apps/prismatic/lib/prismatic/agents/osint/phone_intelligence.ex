defmodule Prismatic.Agents.Osint.PhoneIntelligence do
  @moduledoc """
  Phone number intelligence OSINT agent.

  Analyzes phone numbers to extract intelligence including:
  - Country and carrier detection
  - Number format validation
  - Type detection (mobile, landline, VoIP)
  - Risk assessment based on number characteristics

  ## Data Sources

  - Local libphonenumber-style validation
  - Country code database
  - Carrier identification patterns

  ## Examples

      # Execute phone intelligence
      {:ok, result} = PhoneIntelligence.execute("+420777123456", %{})
  """

  require Logger

  @type phone :: String.t()
  @type params :: map()
  @type result :: {:ok, map()} | {:error, term()}

  # Country codes for major regions
  @country_codes %{
    "1" => %{country: "US/CA", name: "United States/Canada"},
    "7" => %{country: "RU", name: "Russia"},
    "20" => %{country: "EG", name: "Egypt"},
    "27" => %{country: "ZA", name: "South Africa"},
    "30" => %{country: "GR", name: "Greece"},
    "31" => %{country: "NL", name: "Netherlands"},
    "32" => %{country: "BE", name: "Belgium"},
    "33" => %{country: "FR", name: "France"},
    "34" => %{country: "ES", name: "Spain"},
    "36" => %{country: "HU", name: "Hungary"},
    "39" => %{country: "IT", name: "Italy"},
    "40" => %{country: "RO", name: "Romania"},
    "41" => %{country: "CH", name: "Switzerland"},
    "43" => %{country: "AT", name: "Austria"},
    "44" => %{country: "GB", name: "United Kingdom"},
    "45" => %{country: "DK", name: "Denmark"},
    "46" => %{country: "SE", name: "Sweden"},
    "47" => %{country: "NO", name: "Norway"},
    "48" => %{country: "PL", name: "Poland"},
    "49" => %{country: "DE", name: "Germany"},
    "351" => %{country: "PT", name: "Portugal"},
    "352" => %{country: "LU", name: "Luxembourg"},
    "353" => %{country: "IE", name: "Ireland"},
    "358" => %{country: "FI", name: "Finland"},
    "380" => %{country: "UA", name: "Ukraine"},
    "420" => %{country: "CZ", name: "Czech Republic"},
    "421" => %{country: "SK", name: "Slovakia"},
    "852" => %{country: "HK", name: "Hong Kong"},
    "81" => %{country: "JP", name: "Japan"},
    "82" => %{country: "KR", name: "South Korea"},
    "86" => %{country: "CN", name: "China"},
    "91" => %{country: "IN", name: "India"},
    "61" => %{country: "AU", name: "Australia"},
    "64" => %{country: "NZ", name: "New Zealand"}
  }

  # Czech mobile carrier prefixes
  @czech_carriers %{
    "601" => "T-Mobile",
    "602" => "T-Mobile",
    "603" => "T-Mobile",
    "604" => "T-Mobile",
    "605" => "T-Mobile",
    "606" => "T-Mobile",
    "607" => "T-Mobile",
    "608" => "T-Mobile",
    "702" => "T-Mobile",
    "703" => "T-Mobile",
    "720" => "O2",
    "721" => "O2",
    "722" => "O2",
    "723" => "O2",
    "724" => "O2",
    "725" => "O2",
    "726" => "O2",
    "727" => "O2",
    "728" => "O2",
    "729" => "O2",
    "730" => "Vodafone",
    "731" => "Vodafone",
    "732" => "Vodafone",
    "733" => "Vodafone",
    "734" => "Vodafone",
    "735" => "Vodafone",
    "736" => "Vodafone",
    "737" => "Vodafone",
    "770" => "O2",
    "771" => "O2",
    "772" => "O2",
    "773" => "O2",
    "774" => "O2",
    "775" => "O2",
    "776" => "O2",
    "777" => "O2",
    "778" => "O2",
    "779" => "O2",
    "790" => "Vodafone",
    "791" => "Vodafone",
    "792" => "Vodafone",
    "793" => "Vodafone",
    "794" => "Vodafone",
    "795" => "Vodafone",
    "796" => "Vodafone",
    "797" => "Vodafone",
    "798" => "Vodafone",
    "799" => "Vodafone"
  }

  @doc """
  Check if phone intelligence is configured.

  Always returns true as local validation doesn't require API keys.
  """
  @spec configured?() :: boolean()
  def configured?, do: true

  @doc """
  Execute phone number intelligence gathering.

  ## Parameters

    - `phone` - Phone number (with or without country code)
    - `params` - Additional parameters

  ## Returns

    - `{:ok, result}` - Phone intelligence data
    - `{:error, reason}` - Error on failure
  """
  @spec execute(phone(), params()) :: result()
  def execute(phone, _params) when is_binary(phone) do
    Logger.info("Executing phone intelligence for: #{phone}")

    # Normalize the phone number
    normalized = normalize_phone(phone)

    # Validate format
    unless valid_phone_format?(normalized) do
      return_invalid_phone(phone)
    else
      # Extract intelligence
      country_info = detect_country(normalized)
      carrier_info = detect_carrier(normalized, country_info)
      phone_type = detect_phone_type(normalized, country_info)
      risk_assessment = assess_phone_risk(normalized, country_info, phone_type)

      build_response(phone, normalized, country_info, carrier_info, phone_type, risk_assessment)
    end
  rescue
    error ->
      Logger.error("Phone intelligence failed: #{inspect(error)}")
      {:error, {:phone_intelligence_failed, error}}
  end

  def execute(_phone, _params) do
    {:error, :invalid_phone}
  end

  # Private functions

  @spec normalize_phone(String.t()) :: String.t()
  defp normalize_phone(phone) do
    phone
    |> String.replace(~r/[\s\-\(\)\.]+/, "")
    |> String.replace(~r/^00/, "+")
    |> (fn
          "+" <> rest -> "+" <> rest
          rest -> rest
        end).()
  end

  @spec valid_phone_format?(String.t()) :: boolean()
  defp valid_phone_format?(phone) do
    # Basic validation: at least 6 digits, max 15
    digits = String.replace(phone, ~r/[^\d]/, "")
    len = String.length(digits)
    len >= 6 and len <= 15
  end

  @spec return_invalid_phone(String.t()) :: result()
  defp return_invalid_phone(phone) do
    {:ok,
     %{
       agent_id: "phone_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: 0.1,
       data: %{
         phone: phone,
         valid_format: false,
         error: "Invalid phone number format"
       },
       source: "phone_intelligence",
       metadata: %{
         real_data: true,
         error: "invalid_format",
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec detect_country(String.t()) :: map()
  defp detect_country(phone) do
    # Remove leading + if present
    digits = String.replace(phone, ~r/^\+/, "")

    # Try to match country code (longest match first)
    country_info =
      @country_codes
      |> Enum.filter(fn {code, _info} ->
        String.starts_with?(digits, code)
      end)
      |> Enum.sort_by(fn {code, _} -> -String.length(code) end)
      |> List.first()

    case country_info do
      {code, info} ->
        national_number = String.replace_prefix(digits, code, "")

        Map.merge(info, %{
          country_code: code,
          national_number: national_number,
          international_format: "+#{code} #{format_national(national_number, info.country)}"
        })

      nil ->
        %{
          country: "Unknown",
          name: "Unknown",
          country_code: nil,
          national_number: digits,
          international_format: phone
        }
    end
  end

  @spec format_national(String.t(), String.t()) :: String.t()
  defp format_national(number, "CZ") when byte_size(number) == 9 do
    # Czech format: XXX XXX XXX
    <<a::binary-size(3), b::binary-size(3), c::binary-size(3)>> = number
    "#{a} #{b} #{c}"
  end

  defp format_national(number, _country) do
    number
  end

  @spec detect_carrier(String.t(), map()) :: map()
  defp detect_carrier(_phone, %{country: "CZ", national_number: national}) do
    prefix = String.slice(national, 0, 3)

    case Map.get(@czech_carriers, prefix) do
      nil ->
        %{carrier: "Unknown", type: detect_line_type_cz(prefix)}

      carrier ->
        %{carrier: carrier, type: "mobile"}
    end
  end

  defp detect_carrier(_phone, _country_info) do
    %{carrier: "Unknown", type: "unknown"}
  end

  @spec detect_line_type_cz(String.t()) :: String.t()
  defp detect_line_type_cz(prefix) do
    cond do
      prefix in ~w(601 602 603 604 605 606 607 608 702 703 720 721 722 723 724 725 726 727 728 729 730 731 732 733 734 735 736 737 770 771 772 773 774 775 776 777 778 779 790 791 792 793 794 795 796 797 798 799) ->
        "mobile"

      String.starts_with?(prefix, "2") ->
        "landline"

      String.starts_with?(prefix, "3") or String.starts_with?(prefix, "4") or
          String.starts_with?(prefix, "5") ->
        "landline"

      String.starts_with?(prefix, "8") ->
        "toll_free"

      String.starts_with?(prefix, "9") and not String.starts_with?(prefix, "910") ->
        "premium"

      String.starts_with?(prefix, "910") ->
        "voip"

      true ->
        "unknown"
    end
  end

  @spec detect_phone_type(String.t(), map()) :: String.t()
  defp detect_phone_type(_phone, %{country: "CZ", national_number: national}) do
    detect_line_type_cz(String.slice(national, 0, 3))
  end

  defp detect_phone_type(_phone, _country_info) do
    "unknown"
  end

  @spec assess_phone_risk(String.t(), map(), String.t()) :: map()
  defp assess_phone_risk(_phone, country_info, phone_type) do
    risk_factors = []

    # Unknown country is higher risk
    risk_factors =
      if country_info.country == "Unknown",
        do: ["Unknown country origin" | risk_factors],
        else: risk_factors

    # Premium numbers can be used for fraud
    risk_factors =
      if phone_type == "premium",
        do: ["Premium rate number" | risk_factors],
        else: risk_factors

    # VoIP numbers are easier to spoof
    risk_factors =
      if phone_type == "voip",
        do: ["VoIP number - easier to spoof" | risk_factors],
        else: risk_factors

    risk_factors_count = Enum.count(risk_factors)

    risk_level =
      cond do
        risk_factors_count >= 2 -> "high"
        risk_factors_count == 1 -> "medium"
        true -> "low"
      end

    risk_score =
      cond do
        risk_level == "high" -> 0.7
        risk_level == "medium" -> 0.4
        true -> 0.15
      end

    %{
      level: risk_level,
      score: risk_score,
      factors: risk_factors
    }
  end

  @spec build_response(String.t(), String.t(), map(), map(), String.t(), map()) :: result()
  defp build_response(original, normalized, country_info, carrier_info, phone_type, risk) do
    confidence = calculate_confidence(country_info, carrier_info, phone_type)

    {:ok,
     %{
       agent_id: "phone_intelligence_specialist",
       artifact_type: :osint_data,
       confidence: confidence,
       data: %{
         phone: original,
         normalized: normalized,
         valid_format: true,
         country: country_info.country,
         country_name: country_info.name,
         country_code: country_info.country_code,
         national_number: country_info.national_number,
         international_format: country_info.international_format,
         carrier: carrier_info.carrier,
         phone_type: phone_type,
         risk_assessment: risk
       },
       source: "phone_intelligence",
       metadata: %{
         real_data: true,
         analysis_type: "local_validation",
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }
     }}
  end

  @spec calculate_confidence(map(), map(), String.t()) :: float()
  defp calculate_confidence(country_info, carrier_info, phone_type) do
    scores = [
      if(country_info.country != "Unknown", do: 0.4, else: 0),
      if(carrier_info.carrier != "Unknown", do: 0.3, else: 0),
      if(phone_type != "unknown", do: 0.2, else: 0),
      # Base score for valid format
      0.1
    ]

    Enum.sum(scores) |> Float.round(2)
  end
end
