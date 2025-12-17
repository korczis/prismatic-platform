defmodule PrismaticVisitorIntelligence.Guards.EpistemicAssertions do
  @moduledoc """
  Runtime assertion framework for epistemic consistency.

  Provides:
  1. Development-time assertions (strict, fail-fast)
  2. Test-time assertions (comprehensive validation)
  3. Production-time assertions (sampled, monitoring)

  ## Usage in Development

      alias PrismaticVisitorIntelligence.Guards.EpistemicAssertions

      # Assert PII is not exposed without confidence check
      EpistemicAssertions.assert_pii_redaction(candidate, confidence)

      # Assert API response includes epistemic metadata
      EpistemicAssertions.assert_epistemic_metadata(response)

      # Assert abstention is respected
      EpistemicAssertions.assert_abstention_honored(inference)

  ## Configuration

      # config/dev.exs
      config :prismatic_visitor_intelligence, :epistemic_assertions,
        enabled: true,
        mode: :strict  # :strict | :warning | :silent

      # config/test.exs
      config :prismatic_visitor_intelligence, :epistemic_assertions,
        enabled: true,
        mode: :strict

      # config/prod.exs
      config :prismatic_visitor_intelligence, :epistemic_assertions,
        enabled: true,
        mode: :sampled,
        sample_rate: 0.01  # 1% of requests

  ## Telemetry

  Emits telemetry events for monitoring:
  - `[:epistemic, :assertion, :violation]` - When assertion fails
  - `[:epistemic, :assertion, :passed]` - When assertion succeeds (in sampled mode)

  ## Relationship to Other Components

  - **EpistemicGuard**: Runtime guards (always active)
  - **EpistemicAssertions**: Validation layer (configurable strictness)
  - **Credo Check**: Static analysis (CI/CD)
  - **Contract Tests**: Automated testing (test suite)

  This module is the "safety net" that catches violations not caught by guards or static checks.
  """

  require Logger

  @pii_redaction_threshold 0.70

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Assert that PII redaction is properly applied based on epistemic confidence.

  Checks:
  - If confidence < #{@pii_redaction_threshold}, PII fields should be redacted
  - If confidence >= #{@pii_redaction_threshold}, PII fields should NOT be redacted

  ## Examples

      # ✅ Valid: High confidence, PII not redacted
      EpistemicAssertions.assert_pii_redaction(
        %{name: "John Doe", email: "john@example.com"},
        0.85
      )

      # ✅ Valid: Low confidence, PII redacted
      EpistemicAssertions.assert_pii_redaction(
        %{name: "[REDACTED - CONFIDENCE 65%]", email: "[HYPOTHESIS ONLY]"},
        0.65
      )

      # ❌ Invalid: Low confidence, PII NOT redacted
      EpistemicAssertions.assert_pii_redaction(
        %{name: "John Doe", email: "john@example.com"},
        0.65
      )
      # => Raises in strict mode, logs warning in warning mode
  """
  @spec assert_pii_redaction(candidate :: map(), confidence :: float()) :: :ok | :violation
  def assert_pii_redaction(candidate, confidence) when is_float(confidence) do
    with_assertion_context(:pii_redaction, fn ->
      cond do
        # High confidence: PII should NOT be redacted
        confidence >= @pii_redaction_threshold ->
          assert_not_redacted(candidate, confidence)

        # Low confidence: PII MUST be redacted
        confidence < @pii_redaction_threshold ->
          assert_redacted(candidate, confidence)
      end
    end)
  end

  def assert_pii_redaction(candidate, nil) do
    # nil confidence should trigger redaction (fail-closed)
    assert_pii_redaction(candidate, 0.0)
  end

  @doc """
  Assert that role inference abstention is properly honored.

  Checks:
  - If abstention.state != :proceed, primary_role should NOT be exposed
  - If abstention.state == :proceed, primary_role CAN be exposed

  ## Examples

      # ✅ Valid: Abstained, no primary_role in response
      EpistemicAssertions.assert_abstention_honored(
        %{abstention: %{state: :insufficient_confidence, reason: "Low signal"}},
        %{data: %{status: "abstained"}}
      )

      # ❌ Invalid: Abstained, but primary_role exposed
      EpistemicAssertions.assert_abstention_honored(
        %{abstention: %{state: :insufficient_confidence}, primary_role: %{role: "CTO"}},
        %{data: %{primary_role: %{role: "CTO"}}}
      )
      # => Raises in strict mode
  """
  @spec assert_abstention_honored(inference :: map(), response :: map()) :: :ok | :violation
  def assert_abstention_honored(inference, response) do
    with_assertion_context(:abstention_honored, fn ->
      case Map.get(inference, :abstention, nil) do
        %{state: :proceed} ->
          # Abstention cleared, primary_role can be exposed
          :ok

        %{state: state} when state != :proceed ->
          # Abstention active, primary_role should NOT be in response
          if has_primary_role_in_response?(response) do
            violation(
              :abstention_bypass,
              "Response exposes primary_role despite abstention.state = #{state}",
              %{
                abstention_state: state,
                abstention_reason: get_in(inference, [:abstention, :reason]),
                response: sanitize_for_logging(response)
              }
            )
          else
            :ok
          end

        nil ->
          # No abstention data - cannot verify
          warning(
            :missing_abstention_data,
            "Inference missing abstention field, cannot verify abstention honored",
            %{inference: sanitize_for_logging(inference)}
          )
      end
    end)
  end

  @doc """
  Assert that API response includes required epistemic metadata.

  Checks:
  - Response has `_epistemic` field
  - Required subfields present: epistemic_status, signal_strength, abstention_state, compliance

  ## Examples

      # ✅ Valid: Complete epistemic metadata
      EpistemicAssertions.assert_epistemic_metadata(%{
        data: %{some: "data"},
        _epistemic: %{
          epistemic_status: "inferred",
          signal_strength: 85,
          abstention_state: :proceed,
          warning: nil,
          compliance: "GDPR Article 22"
        }
      })

      # ❌ Invalid: Missing _epistemic field
      EpistemicAssertions.assert_epistemic_metadata(%{
        data: %{some: "data"}
      })
      # => Raises in strict mode
  """
  @spec assert_epistemic_metadata(response :: map()) :: :ok | :violation
  def assert_epistemic_metadata(response) do
    with_assertion_context(:epistemic_metadata, fn ->
      case response do
        %{_epistemic: metadata} when is_map(metadata) ->
          assert_epistemic_metadata_complete(metadata)

        %{"_epistemic" => metadata} when is_map(metadata) ->
          # String key variant
          assert_epistemic_metadata_complete(metadata)

        _ ->
          # Check if response includes role/company data (which would require metadata)
          if requires_epistemic_metadata?(response) do
            violation(
              :missing_epistemic_metadata,
              "Response includes role/company data but missing _epistemic field",
              %{response_keys: Map.keys(response)}
            )
          else
            # No epistemic data in response, metadata not required
            :ok
          end
      end
    end)
  end

  @doc """
  Assert that epistemic confidence is extracted from correct source.

  Checks:
  - Confidence is NOT from composite_score or engagement_score (business metrics)
  - Confidence IS from RoleHypothesisEngine or role_inference (epistemic metrics)

  ## Examples

      # ✅ Valid: Extracted from role_inference
      EpistemicAssertions.assert_confidence_source(
        %{role_inference: %{primary_role: %{confidence: 0.85}}},
        0.85,
        :role_inference
      )

      # ❌ Invalid: Extracted from composite_score (business metric)
      EpistemicAssertions.assert_confidence_source(
        %{composite_score: 0.92},
        0.92,
        :composite_score
      )
      # => Raises in strict mode
  """
  @spec assert_confidence_source(data :: map(), confidence :: float(), source :: atom()) :: :ok | :violation
  def assert_confidence_source(data, confidence, source) do
    with_assertion_context(:confidence_source, fn ->
      forbidden_sources = [:composite_score, :engagement_score, :match_score, :business_score]

      if source in forbidden_sources do
        violation(
          :business_confidence_for_pii,
          "Using business confidence (#{source}) for epistemic decision. Must use epistemic confidence from RoleHypothesisEngine.",
          %{
            source: source,
            confidence: confidence,
            available_sources: Map.keys(data)
          }
        )
      else
        :ok
      end
    end)
  end

  @doc """
  Assert that fail-closed behavior is implemented correctly.

  Checks:
  - When confidence is nil or unavailable, system defaults to 0.0 (trigger redaction)
  - When confidence source is missing, system doesn't expose PII

  ## Examples

      # ✅ Valid: Missing confidence triggers redaction
      EpistemicAssertions.assert_fail_closed(
        %{name: "[REDACTED - CONFIDENCE 0%]"},
        nil
      )

      # ❌ Invalid: Missing confidence but PII exposed
      EpistemicAssertions.assert_fail_closed(
        %{name: "John Doe"},
        nil
      )
      # => Raises in strict mode
  """
  @spec assert_fail_closed(candidate :: map(), confidence :: float() | nil) :: :ok | :violation
  def assert_fail_closed(candidate, confidence) do
    with_assertion_context(:fail_closed, fn ->
      if confidence == nil or confidence == 0.0 do
        # Should be redacted
        if has_exposed_pii?(candidate) do
          violation(
            :fail_closed_violation,
            "Confidence nil/0.0 but PII exposed. System must fail closed.",
            %{
              confidence: confidence,
              candidate_name: Map.get(candidate, :name, nil),
              candidate_email: Map.get(candidate, :email, nil)
            }
          )
        else
          :ok
        end
      else
        :ok
      end
    end)
  end

  # ============================================================================
  # Private Helpers - Assertion Logic
  # ============================================================================

  defp assert_not_redacted(candidate, confidence) do
    cond do
      is_redacted?(Map.get(candidate, :name, nil)) ->
        violation(
          :unnecessary_redaction,
          "PII redacted despite high confidence (#{confidence}). Threshold: #{@pii_redaction_threshold}",
          %{confidence: confidence, field: :name, value: Map.get(candidate, :name, nil)}
        )

      is_redacted?(Map.get(candidate, :email, nil)) ->
        violation(
          :unnecessary_redaction,
          "Email redacted despite high confidence (#{confidence})",
          %{confidence: confidence, field: :email, value: Map.get(candidate, :email, nil)}
        )

      is_redacted?(Map.get(candidate, :title, nil)) ->
        violation(
          :unnecessary_redaction,
          "Title redacted despite high confidence (#{confidence})",
          %{confidence: confidence, field: :title, value: Map.get(candidate, :title, nil)}
        )

      true ->
        :ok
    end
  end

  defp assert_redacted(candidate, confidence) do
    cond do
      not is_redacted?(Map.get(candidate, :name, nil)) and Map.get(candidate, :name, nil) not in [nil, "", "[NO DATA]"] ->
        violation(
          :missing_pii_redaction,
          "Name NOT redacted despite low confidence (#{confidence}). Threshold: #{@pii_redaction_threshold}",
          %{confidence: confidence, field: :name, value: Map.get(candidate, :name, nil)}
        )

      not is_redacted?(Map.get(candidate, :email, nil)) and Map.get(candidate, :email, nil) not in [nil, "", "[NO DATA]"] ->
        violation(
          :missing_pii_redaction,
          "Email NOT redacted despite low confidence (#{confidence})",
          %{confidence: confidence, field: :email, value: Map.get(candidate, :email, nil)}
        )

      not is_redacted?(Map.get(candidate, :title, nil)) and Map.get(candidate, :title, nil) not in [nil, "", "[NO DATA]"] ->
        violation(
          :missing_pii_redaction,
          "Title NOT redacted despite low confidence (#{confidence})",
          %{confidence: confidence, field: :title, value: Map.get(candidate, :title, nil)}
        )

      true ->
        :ok
    end
  end

  defp assert_epistemic_metadata_complete(metadata) do
    required_fields = [:epistemic_status, :signal_strength, :abstention_state, :compliance]

    missing_fields =
      required_fields
      |> Enum.reject(fn field ->
        Map.has_key?(metadata, field) or Map.has_key?(metadata, to_string(field))
      end)

    if missing_fields != [] do
      violation(
        :incomplete_epistemic_metadata,
        "Epistemic metadata missing required fields: #{inspect(missing_fields)}",
        %{provided_fields: Map.keys(metadata), missing_fields: missing_fields}
      )
    else
      :ok
    end
  end

  # ============================================================================
  # Private Helpers - Detection Logic
  # ============================================================================

  defp is_redacted?(value) when is_binary(value) do
    String.contains?(value, "[REDACTED") or
      String.contains?(value, "[HYPOTHESIS ONLY]") or
      String.contains?(value, "[INFERRED - UNVALIDATED]")
  end
  defp is_redacted?(_), do: false

  defp has_exposed_pii?(candidate) do
    (Map.get(candidate, :name, nil) not in [nil, ""] and not is_redacted?(Map.get(candidate, :name, nil))) or
      (Map.get(candidate, :email, nil) not in [nil, ""] and not is_redacted?(Map.get(candidate, :email, nil))) or
      (Map.get(candidate, :title, nil) not in [nil, ""] and not is_redacted?(Map.get(candidate, :title, nil)))
  end

  defp has_primary_role_in_response?(response) do
    get_in(response, [:data, :primary_role]) != nil or
      get_in(response, ["data", "primary_role"]) != nil
  end

  defp requires_epistemic_metadata?(response) do
    data = response[:data] || response["data"]

    data != nil and (
      Map.has_key?(data, :role) or
      Map.has_key?(data, "role") or
      Map.has_key?(data, :company) or
      Map.has_key?(data, "company") or
      Map.has_key?(data, :primary_role) or
      Map.has_key?(data, "primary_role")
    )
  end

  # ============================================================================
  # Private Helpers - Violation Handling
  # ============================================================================

  defp with_assertion_context(assertion_type, fun) do
    if enabled?() do
      case sample?() do
        true ->
          execute_assertion(assertion_type, fun)

        false ->
          :skipped
      end
    else
      :disabled
    end
  end

  defp execute_assertion(assertion_type, fun) do
    start_time = System.monotonic_time(:microsecond)

    result = fun.()

    duration = System.monotonic_time(:microsecond) - start_time

    # Emit telemetry
    case result do
      :ok ->
        emit_telemetry(:passed, assertion_type, %{duration: duration})

      {:violation, _reason, _details} ->
        emit_telemetry(:violation, assertion_type, %{duration: duration})

      _ ->
        :ok
    end

    result
  rescue
    error ->
      # Catch any exceptions in assertion logic itself
      Logger.error("Assertion framework error in #{assertion_type}: #{Exception.message(error)}")
      emit_telemetry(:error, assertion_type, %{error: Exception.message(error)})
      reraise error, __STACKTRACE__
  end

  defp violation(violation_type, message, details) do
    case mode() do
      :strict ->
        # Fail hard: raise exception
        raise_violation(violation_type, message, details)

      :warning ->
        # Log warning and continue
        log_violation(:warning, violation_type, message, details)
        {:violation, message, details}

      :sampled ->
        # In production: log and emit telemetry, don't raise
        log_violation(:error, violation_type, message, details)
        {:violation, message, details}

      :silent ->
        # Silent mode: only emit telemetry
        emit_telemetry(:violation, violation_type, details)
        {:violation, message, details}
    end
  end

  defp warning(warning_type, message, details) do
    log_violation(:warning, warning_type, message, details)
    {:warning, message, details}
  end

  defp raise_violation(violation_type, message, details) do
    raise EpistemicAssertionError,
      type: violation_type,
      message: message,
      details: details
  end

  defp log_violation(level, violation_type, message, details) do
    Logger.log(level, """
    [EpistemicAssertion:#{violation_type}] #{message}
    Details: #{inspect(details, pretty: true, limit: :infinity)}
    """)
  end

  defp emit_telemetry(result, assertion_type, metadata) do
    :telemetry.execute(
      [:epistemic, :assertion, result],
      %{count: 1},
      Map.merge(metadata, %{assertion_type: assertion_type})
    )
  end

  # ============================================================================
  # Configuration Helpers
  # ============================================================================

  defp enabled?() do
    Application.get_env(:prismatic_visitor_intelligence, :epistemic_assertions, [])
    |> Keyword.get(:enabled, Mix.env() in [:dev, :test])
  end

  defp mode() do
    Application.get_env(:prismatic_visitor_intelligence, :epistemic_assertions, [])
    |> Keyword.get(:mode, default_mode())
  end

  defp default_mode() do
    case Mix.env() do
      :dev -> :strict
      :test -> :strict
      :prod -> :sampled
      _ -> :warning
    end
  end

  defp sample?() do
    case mode() do
      :sampled ->
        sample_rate =
          Application.get_env(:prismatic_visitor_intelligence, :epistemic_assertions, [])
          |> Keyword.get(:sample_rate, 0.01)

        :rand.uniform() < sample_rate

      _ ->
        true
    end
  end

  # ============================================================================
  # Utilities
  # ============================================================================

  defp sanitize_for_logging(data) do
    # Remove large nested structures for logging
    data
    |> Enum.map(fn
      {k, v} when is_binary(v) and byte_size(v) > 100 ->
        {k, String.slice(v, 0..100) <> "... (truncated)"}

      {k, v} when is_map(v) ->
        {k, Map.take(v, [:id, :type, :status])}

      {k, v} ->
        {k, v}
    end)
    |> Map.new()
  end
end

# ============================================================================
# Custom Exception
# ============================================================================

defmodule EpistemicAssertionError do
  @moduledoc """
  Exception raised when epistemic assertion fails in strict mode.
  """

  defexception [:type, :message, :details]

  @impl true
  def message(%{type: type, message: message, details: details}) do
    """
    Epistemic Assertion Failed: #{type}

    #{message}

    Details:
    #{inspect(details, pretty: true, limit: :infinity)}

    This assertion is enforced to maintain epistemic consistency.
    To fix: Ensure PII redaction, abstention handling, and metadata are correct.

    See: .claude/protocols/EPISTEMIC_INVARIANTS.md
    """
  end
end
