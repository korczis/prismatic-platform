defmodule PrismaticVisitorIntelligence.SafeCandidate do
  @moduledoc """
  Safe Candidate wrapper for epistemic-aware data display.

  This module provides a safety layer for displaying candidate information
  with automatic PII redaction based on epistemic confidence levels.
  Implements GDPR-compliant data handling with abstention awareness.

  ## Features

  - Automatic PII redaction based on confidence thresholds
  - Abstention-aware display logic
  - GDPR-compliant data presentation
  - Consistent API for candidate data access

  ## Usage

      iex> candidate = %{email: "user@example.com", name: "John Doe", ...}
      iex> safe = SafeCandidate.new(candidate, 0.85, nil)
      iex> SafeCandidate.display_email(safe)
      "user@example.com"

      iex> low_confidence = SafeCandidate.new(candidate, 0.3, nil)
      iex> SafeCandidate.display_email(low_confidence)
      "[email redacted]"
  """

  @enforce_keys [:candidate, :confidence, :abstention]
  defstruct [:candidate, :confidence, :abstention]

  @type t :: %__MODULE__{
          candidate: map(),
          confidence: float(),
          abstention: map() | nil
        }

  # Confidence threshold for full PII display
  @high_confidence_threshold 0.7
  # Confidence threshold for partial display
  @medium_confidence_threshold 0.4

  @doc """
  Creates a new SafeCandidate wrapper around raw candidate data.

  ## Parameters

  - `candidate` - Raw candidate data map with fields like :email, :name, :title, etc.
  - `confidence` - Epistemic confidence score (0.0 to 1.0)
  - `abstention` - Optional abstention context map (if model abstained from prediction)

  ## Examples

      iex> SafeCandidate.new(%{email: "test@example.com"}, 0.9, nil)
      %SafeCandidate{candidate: %{email: "test@example.com"}, confidence: 0.9, abstention: nil}
  """
  @spec new(map(), float(), map() | nil) :: t()
  def new(candidate, confidence, abstention) when is_map(candidate) and is_float(confidence) do
    %__MODULE__{
      candidate: candidate,
      confidence: max(0.0, min(1.0, confidence)),
      abstention: abstention
    }
  end

  def new(candidate, confidence, abstention) when is_map(candidate) and is_integer(confidence) do
    new(candidate, confidence / 1.0, abstention)
  end

  def new(candidate, confidence, abstention) when is_map(candidate) do
    new(candidate, confidence || 0.0, abstention)
  end

  @doc """
  Returns the display-safe email address.

  High confidence: returns full email
  Medium confidence: returns partially redacted email
  Low confidence: returns "[email redacted]"
  """
  @spec display_email(t()) :: String.t()
  def display_email(%__MODULE__{candidate: candidate, confidence: confidence}) do
    email = Map.get(candidate, :email) || Map.get(candidate, "email")

    cond do
      is_nil(email) or email == "" ->
        ""

      confidence >= @high_confidence_threshold ->
        to_string(email)

      confidence >= @medium_confidence_threshold ->
        partial_redact_email(to_string(email))

      true ->
        "[email redacted]"
    end
  end

  @doc """
  Returns the display-safe name.

  High confidence: returns full name
  Medium confidence: returns first name + last initial
  Low confidence: returns "[name redacted]"
  """
  @spec display_name(t()) :: String.t()
  def display_name(%__MODULE__{candidate: candidate, confidence: confidence}) do
    name = Map.get(candidate, :name) || Map.get(candidate, "name")

    cond do
      is_nil(name) or name == "" ->
        ""

      confidence >= @high_confidence_threshold ->
        to_string(name)

      confidence >= @medium_confidence_threshold ->
        partial_redact_name(to_string(name))

      true ->
        "[name redacted]"
    end
  end

  @doc """
  Returns the display-safe job title.

  High confidence: returns full title
  Low confidence: returns "[title redacted]"
  """
  @spec display_title(t()) :: String.t()
  def display_title(%__MODULE__{candidate: candidate, confidence: confidence}) do
    title = Map.get(candidate, :title) || Map.get(candidate, "title")

    cond do
      is_nil(title) or title == "" ->
        ""

      confidence >= @medium_confidence_threshold ->
        to_string(title)

      true ->
        "[title redacted]"
    end
  end

  @doc """
  Returns the company name (less sensitive, shown at lower thresholds).
  """
  @spec company(t()) :: String.t()
  def company(%__MODULE__{candidate: candidate, confidence: confidence}) do
    company_name =
      Map.get(candidate, :company) ||
        Map.get(candidate, "company") ||
        Map.get(candidate, :company_name) ||
        Map.get(candidate, "company_name")

    cond do
      is_nil(company_name) or company_name == "" ->
        ""

      confidence >= @medium_confidence_threshold - 0.1 ->
        to_string(company_name)

      true ->
        "[company redacted]"
    end
  end

  @doc """
  Returns the LinkedIn URL (shown only at high confidence).
  """
  @spec linkedin_url(t()) :: String.t()
  def linkedin_url(%__MODULE__{candidate: candidate, confidence: confidence}) do
    linkedin =
      Map.get(candidate, :linkedin_url) ||
        Map.get(candidate, "linkedin_url") ||
        Map.get(candidate, :linkedin) ||
        Map.get(candidate, "linkedin")

    cond do
      is_nil(linkedin) or linkedin == "" ->
        ""

      confidence >= @high_confidence_threshold ->
        to_string(linkedin)

      true ->
        "[linkedin redacted]"
    end
  end

  @doc """
  Returns the raw confidence score.
  """
  @spec confidence(t()) :: float()
  def confidence(%__MODULE__{confidence: conf}), do: conf

  @doc """
  Returns true if the model abstained from making a confident prediction.
  """
  @spec abstained?(t()) :: boolean()
  def abstained?(%__MODULE__{abstention: nil}), do: false
  def abstained?(%__MODULE__{abstention: %{}}), do: false
  def abstained?(%__MODULE__{abstention: _}), do: true

  @doc """
  Returns the abstention reason if present.
  """
  @spec abstention_reason(t()) :: String.t() | nil
  def abstention_reason(%__MODULE__{abstention: nil}), do: nil

  def abstention_reason(%__MODULE__{abstention: abstention}) when is_map(abstention) do
    Map.get(abstention, :reason) || Map.get(abstention, "reason")
  end

  # Private helpers

  defp partial_redact_email(email) when is_binary(email) do
    case String.split(email, "@") do
      [local, domain] ->
        redacted_local = redact_string(local)
        "#{redacted_local}@#{domain}"

      _ ->
        "[email redacted]"
    end
  end

  defp partial_redact_name(name) when is_binary(name) do
    parts = String.split(name, " ", trim: true)

    case parts do
      [first] ->
        String.first(first) <> "***"

      [first | rest] ->
        first_name = first
        last_initial = rest |> List.last() |> String.first()
        "#{first_name} #{last_initial}."

      _ ->
        "[name redacted]"
    end
  end

  defp redact_string(str) when is_binary(str) do
    len = String.length(str)

    cond do
      len <= 2 ->
        "***"

      len <= 4 ->
        String.first(str) <> "***"

      true ->
        first = String.first(str)
        last = String.last(str)
        "#{first}***#{last}"
    end
  end
end
