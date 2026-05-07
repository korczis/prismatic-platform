defmodule PrismaticAcademy.CaseTest do
  @moduledoc """
  Shared test case module for Academy tests.

  Provides common setup, teardown, and utilities for all Academy test modules.
  Follows NO MERCY doctrine: no mocks, real implementations only.
  """

  use ExUnit.CaseTemplate

  using do
    quote do
      use ExUnit.Case

      import PrismaticAcademy.TestHelpers
      import PrismaticAcademy.Factory

      alias PrismaticAcademy.{
        InterconnectionEngine,
        ProgressTracker,
        SessionManager,
        Telemetry,
        TopicRegistry
      }

      # Setup database sandbox for each test
      setup do
        # Ensure clean state for each test
        cleanup_test_data()

        # Set up sandbox mode
        :ok = Ecto.Adapters.SQL.Sandbox.checkout(Prismatic.Repo)

        # Create test data
        test_data = setup_academy_test_data()

        # Return test context
        {:ok, test_data}
      end

      # Common assertions for Academy modules
      def assert_academy_response_valid(response) do
        case response do
          {:ok, data} ->
            assert is_map(data) or is_list(data),
                   "Academy response data must be map or list"

          {:error, reason} ->
            assert is_atom(reason) or is_binary(reason) or is_map(reason),
                   "Academy error reason must be atom, string, or map"

          other ->
            flunk("Invalid Academy response format: #{inspect(other)}")
        end
      end

      def assert_confidence_valid(confidence) do
        assert is_number(confidence), "Confidence must be numeric"

        assert confidence >= 0.0 and confidence <= 1.0,
               "Confidence must be between 0.0 and 1.0, got: #{confidence}"
      end

      def assert_session_id_valid(session_id) do
        assert is_binary(session_id), "Session ID must be string"

        assert String.starts_with?(session_id, "academy_"),
               "Session ID must start with 'academy_', got: #{session_id}"
      end

      def assert_case_slug_valid(case_slug) do
        assert is_binary(case_slug), "Case slug must be string"

        assert String.match?(case_slug, ~r/^[a-z0-9-]+$/),
               "Case slug must be lowercase letters, numbers, and hyphens only"
      end

      def assert_evidence_type_valid(evidence_type) do
        valid_types = [
          "signal_correlation",
          "confidence_assessment",
          "source_reliability",
          "decision_justification",
          "risk_correlation",
          "compliance_mapping",
          "business_impact",
          "formal_proof",
          "quantitative_analysis"
        ]

        assert evidence_type in valid_types,
               "Evidence type '#{evidence_type}' not in valid types: #{inspect(valid_types)}"
      end
    end
  end

  setup_all do
    # Start Academy application if not already started
    case Application.ensure_all_started(:prismatic_academy) do
      {:ok, _apps} -> :ok
      # Already started
      {:error, _reason} -> :ok
    end

    # Verify NO MERCY compliance
    PrismaticAcademy.TestHelpers.assert_no_mercy_compliance()

    :ok
  end
end
