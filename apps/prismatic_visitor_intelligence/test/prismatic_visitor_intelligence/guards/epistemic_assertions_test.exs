defmodule PrismaticVisitorIntelligence.Guards.EpistemicAssertionsTest do
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Guards.EpistemicAssertions

  # Set strict mode for tests
  setup do
    Application.put_env(:prismatic_visitor_intelligence, :epistemic_assertions,
      enabled: true,
      mode: :strict
    )

    on_exit(fn ->
      Application.delete_env(:prismatic_visitor_intelligence, :epistemic_assertions)
    end)

    :ok
  end

  describe "assert_pii_redaction/2 - high confidence" do
    test "passes when PII NOT redacted and confidence >= 0.70" do
      candidate = %{
        name: "John Doe",
        email: "john@example.com",
        title: "VP Engineering"
      }

      assert :ok = EpistemicAssertions.assert_pii_redaction(candidate, 0.85)
    end

    test "raises when PII IS redacted despite high confidence" do
      candidate = %{
        name: "[REDACTED - CONFIDENCE 85%]",
        email: "john@example.com",
        title: "VP Engineering"
      }

      assert_raise EpistemicAssertionError, ~r/unnecessary_redaction/, fn ->
        EpistemicAssertions.assert_pii_redaction(candidate, 0.85)
      end
    end
  end

  describe "assert_pii_redaction/2 - low confidence" do
    test "passes when PII IS redacted and confidence < 0.70" do
      candidate = %{
        name: "[REDACTED - CONFIDENCE 65%]",
        email: "[HYPOTHESIS ONLY]",
        title: "[INFERRED - UNVALIDATED]"
      }

      assert :ok = EpistemicAssertions.assert_pii_redaction(candidate, 0.65)
    end

    test "raises when name NOT redacted despite low confidence" do
      candidate = %{
        name: "John Doe",
        email: "[HYPOTHESIS ONLY]",
        title: "[INFERRED - UNVALIDATED]"
      }

      assert_raise EpistemicAssertionError, ~r/Name NOT redacted/i, fn ->
        EpistemicAssertions.assert_pii_redaction(candidate, 0.65)
      end
    end

    test "raises when email NOT redacted despite low confidence" do
      candidate = %{
        name: "[REDACTED - CONFIDENCE 65%]",
        email: "john@example.com",
        title: "[INFERRED - UNVALIDATED]"
      }

      assert_raise EpistemicAssertionError, ~r/Email NOT redacted/i, fn ->
        EpistemicAssertions.assert_pii_redaction(candidate, 0.65)
      end
    end

    test "raises when title NOT redacted despite low confidence" do
      candidate = %{
        name: "[REDACTED - CONFIDENCE 65%]",
        email: "[HYPOTHESIS ONLY]",
        title: "VP Engineering"
      }

      assert_raise EpistemicAssertionError, ~r/Title NOT redacted/i, fn ->
        EpistemicAssertions.assert_pii_redaction(candidate, 0.65)
      end
    end
  end

  describe "assert_pii_redaction/2 - boundary cases" do
    test "passes at exact threshold (0.70)" do
      candidate = %{
        name: "Boundary Test",
        email: "boundary@example.com"
      }

      assert :ok = EpistemicAssertions.assert_pii_redaction(candidate, 0.70)
    end

    test "requires redaction just below threshold (0.6999)" do
      candidate = %{
        name: "[REDACTED - CONFIDENCE 69.99%]",
        email: "[HYPOTHESIS ONLY]"
      }

      assert :ok = EpistemicAssertions.assert_pii_redaction(candidate, 0.6999)
    end

    test "handles nil confidence (fail-closed)" do
      candidate = %{
        name: "[REDACTED - CONFIDENCE 0%]",
        email: "[HYPOTHESIS ONLY]"
      }

      assert :ok = EpistemicAssertions.assert_pii_redaction(candidate, nil)
    end

    test "handles empty/nil PII fields gracefully" do
      candidate = %{name: nil, email: "", title: nil}

      # Should pass for both high and low confidence (no PII to redact)
      assert :ok = EpistemicAssertions.assert_pii_redaction(candidate, 0.85)
      assert :ok = EpistemicAssertions.assert_pii_redaction(candidate, 0.45)
    end
  end

  describe "assert_abstention_honored/2" do
    test "passes when abstention state is :proceed" do
      inference = %{
        abstention: %{state: :proceed, reason: nil},
        primary_role: %{role: "CTO", confidence: 0.85}
      }

      response = %{
        data: %{primary_role: %{role: "CTO", confidence: 0.85}}
      }

      assert :ok = EpistemicAssertions.assert_abstention_honored(inference, response)
    end

    test "passes when abstained and no primary_role in response" do
      inference = %{
        abstention: %{
          state: :insufficient_confidence,
          reason: "Low behavioral signals"
        }
      }

      response = %{
        data: %{status: "abstained"}
      }

      assert :ok = EpistemicAssertions.assert_abstention_honored(inference, response)
    end

    test "raises when abstained but primary_role exposed" do
      inference = %{
        abstention: %{
          state: :insufficient_confidence,
          reason: "Low behavioral signals"
        },
        primary_role: %{role: "CTO", confidence: 0.3}
      }

      response = %{
        data: %{primary_role: %{role: "CTO"}}
      }

      assert_raise EpistemicAssertionError, ~r/abstention_bypass/, fn ->
        EpistemicAssertions.assert_abstention_honored(inference, response)
      end
    end

    test "handles all abstention states correctly" do
      abstention_states = [
        :insufficient_confidence,
        :unknown,
        :legal_risk,
        :role_cluster_only
      ]

      for state <- abstention_states do
        inference = %{
          abstention: %{state: state, reason: "Test"},
          primary_role: %{role: "CTO"}
        }

        response_with_role = %{data: %{primary_role: %{role: "CTO"}}}
        response_without_role = %{data: %{status: "abstained"}}

        # Should raise when role exposed
        assert_raise EpistemicAssertionError, fn ->
          EpistemicAssertions.assert_abstention_honored(inference, response_with_role)
        end

        # Should pass when role not exposed
        assert :ok = EpistemicAssertions.assert_abstention_honored(inference, response_without_role)
      end
    end
  end

  describe "assert_epistemic_metadata/1" do
    test "passes when complete metadata present (atom keys)" do
      response = %{
        data: %{some: "data"},
        _epistemic: %{
          epistemic_status: "inferred",
          signal_strength: 85,
          abstention_state: :proceed,
          warning: nil,
          compliance: "GDPR Article 22"
        }
      }

      assert :ok = EpistemicAssertions.assert_epistemic_metadata(response)
    end

    test "passes when complete metadata present (string keys)" do
      response = %{
        "data" => %{"some" => "data"},
        "_epistemic" => %{
          "epistemic_status" => "inferred",
          "signal_strength" => 85,
          "abstention_state" => "proceed",
          "compliance" => "GDPR Article 22"
        }
      }

      assert :ok = EpistemicAssertions.assert_epistemic_metadata(response)
    end

    test "raises when _epistemic field missing but role data present" do
      response = %{
        data: %{
          role: "CTO",
          company: "TechCorp"
        }
      }

      assert_raise EpistemicAssertionError, ~r/missing_epistemic_metadata/, fn ->
        EpistemicAssertions.assert_epistemic_metadata(response)
      end
    end

    test "raises when _epistemic incomplete (missing required fields)" do
      response = %{
        data: %{role: "CTO"},
        _epistemic: %{
          epistemic_status: "inferred"
          # Missing: signal_strength, abstention_state, compliance
        }
      }

      assert_raise EpistemicAssertionError, ~r/incomplete_epistemic_metadata/, fn ->
        EpistemicAssertions.assert_epistemic_metadata(response)
      end
    end

    test "passes when no epistemic data in response (metadata not required)" do
      response = %{
        data: %{
          message: "Hello",
          status: "ok"
        }
      }

      assert :ok = EpistemicAssertions.assert_epistemic_metadata(response)
    end
  end

  describe "assert_confidence_source/3" do
    test "passes when using epistemic confidence sources" do
      valid_sources = [:role_inference, :behavioral_confidence, :hypothesis_engine]

      for source <- valid_sources do
        data = %{source => %{confidence: 0.85}}

        assert :ok = EpistemicAssertions.assert_confidence_source(data, 0.85, source)
      end
    end

    test "raises when using business confidence sources" do
      forbidden_sources = [:composite_score, :engagement_score, :match_score, :business_score]

      for source <- forbidden_sources do
        data = %{source => 0.92}

        assert_raise EpistemicAssertionError, ~r/business_confidence_for_pii/, fn ->
          EpistemicAssertions.assert_confidence_source(data, 0.92, source)
        end
      end
    end
  end

  describe "assert_fail_closed/2" do
    test "passes when confidence nil and PII redacted" do
      candidate = %{
        name: "[REDACTED - CONFIDENCE 0%]",
        email: "[HYPOTHESIS ONLY]"
      }

      assert :ok = EpistemicAssertions.assert_fail_closed(candidate, nil)
    end

    test "passes when confidence 0.0 and PII redacted" do
      candidate = %{
        name: "[REDACTED - CONFIDENCE 0%]",
        email: "[HYPOTHESIS ONLY]"
      }

      assert :ok = EpistemicAssertions.assert_fail_closed(candidate, 0.0)
    end

    test "raises when confidence nil but PII exposed" do
      candidate = %{
        name: "John Doe",
        email: "john@example.com"
      }

      assert_raise EpistemicAssertionError, ~r/fail_closed_violation/, fn ->
        EpistemicAssertions.assert_fail_closed(candidate, nil)
      end
    end

    test "raises when confidence 0.0 but PII exposed" do
      candidate = %{
        name: "Jane Smith",
        email: "jane@example.com"
      }

      assert_raise EpistemicAssertionError, ~r/fail_closed_violation/, fn ->
        EpistemicAssertions.assert_fail_closed(candidate, 0.0)
      end
    end

    test "passes when confidence > 0.0 (not testing fail-closed)" do
      candidate = %{
        name: "John Doe",
        email: "john@example.com"
      }

      # This assertion only checks fail-closed behavior (conf = nil/0.0)
      assert :ok = EpistemicAssertions.assert_fail_closed(candidate, 0.85)
    end
  end

  describe "assertion modes" do
    test "strict mode raises exceptions" do
      Application.put_env(:prismatic_visitor_intelligence, :epistemic_assertions,
        enabled: true,
        mode: :strict
      )

      candidate = %{name: "John Doe", email: "john@example.com"}

      assert_raise EpistemicAssertionError, fn ->
        EpistemicAssertions.assert_pii_redaction(candidate, 0.65)
      end
    end

    test "warning mode logs but does not raise" do
      Application.put_env(:prismatic_visitor_intelligence, :epistemic_assertions,
        enabled: true,
        mode: :warning
      )

      candidate = %{name: "John Doe", email: "john@example.com"}

      # Should return violation tuple, not raise
      assert {:violation, _message, _details} = EpistemicAssertions.assert_pii_redaction(candidate, 0.65)
    end

    test "disabled mode skips assertions" do
      Application.put_env(:prismatic_visitor_intelligence, :epistemic_assertions,
        enabled: false
      )

      candidate = %{name: "John Doe", email: "john@example.com"}

      # Should return :disabled, not check
      assert :disabled = EpistemicAssertions.assert_pii_redaction(candidate, 0.65)
    end

    test "silent mode only emits telemetry" do
      Application.put_env(:prismatic_visitor_intelligence, :epistemic_assertions,
        enabled: true,
        mode: :silent
      )

      candidate = %{name: "John Doe", email: "john@example.com"}

      # Should return violation tuple but not log
      assert {:violation, _message, _details} = EpistemicAssertions.assert_pii_redaction(candidate, 0.65)
    end
  end

  describe "telemetry events" do
    test "emits :passed event when assertion succeeds" do
      test_pid = self()

      :telemetry.attach(
        "test-epistemic-assertion-passed",
        [:epistemic, :assertion, :passed],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :passed, measurements, metadata})
        end,
        nil
      )

      candidate = %{
        name: "John Doe",
        email: "john@example.com"
      }

      EpistemicAssertions.assert_pii_redaction(candidate, 0.85)

      assert_receive {:telemetry_event, :passed, measurements, metadata}
      assert measurements.count == 1
      assert metadata.assertion_type == :pii_redaction

      :telemetry.detach("test-epistemic-assertion-passed")
    end

    test "emits :violation event when assertion fails (warning mode)" do
      Application.put_env(:prismatic_visitor_intelligence, :epistemic_assertions,
        enabled: true,
        mode: :warning
      )

      test_pid = self()

      :telemetry.attach(
        "test-epistemic-assertion-violation",
        [:epistemic, :assertion, :violation],
        fn _event_name, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, :violation, measurements, metadata})
        end,
        nil
      )

      candidate = %{name: "John Doe", email: "john@example.com"}
      EpistemicAssertions.assert_pii_redaction(candidate, 0.65)

      assert_receive {:telemetry_event, :violation, measurements, metadata}
      assert measurements.count == 1
      assert metadata.assertion_type == :pii_redaction

      :telemetry.detach("test-epistemic-assertion-violation")
    end
  end
end
