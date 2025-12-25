defmodule PrismaticVisitorIntelligence.Compliance.DecisionEngine do
  @moduledoc """
  GDPR/CCPA compliance decision engine.

  Evaluates visitor consent and determines what data processing is allowed.

  ## Decision Flow

  1. Check Do Not Track (DNT) header
  2. Check Global Privacy Control (GPC)
  3. Check visitor consent preferences
  4. Apply regional regulations (GDPR, CCPA)
  5. Return allowed processing types

  ## Processing Types

  - `:essential` - Required for basic functionality
  - `:analytics` - Anonymous analytics (requires consent in GDPR)
  - `:enrichment` - IP/company enrichment (requires consent)
  - `:marketing` - Marketing/personalization (requires explicit consent)
  """

  require Logger

  alias PrismaticVisitorIntelligence.Compliance.ConsentManager
  alias PrismaticVisitorIntelligence.Schemas.ComplianceConsent

  @type processing_type :: :essential | :analytics | :enrichment | :marketing
  @type decision :: :allowed | :denied | :limited

  # GDPR regions (EU + EEA + UK + Switzerland)
  @gdpr_regions ~w(AT BE BG HR CY CZ DK EE FI FR DE GR HU IE IT LV LT LU MT NL PL PT RO SK SI ES SE IS LI NO GB CH)

  @type decision_result :: %{
          decision: decision(),
          allowed_processing: [processing_type()],
          denied_processing: [processing_type()],
          reason: String.t() | nil,
          applies_gdpr: boolean(),
          applies_ccpa: boolean()
        }

  @doc """
  Check if processing is allowed for a visitor event.

  ## Examples

      {:ok, :allowed} = DecisionEngine.check_consent(%{
        ip_address: "203.0.113.42",
        headers: %{"dnt" => "0"}
      })

      {:error, :no_consent} = DecisionEngine.check_consent(%{
        ip_address: "185.1.2.3",  # EU IP
        headers: %{}
      })

  """
  @spec check_consent(map()) :: {:ok, :allowed} | {:error, atom()}
  def check_consent(event) do
    case evaluate_consent(event) do
      %{decision: :allowed} -> {:ok, :allowed}
      %{decision: :limited} -> {:ok, :allowed}
      %{decision: :denied, reason: reason} -> {:error, reason || :no_consent}
    end
  end

  @doc """
  Full consent evaluation with detailed result.

  ## Examples

      result = DecisionEngine.evaluate_consent(%{
        ip_address: "203.0.113.42",
        headers: %{"dnt" => "0"},
        visitor_fingerprint: "abc123"
      })

  """
  @spec evaluate_consent(map()) :: decision_result()
  def evaluate_consent(event) do
    # Determine applicable regulations
    country_code = get_country_code(event)
    applies_gdpr = is_gdpr_region?(country_code)
    applies_ccpa = is_ccpa_region?(country_code)

    # Check privacy signals
    dnt_enabled = check_dnt_internal(event)
    gpc_enabled = check_gpc_internal(event)

    # If privacy signals are enabled, deny non-essential processing
    if dnt_enabled or gpc_enabled do
      %{
        decision: :limited,
        allowed_processing: [:essential],
        denied_processing: [:analytics, :enrichment, :marketing],
        reason: if(dnt_enabled, do: "DNT enabled", else: "GPC enabled"),
        applies_gdpr: applies_gdpr,
        applies_ccpa: applies_ccpa
      }
    else
      # Check stored consent
      evaluate_stored_consent(event, applies_gdpr, applies_ccpa)
    end
  end

  @doc """
  Check if a specific processing type is allowed.

  ## Examples

      true = DecisionEngine.processing_allowed?(event, :analytics)
      false = DecisionEngine.processing_allowed?(event, :marketing)

  """
  @spec processing_allowed?(map(), processing_type()) :: boolean()
  def processing_allowed?(event, processing_type) do
    result = evaluate_consent(event)
    processing_type in result.allowed_processing
  end

  @doc """
  Get the minimum required consent for a region.

  ## Examples

      [:analytics, :enrichment] = DecisionEngine.required_consent_for_region("DE")
      [] = DecisionEngine.required_consent_for_region("US-TX")

  """
  @spec required_consent_for_region(String.t()) :: [processing_type()]
  def required_consent_for_region(country_code) do
    cond do
      is_gdpr_region?(country_code) ->
        # GDPR requires consent for analytics and enrichment
        [:analytics, :enrichment, :marketing]

      is_ccpa_region?(country_code) ->
        # CCPA allows opt-out model
        [:marketing]

      true ->
        # Other regions - no special requirements
        []
    end
  end

  @doc """
  Check Do Not Track header.

  ## Examples

      {:ok, true} = DecisionEngine.check_dnt(%{"dnt" => "1"})
      {:ok, false} = DecisionEngine.check_dnt(%{"dnt" => "0"})

  """
  @spec check_dnt(map()) :: {:ok, boolean()}
  def check_dnt(headers) when is_map(headers) do
    result = case headers["dnt"] || headers["DNT"] do
      "1" -> true
      _ -> false
    end
    {:ok, result}
  end

  @doc """
  Check Global Privacy Control header.

  ## Examples

      {:ok, true} = DecisionEngine.check_gpc(%{"sec-gpc" => "1"})
      {:ok, false} = DecisionEngine.check_gpc(%{})

  """
  @spec check_gpc(map()) :: {:ok, boolean()}
  def check_gpc(headers) when is_map(headers) do
    result = case headers["sec-gpc"] || headers["Sec-GPC"] do
      "1" -> true
      _ -> false
    end
    {:ok, result}
  end

  @doc """
  Check if a country code is in a GDPR region.

  ## Examples

      true = DecisionEngine.is_gdpr_region?("DE")
      false = DecisionEngine.is_gdpr_region?("US")

  """
  @spec is_gdpr_region?(String.t() | nil) :: boolean()
  def is_gdpr_region?(nil), do: false
  def is_gdpr_region?(code) when is_binary(code) do
    code in @gdpr_regions or String.starts_with?(code, "EU-")
  end

  # Private functions

  defp get_country_code(event) do
    # Try to get country from event metadata or geo lookup
    Map.get(event, :country_code) || get_in(event, [:geo_data, :country_code]) || infer_country_from_ip(Map.get(event, :ip_address))
  end

  defp infer_country_from_ip(_ip_address) do
    # In production, would do GeoIP lookup
    # For now, assume US
    "US"
  end

  defp check_dnt_internal(event) do
    headers = Map.get(event, :headers, %{})
    {:ok, result} = check_dnt(headers)
    result
  end

  defp check_gpc_internal(event) do
    headers = Map.get(event, :headers, %{})
    {:ok, result} = check_gpc(headers)
    result
  end

  defp evaluate_stored_consent(event, applies_gdpr, applies_ccpa) do
    visitor_fingerprint = Map.get(event, :visitor_fingerprint) || generate_fingerprint(event)

    case ConsentManager.get_consent(visitor_fingerprint) do
      {:ok, consent} ->
        build_decision_from_consent(consent, applies_gdpr, applies_ccpa)

      {:error, :not_found} ->
        # No stored consent - apply default based on regulation
        build_default_decision(applies_gdpr, applies_ccpa)
    end
  end

  defp build_decision_from_consent(%ComplianceConsent{} = consent, applies_gdpr, applies_ccpa) do
    allowed = [:essential]

    allowed =
      if ComplianceConsent.analytics_allowed?(consent),
        do: [:analytics | allowed],
        else: allowed

    allowed =
      if ComplianceConsent.enrichment_allowed?(consent),
        do: [:enrichment | allowed],
        else: allowed

    allowed =
      if ComplianceConsent.marketing_allowed?(consent),
        do: [:marketing | allowed],
        else: allowed

    all_types = [:essential, :analytics, :enrichment, :marketing]
    denied = all_types -- allowed

    decision =
      cond do
        length(allowed) == length(all_types) -> :allowed
        length(allowed) > 1 -> :limited
        true -> :denied
      end

    %{
      decision: decision,
      allowed_processing: allowed,
      denied_processing: denied,
      reason: nil,
      applies_gdpr: applies_gdpr,
      applies_ccpa: applies_ccpa
    }
  end

  defp build_decision_from_consent(_, applies_gdpr, applies_ccpa) do
    build_default_decision(applies_gdpr, applies_ccpa)
  end

  defp build_default_decision(applies_gdpr, applies_ccpa) do
    if applies_gdpr do
      # GDPR: Require explicit consent, deny by default
      %{
        decision: :limited,
        allowed_processing: [:essential],
        denied_processing: [:analytics, :enrichment, :marketing],
        reason: "GDPR consent required",
        applies_gdpr: true,
        applies_ccpa: applies_ccpa
      }
    else
      if applies_ccpa do
      # CCPA: Opt-out model, allow analytics by default
      %{
        decision: :limited,
        allowed_processing: [:essential, :analytics, :enrichment],
        denied_processing: [:marketing],
        reason: "CCPA applies - marketing requires consent",
        applies_gdpr: false,
        applies_ccpa: true
      }
      else
        # No special regulations - allow all
        %{
          decision: :allowed,
          allowed_processing: [:essential, :analytics, :enrichment, :marketing],
          denied_processing: [],
          reason: nil,
          applies_gdpr: false,
          applies_ccpa: false
        }
      end
    end
  end

  defp is_ccpa_region?(nil), do: false
  defp is_ccpa_region?(code) when is_binary(code), do: code == "US-CA"

  defp generate_fingerprint(event) do
    ip = Map.get(event, :ip_address, "")
    ua = Map.get(event, :user_agent, "")

    :crypto.hash(:sha256, "#{ip}:#{ua}")
    |> Base.encode16(case: :lower)
    |> binary_part(0, 16)
  end
end
