defmodule PrismaticNabla.HypothesisTest do
  @moduledoc """
  Comprehensive tests for PrismaticNabla.Hypothesis.

  Tests hypothesis creation, validation, type enforcement,
  cross-type inference prevention, and error handling.
  """

  use ExUnit.Case, async: true
  import PrismaticNabla.TestHelpers
  alias PrismaticNabla.Hypothesis

  describe "hypothesis types" do
    test "returns all valid types" do
      types = Hypothesis.types()
      expected = [:existence, :identity, :relation, :control, :behavior, :risk]
      assert types == expected
      assert length(types) == 6
    end

    test "type list is consistent across calls" do
      types1 = Hypothesis.types()
      types2 = Hypothesis.types()
      # Types should be identical across calls
      assert types1 == types2
      # External modification shouldn't affect future calls
      modified = types1 ++ [:fake_type]
      assert Hypothesis.types() == [:existence, :identity, :relation, :control, :behavior, :risk]
      refute modified == Hypothesis.types()
    end
  end

  describe "hypothesis creation - success cases" do
    test "creates existence hypothesis with valid inputs" do
      signals = create_multimodal_signals(2)

      assert {:ok, hypothesis} = Hypothesis.create(:existence, "user_123", signals)
      assert hypothesis.type == :existence
      assert hypothesis.subject == "user_123"
      assert hypothesis.supporting_signals == signals
      assert hypothesis.state == :seeded
      assert hypothesis.confidence == 0.0
      assert String.starts_with?(hypothesis.id, "hyp-")
      # "hyp-" + 16 hex chars
      assert String.length(hypothesis.id) == 20
    end

    test "creates all six hypothesis types successfully" do
      signals = create_multimodal_signals(3)

      for type <- Hypothesis.types() do
        assert {:ok, hypothesis} = Hypothesis.create(type, "test_subject", signals)
        assert hypothesis.type == type
        assert hypothesis.subject == "test_subject"
        assert hypothesis.state == :seeded
      end
    end

    test "accepts optional statement" do
      signals = create_multimodal_signals(2)
      statement = "User exists in the system"

      {:ok, hypothesis} = Hypothesis.create(:existence, "user_123", signals, statement: statement)
      assert hypothesis.statement == statement
    end

    test "accepts optional assumptions" do
      signals = create_multimodal_signals(2)
      assumptions = [%{condition: "system_active"}, %{condition: "database_connected"}]

      {:ok, hypothesis} =
        Hypothesis.create(:existence, "user_123", signals, assumptions: assumptions)

      assert hypothesis.assumptions == assumptions
    end

    test "sets timestamps correctly" do
      signals = create_multimodal_signals(2)
      before = DateTime.utc_now()

      {:ok, hypothesis} = Hypothesis.create(:existence, "user_123", signals)

      after_time = DateTime.utc_now()
      assert DateTime.compare(hypothesis.created_at, before) in [:gt, :eq]
      assert DateTime.compare(hypothesis.created_at, after_time) in [:lt, :eq]
      assert hypothesis.created_at == hypothesis.updated_at
    end

    test "generates unique IDs" do
      signals = create_multimodal_signals(2)

      {:ok, hyp1} = Hypothesis.create(:existence, "subject1", signals)
      {:ok, hyp2} = Hypothesis.create(:existence, "subject2", signals)

      assert hyp1.id != hyp2.id
      # Both should follow format "hyp-{16 hex chars}"
      assert Regex.match?(~r/^hyp-[0-9a-f]{16}$/, hyp1.id)
      assert Regex.match?(~r/^hyp-[0-9a-f]{16}$/, hyp2.id)
    end
  end

  describe "hypothesis creation - validation failures" do
    test "rejects invalid hypothesis type" do
      signals = create_multimodal_signals(2)

      assert {:error, {:invalid_type, :invalid_type}} =
               Hypothesis.create(:invalid_type, "subject", signals)

      assert {:error, {:invalid_type, :unknown}} =
               Hypothesis.create(:unknown, "subject", signals)

      assert {:error, {:invalid_type, nil}} =
               Hypothesis.create(nil, "subject", signals)
    end

    test "rejects nil subject" do
      signals = create_multimodal_signals(2)

      assert {:error, :subject_required} = Hypothesis.create(:existence, nil, signals)
    end

    test "rejects empty string subject" do
      signals = create_multimodal_signals(2)

      assert {:error, :subject_required} = Hypothesis.create(:existence, "", signals)
    end

    test "rejects empty signals list" do
      assert {:error, :signals_required} = Hypothesis.create(:existence, "subject", [])
    end

    test "rejects insufficient signals (less than 2)" do
      single_signal = [create_signal(:textual)]

      assert {:error, :insufficient_signals} =
               Hypothesis.create(:existence, "subject", single_signal)
    end

    test "minimum 2 signals requirement" do
      one_signal = [create_signal(:textual)]
      two_signals = create_multimodal_signals(2)

      assert {:error, :insufficient_signals} =
               Hypothesis.create(:existence, "subject", one_signal)

      assert {:ok, _} = Hypothesis.create(:existence, "subject", two_signals)
    end
  end

  describe "cross-type inference prevention" do
    test "allows same-type inference" do
      signals = create_multimodal_signals(2)

      {:ok, hyp1} = Hypothesis.create(:existence, "subject1", signals)
      {:ok, hyp2} = Hypothesis.create(:existence, "subject2", signals)

      assert :ok = Hypothesis.prevent_cross_type_inference(hyp1, hyp2)
    end

    test "blocks different-type inference - existence to risk" do
      signals = create_multimodal_signals(2)

      {:ok, existence_hyp} = Hypothesis.create(:existence, "subject", signals)
      {:ok, risk_hyp} = Hypothesis.create(:risk, "subject", signals)

      assert {:violation, message} =
               Hypothesis.prevent_cross_type_inference(existence_hyp, risk_hyp)

      assert message == "Cross-type inference from existence to risk is forbidden"
    end

    test "blocks different-type inference - identity to behavior" do
      signals = create_multimodal_signals(2)

      {:ok, identity_hyp} = Hypothesis.create(:identity, "subject", signals)
      {:ok, behavior_hyp} = Hypothesis.create(:behavior, "subject", signals)

      assert {:violation, message} =
               Hypothesis.prevent_cross_type_inference(identity_hyp, behavior_hyp)

      assert message == "Cross-type inference from identity to behavior is forbidden"
    end

    test "blocks all cross-type combinations" do
      signals = create_multimodal_signals(2)
      types = Hypothesis.types()

      # Create one hypothesis of each type
      hypotheses =
        Enum.map(types, fn type ->
          {:ok, hyp} = Hypothesis.create(type, "subject", signals)
          {type, hyp}
        end)

      # Test all pairs - should block different types, allow same types
      for {type1, hyp1} <- hypotheses, {type2, hyp2} <- hypotheses do
        result = Hypothesis.prevent_cross_type_inference(hyp1, hyp2)

        if type1 == type2 do
          assert result == :ok
        else
          assert {:violation, message} = result
          assert message == "Cross-type inference from #{type1} to #{type2} is forbidden"
        end
      end
    end

    test "handles non-hypothesis inputs gracefully" do
      signals = create_multimodal_signals(2)
      {:ok, hyp} = Hypothesis.create(:existence, "subject", signals)

      # Should not crash with non-hypothesis input
      assert :ok = Hypothesis.prevent_cross_type_inference(hyp, %{not_a_hypothesis: true})
      assert :ok = Hypothesis.prevent_cross_type_inference(%{not_a_hypothesis: true}, hyp)
    end
  end

  describe "hypothesis type semantics" do
    test "existence type semantics" do
      signals = create_multimodal_signals(2)

      {:ok, hyp} =
        Hypothesis.create(:existence, "user_123", signals,
          statement: "User 123 exists in the system"
        )

      assert hyp.type == :existence
      assert hyp.statement =~ "exists"
    end

    test "identity type semantics" do
      signals = create_multimodal_signals(2)

      {:ok, hyp} =
        Hypothesis.create(:identity, "account_A", signals,
          statement: "Account A is controlled by Person B"
        )

      assert hyp.type == :identity
      assert hyp.statement =~ "controlled by"
    end

    test "relation type semantics" do
      signals = create_multimodal_signals(2)

      {:ok, hyp} =
        Hypothesis.create(:relation, "company_A", signals,
          statement: "Company A is subsidiary of Company B"
        )

      assert hyp.type == :relation
      assert hyp.statement =~ "subsidiary"
    end

    test "control type semantics" do
      signals = create_multimodal_signals(2)

      {:ok, hyp} =
        Hypothesis.create(:control, "entity_X", signals,
          statement: "Entity X controls voting rights"
        )

      assert hyp.type == :control
      assert hyp.statement =~ "controls"
    end

    test "behavior type semantics" do
      signals = create_multimodal_signals(2)

      {:ok, hyp} =
        Hypothesis.create(:behavior, "account_123", signals,
          statement: "Account shows money laundering pattern"
        )

      assert hyp.type == :behavior
      assert hyp.statement =~ "pattern"
    end

    test "risk type semantics" do
      signals = create_multimodal_signals(2)

      {:ok, hyp} =
        Hypothesis.create(:risk, "transaction_456", signals,
          statement: "Transaction poses high fraud risk"
        )

      assert hyp.type == :risk
      assert hyp.statement =~ "risk"
    end
  end

  describe "complex validation scenarios" do
    test "handles complex subjects" do
      signals = create_multimodal_signals(2)

      # Map subject
      map_subject = %{entity_id: "123", entity_type: "user"}
      {:ok, hyp} = Hypothesis.create(:existence, map_subject, signals)
      assert hyp.subject == map_subject

      # List subject
      list_subject = ["user", "123", "active"]
      {:ok, hyp} = Hypothesis.create(:existence, list_subject, signals)
      assert hyp.subject == list_subject

      # Atom subject
      {:ok, hyp} = Hypothesis.create(:existence, :system_user, signals)
      assert hyp.subject == :system_user
    end

    test "handles large signal sets" do
      large_signal_set =
        1..50
        |> Enum.map(fn i ->
          create_signal(:textual, 0.8, content: "Signal #{i}")
        end)

      {:ok, hyp} = Hypothesis.create(:existence, "massive_entity", large_signal_set)
      assert length(hyp.supporting_signals) == 50
      assert hyp.type == :existence
    end

    test "preserves signal order and content" do
      signals = [
        create_signal(:textual, 0.9, content: "First signal"),
        create_signal(:visual, 0.8, content: "Second signal"),
        create_signal(:auditory, 0.7, content: "Third signal")
      ]

      {:ok, hyp} = Hypothesis.create(:existence, "ordered_entity", signals)

      assert length(hyp.supporting_signals) == 3
      assert Enum.at(hyp.supporting_signals, 0).content == "First signal"
      assert Enum.at(hyp.supporting_signals, 1).content == "Second signal"
      assert Enum.at(hyp.supporting_signals, 2).content == "Third signal"
    end
  end

  describe "struct field validation" do
    test "enforces required keys" do
      # This tests the @enforce_keys behavior using struct!/2 to defer to runtime
      assert_raise ArgumentError, fn ->
        struct!(Hypothesis, %{})
      end

      assert_raise ArgumentError, fn ->
        struct!(Hypothesis, %{id: "hyp-123"})
      end

      assert_raise ArgumentError, fn ->
        struct!(Hypothesis, %{id: "hyp-123", type: :existence})
      end

      # All required keys present - should work
      hyp =
        struct!(Hypothesis, %{
          id: "hyp-123",
          type: :existence,
          subject: "test"
        })

      assert hyp.id == "hyp-123"
    end

    test "has correct default values" do
      hyp =
        struct!(Hypothesis, %{
          id: "hyp-123",
          type: :existence,
          subject: "test"
        })

      assert hyp.statement == ""
      assert hyp.assumptions == []
      assert hyp.supporting_signals == []
      assert hyp.confidence == 0.0
      assert hyp.state == :seeded
      assert hyp.created_at == nil
      assert hyp.updated_at == nil
    end
  end

  describe "test helper integration" do
    test "create_hypothesis test helper works" do
      hyp = create_hypothesis(:existence, subject: "test_entity")

      assert %Hypothesis{} = hyp
      assert hyp.type == :existence
      assert hyp.subject == "test_entity"
      # From test helper
      assert length(hyp.supporting_signals) >= 2
    end

    test "create_all_hypothesis_types test helper works" do
      all_hypotheses = create_all_hypothesis_types()

      assert length(all_hypotheses) == 6
      types = Enum.map(all_hypotheses, & &1.type)
      assert Enum.sort(types) == Enum.sort(Hypothesis.types())

      # Each should have unique subject
      subjects = Enum.map(all_hypotheses, & &1.subject)
      assert length(Enum.uniq(subjects)) == 6
    end

    test "create_hypothesis with custom options" do
      hyp =
        create_hypothesis(:risk,
          subject: "dangerous_transaction",
          statement: "High risk transaction detected"
        )

      assert hyp.type == :risk
      assert hyp.subject == "dangerous_transaction"
      assert hyp.statement == "High risk transaction detected"
    end
  end

  describe "edge cases and error handling" do
    test "handles unicode subjects" do
      signals = create_multimodal_signals(2)
      unicode_subject = "用户123"

      {:ok, hyp} = Hypothesis.create(:existence, unicode_subject, signals)
      assert hyp.subject == unicode_subject
    end

    test "handles very long subjects" do
      signals = create_multimodal_signals(2)
      long_subject = String.duplicate("a", 1000)

      {:ok, hyp} = Hypothesis.create(:existence, long_subject, signals)
      assert hyp.subject == long_subject
    end

    test "handles signals with missing fields gracefully" do
      incomplete_signals = [
        # Missing confidence
        %{modality: :textual},
        # Missing modality
        %{confidence: 0.8}
      ]

      # Should still create hypothesis - validation of signal completeness
      # is handled at the processing level, not creation level
      {:ok, hyp} = Hypothesis.create(:existence, "test", incomplete_signals)
      assert hyp.supporting_signals == incomplete_signals
    end
  end
end
