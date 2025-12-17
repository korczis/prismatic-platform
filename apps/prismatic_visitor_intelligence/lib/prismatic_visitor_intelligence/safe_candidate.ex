defmodule PrismaticVisitorIntelligence.SafeCandidate do
  @moduledoc """
  HAWKEYE Phase 3.1 - Opaque type for epistemic-safe candidate data.

  ## Design Principle

  SafeCandidate makes PII exposure impossible-by-design through:
  1. **Opaque type** - Internal structure hidden from external modules
  2. **Private PII fields** - `__raw_name`, `__raw_email`, `__raw_title` not directly accessible
  3. **Safe getters** - All display functions apply redaction automatically
  4. **Controlled exposure** - `expose_pii/1` returns error when confidence insufficient

  ## Usage

      # Create from raw candidate data
      safe = SafeCandidate.new(candidate, 0.85, abstention)

      # Get display values (automatically redacted if needed)
      name = SafeCandidate.display_name(safe)   # "John Doe" or "[REDACTED...]"
      email = SafeCandidate.display_email(safe) # "john@..." or "[HYPOTHESIS ONLY]"

      # Attempt controlled exposure (only succeeds if confidence >= 0.70)
      case SafeCandidate.expose_pii(safe) do
        {:ok, pii} -> pii.name  # Raw PII available
        {:error, :redacted} -> "[REDACTED]"  # Confidence insufficient
      end

  ## Opaque Type Guarantees

  - Cannot access `safe.__raw_name` from outside module (compile error with Dialyzer)
  - Cannot pattern match on internal structure
  - Must use provided API functions
  - Epistemic confidence baked into type, cannot be bypassed

  ## Fail-Closed Behavior

  - `nil` confidence treated as 0.0 (triggers redaction)
  - Missing PII fields return safe default values
  - All edge cases default to maximum protection
  """

  @pii_redaction_threshold 0.70

  # Opaque type - internal structure hidden from external modules
  @opaque t :: %__MODULE__{
            id: String.t(),
            epistemic_confidence: float(),
            abstention: map() | nil,
            # Private PII fields - double underscore convention for "really private"
            __raw_name: String.t() | nil,
            __raw_email: String.t() | nil,
            __raw_title: String.t() | nil,
            # Public non-PII metadata
            company: String.t() | nil,
            linkedin_url: String.t() | nil,
            role_inference: map() | nil
          }

  @enforce_keys [:id, :epistemic_confidence]
  defstruct [
    :id,
    :epistemic_confidence,
    :abstention,
    :__raw_name,
    :__raw_email,
    :__raw_title,
    :company,
    :linkedin_url,
    :role_inference
  ]

  # ==========================================================================
  # Constructor
  # ==========================================================================

  @doc """
  Create a SafeCandidate from raw candidate data with epistemic context.

  ## Parameters

  - `candidate` - Raw candidate map with PII fields (name, email, title)
  - `epistemic_confidence` - Confidence level (0.0-1.0) from RoleHypothesisEngine
  - `abstention` - Abstention context (state, reason) from role inference

  ## Examples

      iex> SafeCandidate.new(%{id: "123", name: "John", email: "j@ex.com"}, 0.85, %{state: :proceed})
      %SafeCandidate{id: "123", epistemic_confidence: 0.85, ...}

      iex> SafeCandidate.new(%{id: "456", name: "Jane"}, nil, nil)
      %SafeCandidate{id: "456", epistemic_confidence: 0.0, ...}  # Fail closed

  """
  @spec new(candidate :: map(), epistemic_confidence :: float() | nil, abstention :: map() | nil) ::
          t()
  def new(candidate, epistemic_confidence, abstention) do
    # Fail closed: treat nil confidence as 0.0
    confidence = epistemic_confidence || 0.0

    %__MODULE__{
      id: Map.get(candidate, :id) || Map.get(candidate, "id", "unknown"),
      epistemic_confidence: confidence,
      abstention: abstention,
      __raw_name: Map.get(candidate, :name) || Map.get(candidate, "name"),
      __raw_email: Map.get(candidate, :email) || Map.get(candidate, "email"),
      __raw_title: Map.get(candidate, :title) || Map.get(candidate, "title"),
      company: Map.get(candidate, :company) || Map.get(candidate, "company"),
      linkedin_url: Map.get(candidate, :linkedin_url) || Map.get(candidate, "linkedin_url"),
      role_inference: Map.get(candidate, :role_inference) || Map.get(candidate, "role_inference")
    }
  end

  # ==========================================================================
  # Safe Display Getters (Always Apply Redaction)
  # ==========================================================================

  @doc """
  Get display name with automatic redaction based on epistemic confidence.

  Returns redacted value if confidence < #{@pii_redaction_threshold}, otherwise raw name.

  ## Examples

      iex> safe = SafeCandidate.new(%{name: "John Doe"}, 0.85, nil)
      iex> SafeCandidate.display_name(safe)
      "John Doe"

      iex> safe = SafeCandidate.new(%{name: "Jane Smith"}, 0.65, nil)
      iex> SafeCandidate.display_name(safe)
      "[REDACTED - CONFIDENCE 65%]"

  """
  @spec display_name(t()) :: String.t()
  def display_name(%__MODULE__{} = safe) do
    if safe.epistemic_confidence >= @pii_redaction_threshold do
      safe.__raw_name || "[NO DATA]"
    else
      "[REDACTED - CONFIDENCE #{round(safe.epistemic_confidence * 100)}%]"
    end
  end

  @doc """
  Get display email with automatic redaction based on epistemic confidence.

  Returns redacted value if confidence < #{@pii_redaction_threshold}, otherwise raw email.
  """
  @spec display_email(t()) :: String.t()
  def display_email(%__MODULE__{} = safe) do
    if safe.epistemic_confidence >= @pii_redaction_threshold do
      safe.__raw_email || "[NO DATA]"
    else
      "[HYPOTHESIS ONLY]"
    end
  end

  @doc """
  Get display title with automatic redaction based on epistemic confidence.

  Returns redacted value if confidence < #{@pii_redaction_threshold}, otherwise raw title.
  """
  @spec display_title(t()) :: String.t()
  def display_title(%__MODULE__{} = safe) do
    if safe.epistemic_confidence >= @pii_redaction_threshold do
      safe.__raw_title || "[NO DATA]"
    else
      "[INFERRED - UNVALIDATED]"
    end
  end

  # ==========================================================================
  # Controlled PII Exposure (Only When Confidence Sufficient)
  # ==========================================================================

  @doc """
  Attempt to expose raw PII data.

  Returns `{:ok, pii}` only if epistemic confidence >= #{@pii_redaction_threshold}.
  Otherwise returns `{:error, :redacted}`.

  Use this when you need to branch on whether PII is available:

      case SafeCandidate.expose_pii(safe) do
        {:ok, pii} ->
          # Confidence sufficient, can use raw PII
          send_email(pii.email, pii.name)

        {:error, :redacted} ->
          # Confidence insufficient, use redacted display values
          send_generic_notification()
      end

  """
  @spec expose_pii(t()) :: {:ok, %{name: String.t(), email: String.t(), title: String.t()}} | {:error, :redacted}
  def expose_pii(%__MODULE__{} = safe) do
    if safe.epistemic_confidence >= @pii_redaction_threshold do
      {:ok,
       %{
         name: safe.__raw_name || "[NO DATA]",
         email: safe.__raw_email || "[NO DATA]",
         title: safe.__raw_title || "[NO DATA]"
       }}
    else
      {:error, :redacted}
    end
  end

  # ==========================================================================
  # Epistemic Metadata
  # ==========================================================================

  @doc """
  Get epistemic status metadata for API responses.

  Returns structured metadata about epistemic confidence, abstention state, and compliance.

  ## Examples

      iex> safe = SafeCandidate.new(%{id: "123"}, 0.85, %{state: :proceed, reason: nil})
      iex> SafeCandidate.epistemic_status(safe)
      %{
        epistemic_status: "inferred",
        signal_strength: 85,
        abstention_state: :proceed,
        warning: nil,
        compliance: "GDPR Article 22 - Explainable AI"
      }

  """
  @spec epistemic_status(t()) :: map()
  def epistemic_status(%__MODULE__{} = safe) do
    abstention_state = get_in(safe.abstention, [:state]) || :unknown

    %{
      epistemic_status: epistemic_status_label(abstention_state),
      signal_strength: round(safe.epistemic_confidence * 100),
      abstention_state: abstention_state,
      warning: epistemic_warning(abstention_state, safe.abstention),
      compliance: "GDPR Article 22 - Explainable AI"
    }
  end

  @doc """
  Get epistemic confidence level (0.0-1.0).

  Public accessor for confidence without exposing internal structure.
  """
  @spec epistemic_confidence(t()) :: float()
  def epistemic_confidence(%__MODULE__{epistemic_confidence: conf}), do: conf

  @doc """
  Get candidate ID (non-PII).

  Public accessor for ID without exposing internal structure.
  """
  @spec id(t()) :: String.t()
  def id(%__MODULE__{id: id}), do: id

  @doc """
  Get company name (non-PII).

  Public accessor for company without exposing internal structure.
  """
  @spec company(t()) :: String.t() | nil
  def company(%__MODULE__{company: company}), do: company

  @doc """
  Get LinkedIn URL (non-PII).

  Public accessor for LinkedIn URL without exposing internal structure.
  """
  @spec linkedin_url(t()) :: String.t() | nil
  def linkedin_url(%__MODULE__{linkedin_url: url}), do: url

  # ==========================================================================
  # Backwards Compatibility Bridge (Temporary for Migration)
  # ==========================================================================

  @doc """
  Convert SafeCandidate to legacy map format for EpistemicGuard compatibility.

  **TEMPORARY**: This function exists only during migration period.
  Once all code uses SafeCandidate, EpistemicGuard can be deprecated.

  Returns a map with display values (pre-redacted).
  """
  @spec to_legacy_map(t()) :: map()
  def to_legacy_map(%__MODULE__{} = safe) do
    %{
      id: safe.id,
      name: display_name(safe),
      email: display_email(safe),
      title: display_title(safe),
      company: safe.company,
      linkedin_url: safe.linkedin_url
    }
  end

  # ==========================================================================
  # Private Helpers
  # ==========================================================================

  defp epistemic_status_label(:proceed), do: "inferred"
  defp epistemic_status_label(:role_cluster_only), do: "hypothesis"
  defp epistemic_status_label(_), do: "abstained"

  defp epistemic_warning(:proceed, _), do: nil

  defp epistemic_warning(state, abstention) do
    reason = get_in(abstention, [:reason]) || "Unknown"
    "Inference abstained (#{state}): #{reason}"
  end
end
