defmodule PrismaticVisitorIntelligence.Schemas.ComplianceConsent do
  @moduledoc """
  Schema for visitor consent preferences.

  Tracks consent for various processing types as required by
  GDPR, CCPA, and other privacy regulations.
  """

  @enforce_keys [:fingerprint]
  defstruct [
    :fingerprint,
    :essential,
    :analytics,
    :enrichment,
    :marketing,
    :consent_timestamp,
    :consent_version,
    :ip_address,
    :user_agent,
    :metadata
  ]

  @type t :: %__MODULE__{
    fingerprint: String.t(),
    essential: boolean(),
    analytics: boolean(),
    enrichment: boolean(),
    marketing: boolean(),
    consent_timestamp: DateTime.t() | nil,
    consent_version: String.t() | nil,
    ip_address: String.t() | nil,
    user_agent: String.t() | nil,
    metadata: map() | nil
  }

  @doc """
  Create a new consent record.
  """
  @spec new(map()) :: t()
  def new(attrs) when is_map(attrs) do
    %__MODULE__{
      fingerprint: Map.get(attrs, :fingerprint) || generate_fingerprint(attrs),
      essential: Map.get(attrs, :essential, true),
      analytics: Map.get(attrs, :analytics, false),
      enrichment: Map.get(attrs, :enrichment, false),
      marketing: Map.get(attrs, :marketing, false),
      consent_timestamp: Map.get(attrs, :consent_timestamp, DateTime.utc_now()),
      consent_version: Map.get(attrs, :consent_version, "1.0"),
      ip_address: Map.get(attrs, :ip_address),
      user_agent: Map.get(attrs, :user_agent),
      metadata: Map.get(attrs, :metadata, %{})
    }
  end

  @doc """
  Check if analytics processing is allowed.
  """
  @spec analytics_allowed?(t()) :: boolean()
  def analytics_allowed?(%__MODULE__{analytics: analytics}), do: analytics == true

  @doc """
  Check if enrichment processing is allowed.
  """
  @spec enrichment_allowed?(t()) :: boolean()
  def enrichment_allowed?(%__MODULE__{enrichment: enrichment}), do: enrichment == true

  @doc """
  Check if marketing processing is allowed.
  """
  @spec marketing_allowed?(t()) :: boolean()
  def marketing_allowed?(%__MODULE__{marketing: marketing}), do: marketing == true

  defp generate_fingerprint(attrs) do
    data = "#{Map.get(attrs, :ip_address)}:#{Map.get(attrs, :user_agent)}"
    :crypto.hash(:sha256, data) |> Base.encode16(case: :lower) |> binary_part(0, 16)
  end
end
