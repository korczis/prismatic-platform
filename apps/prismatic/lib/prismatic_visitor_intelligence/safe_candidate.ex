defmodule PrismaticVisitorIntelligence.SafeCandidate do
  @moduledoc """
  SafeCandidate module for epistemic-hardened visitor data extraction.

  Provides type-safe accessors for candidate data with nil handling
  and confidence scoring for probabilistic inferences.
  """

  @type t :: %__MODULE__{
          value: any(),
          field: atom(),
          confidence: float(),
          source: atom(),
          timestamp: DateTime.t(),
          metadata: map()
        }

  defstruct [
    :value,
    :field,
    :confidence,
    :source,
    :timestamp,
    metadata: %{}
  ]

  @doc "Creates a new SafeCandidate with the given value, field, and confidence."
  @spec new(any(), atom(), float()) :: t()
  def new(value, field, confidence) do
    %__MODULE__{
      value: value,
      field: field,
      confidence: confidence,
      source: :unknown,
      timestamp: DateTime.utc_now(),
      metadata: %{}
    }
  end

  @doc "Extracts LinkedIn URL from candidate data safely."
  @spec linkedin_url(map() | nil) :: String.t() | nil
  def linkedin_url(nil), do: nil
  def linkedin_url(%{linkedin_url: url}) when is_binary(url), do: url
  def linkedin_url(%{"linkedin_url" => url}) when is_binary(url), do: url
  def linkedin_url(_), do: nil

  @doc "Extracts email from candidate data safely."
  @spec email(map() | nil) :: String.t() | nil
  def email(nil), do: nil
  def email(%{email: email}) when is_binary(email), do: email
  def email(%{"email" => email}) when is_binary(email), do: email
  def email(_), do: nil

  @doc "Extracts phone from candidate data safely."
  @spec phone(map() | nil) :: String.t() | nil
  def phone(nil), do: nil
  def phone(%{phone: phone}) when is_binary(phone), do: phone
  def phone(%{"phone" => phone}) when is_binary(phone), do: phone
  def phone(_), do: nil

  @doc "Gets display-safe email from a SafeCandidate or visitor map."
  @spec display_email(t() | map() | nil) :: String.t()
  def display_email(nil), do: "Unknown"
  def display_email(%__MODULE__{value: email}) when is_binary(email), do: email
  def display_email(%{email: email}) when is_binary(email), do: email
  def display_email(_), do: "Unknown"

  @doc "Gets display-safe name from a SafeCandidate or visitor map."
  @spec display_name(t() | map() | nil) :: String.t()
  def display_name(nil), do: "Unknown"
  def display_name(%__MODULE__{value: name}) when is_binary(name), do: name
  def display_name(%{name: name}) when is_binary(name), do: name
  def display_name(%{full_name: name}) when is_binary(name), do: name
  def display_name(_), do: "Unknown"

  @doc "Gets display-safe title from a SafeCandidate or visitor map."
  @spec display_title(t() | map() | nil) :: String.t()
  def display_title(nil), do: "Unknown"
  def display_title(%__MODULE__{value: title}) when is_binary(title), do: title
  def display_title(%{title: title}) when is_binary(title), do: title
  def display_title(%{job_title: title}) when is_binary(title), do: title
  def display_title(_), do: "Unknown"

  @doc "Gets company from a SafeCandidate or visitor map."
  @spec company(t() | map() | nil) :: String.t()
  def company(nil), do: "Unknown"
  def company(%__MODULE__{value: company}) when is_binary(company), do: company
  def company(%{company: company}) when is_binary(company), do: company
  def company(%{organization: org}) when is_binary(org), do: org
  def company(_), do: "Unknown"
end
