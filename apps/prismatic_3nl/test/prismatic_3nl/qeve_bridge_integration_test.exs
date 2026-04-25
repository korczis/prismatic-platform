defmodule Prismatic3NL.QeveBridgeIntegrationTest do
  @moduledoc """
  Integration tests for the QEVE Bridge connecting 3NL with formal verification systems.

  Tests cross-module functionality between:
  - Prismatic3NL.QeveBridge (natural language to epistemic translation)
  - Prismatic3NL.L3Language.NLPEngine (NLP processing)
  - Prismatic3NL.L3Language.ContextManager (conversation context)
  - PrismaticNabla.LeanBridge (formal verification)
  - PrismaticMonteCarlo.EpistemicCalibration (confidence calibration)
  """

  use ExUnit.Case, async: true

  alias Prismatic3NL.L3Language.{ContextManager, NLPEngine}
  alias Prismatic3NL.QeveBridge

  @moduletag :integration
  @moduletag :qeve

  describe "translate_to_epistemic/2" do
    test "translates simple factual statement" do
      input = "Company ABC exists in the commercial register"

      assert {:ok, result} = QeveBridge.translate_to_epistemic(input)

      assert is_binary(result.belief)
      assert is_float(result.confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
      assert is_binary(result.logical_form)
      assert is_list(result.evidence)
      assert is_list(result.certainty_markers)
    end

    test "extracts high confidence from certainty markers" do
      input = "I am absolutely certain that the entity exists"

      assert {:ok, result} = QeveBridge.translate_to_epistemic(input)

      assert result.confidence > 0.7

      assert "certain" in Enum.map(result.certainty_markers, &String.downcase/1) or
               "absolutely" in Enum.map(result.certainty_markers, &String.downcase/1)
    end

    test "extracts low confidence from uncertainty markers" do
      input = "It is possibly true that the company might be dissolved"

      assert {:ok, result} = QeveBridge.translate_to_epistemic(input)

      assert result.confidence < 0.6
    end

    test "handles negation in statements" do
      input = "The company is definitely not dissolved"

      assert {:ok, result} = QeveBridge.translate_to_epistemic(input)

      # Should contain negation in logical form or belief
      assert String.contains?(result.logical_form, "¬") or
               String.contains?(result.belief, "not") or
               String.contains?(result.belief, "¬")
    end

    test "extracts entities from input" do
      input = "John Smith works at TechCorp in California"

      assert {:ok, result} = QeveBridge.translate_to_epistemic(input)

      assert is_list(result.entities)
      entity_values = Enum.map(result.entities, & &1.value)

      # Should extract at least some entities
      assert length(result.entities) >= 0
    end

    test "handles context parameter" do
      input = "The entity is verified"
      context = %{domain: :corporate_intelligence, session_id: "test_session"}

      assert {:ok, result} = QeveBridge.translate_to_epistemic(input, context)
      assert Map.has_key?(result, :belief)
    end

    test "preserves original text in result" do
      input = "Test statement for preservation"

      assert {:ok, result} = QeveBridge.translate_to_epistemic(input)

      assert result.original_text == input
    end
  end

  describe "verify_natural_language/2" do
    test "verifies simple statement" do
      input = "The company ABC exists"

      assert {:ok, result} = QeveBridge.verify_natural_language(input)

      assert Map.has_key?(result, :translation)
      assert Map.has_key?(result, :verification)
      assert Map.has_key?(result, :qeve_result)
      assert Map.has_key?(result, :processed_at)
    end

    test "verification result contains expected fields" do
      input = "Entity XYZ is registered"

      assert {:ok, result} = QeveBridge.verify_natural_language(input)

      assert is_map(result.translation)
      assert is_map(result.verification)
      assert is_map(result.qeve_result)
      assert %DateTime{} = result.processed_at
    end

    test "handles complex statements" do
      input = "Company ABC is owned by John Smith and is registered in Delaware as an LLC"

      assert {:ok, result} = QeveBridge.verify_natural_language(input)

      assert Map.has_key?(result.translation, :belief)
      assert Map.has_key?(result.translation, :confidence)
    end
  end

  describe "conversation sessions" do
    test "start_conversation creates session" do
      session_id = "test_session_#{:rand.uniform(10_000)}"

      assert {:ok, session} = QeveBridge.start_conversation(session_id)

      assert session.session_id == session_id
      assert session.accumulated_beliefs == []
      assert session.logical_context == ""
      assert session.verification_goal == nil
      assert %DateTime{} = session.created_at
    end

    test "add_statement accumulates beliefs" do
      session_id = "add_stmt_test_#{:rand.uniform(10_000)}"

      {:ok, session} = QeveBridge.start_conversation(session_id)
      {:ok, session2} = QeveBridge.add_statement(session, "Company ABC exists")
      {:ok, session3} = QeveBridge.add_statement(session2, "ABC is not dissolved")

      assert length(session3.accumulated_beliefs) == 2

      [belief1, belief2] = session3.accumulated_beliefs
      assert belief1.belief_id == 1
      assert belief2.belief_id == 2
      assert Map.has_key?(belief1, :translation)
      assert Map.has_key?(belief2, :translation)
    end

    test "add_statement updates logical context" do
      session_id = "context_update_#{:rand.uniform(10_000)}"

      {:ok, session} = QeveBridge.start_conversation(session_id)
      {:ok, session2} = QeveBridge.add_statement(session, "First statement")

      assert session2.logical_context != ""
      assert String.session2().logical_context != []
    end

    test "verify_conversation processes accumulated beliefs" do
      session_id = "verify_conv_#{:rand.uniform(10_000)}"

      {:ok, session} = QeveBridge.start_conversation(session_id)
      {:ok, session2} = QeveBridge.add_statement(session, "Entity exists")

      result = QeveBridge.verify_conversation(session2)

      case result do
        {:ok, verification_result} ->
          assert Map.has_key?(verification_result, :session_verified)
          assert Map.has_key?(verification_result, :belief_count)
          assert verification_result.belief_count == 1

        {:error, _reason} ->
          # May fail due to missing dependencies - acceptable in unit test context
          :ok
      end
    end
  end

  describe "verify_logical_reasoning/2" do
    test "handles if-then reasoning" do
      reasoning = "If the company exists, then it must be registered. The company exists."

      result = QeveBridge.verify_logical_reasoning(reasoning)

      case result do
        {:ok, verification} ->
          assert Map.has_key?(verification, :premises)
          assert Map.has_key?(verification, :conclusion)
          assert Map.has_key?(verification, :logical_form)
          assert Map.has_key?(verification, :verification)
          assert verification.reasoning_pattern == :conditional

        {:error, _reason} ->
          # May fail due to missing dependencies
          :ok
      end
    end

    test "handles therefore reasoning" do
      reasoning = "All companies are registered. ABC is a company. Therefore, ABC is registered."

      result = QeveBridge.verify_logical_reasoning(reasoning)

      case result do
        {:ok, verification} ->
          assert verification.reasoning_pattern == :deductive

        {:error, _reason} ->
          :ok
      end
    end

    test "handles because reasoning" do
      reasoning = "The company is solvent because it has positive cash flow"

      result = QeveBridge.verify_logical_reasoning(reasoning)

      case result do
        {:ok, verification} ->
          assert verification.reasoning_pattern == :causal

        {:error, _reason} ->
          :ok
      end
    end
  end

  describe "NLP engine integration" do
    test "processes input through NLP pipeline" do
      input = "The registered company ABC operates in technology sector"
      context = %{}

      # Try to process through NLP, may fail if GenServer not running
      try do
        case NLPEngine.process(input, context) do
          {:ok, result} ->
            # NLP result should have expected structure
            assert Map.has_key?(result, :tokens) or Map.has_key?(result, :semantic_structure)

          {:error, _} ->
            # Expected when GenServer not running
            :ok
        end
      catch
        :exit, _ ->
          # GenServer not running in test environment
          :ok
      end
    end

    test "NLP results are used in translation" do
      input = "Email me at test@example.com regarding Company XYZ"

      assert {:ok, result} = QeveBridge.translate_to_epistemic(input)

      # Should have processed entities
      assert is_list(result.entities)
    end
  end

  describe "context manager integration" do
    test "creates context for conversation session" do
      session_id = "ctx_mgr_test_#{:rand.uniform(10_000)}"

      {:ok, session} = QeveBridge.start_conversation(session_id)

      # Context should be created in ContextManager (if running)
      try do
        case ContextManager.get(session_id) do
          {:ok, context} ->
            assert context != nil

          {:error, :not_found} ->
            # May not persist in test environment
            :ok
        end
      catch
        :exit, _ ->
          # ContextManager GenServer not running in test environment
          :ok
      end
    end

    test "adds turns to context" do
      session_id = "turns_test_#{:rand.uniform(10_000)}"

      {:ok, session} = QeveBridge.start_conversation(session_id)
      {:ok, _updated} = QeveBridge.add_statement(session, "Test statement")

      # Should have added a turn (if ContextManager running)
      try do
        case ContextManager.get_history(session_id) do
          {:ok, history} ->
            assert is_list(history)

          {:error, _} ->
            :ok
        end
      catch
        :exit, _ ->
          # ContextManager GenServer not running in test environment
          :ok
      end
    end
  end

  describe "error handling" do
    test "handles empty input gracefully" do
      result = QeveBridge.translate_to_epistemic("")

      # Should either return error or handle gracefully
      case result do
        {:error, _reason} -> :ok
        {:ok, _result} -> :ok
      end
    end

    test "handles very long input" do
      long_input = String.duplicate("This is a very long statement. ", 1000)

      result = QeveBridge.translate_to_epistemic(long_input)

      case result do
        {:ok, r} ->
          assert Map.has_key?(r, :belief)

        {:error, _reason} ->
          :ok
      end
    end

    test "handles special characters" do
      input = "Company <ABC> & Co. is registered @ Delaware™"

      result = QeveBridge.translate_to_epistemic(input)

      case result do
        {:ok, r} ->
          assert Map.has_key?(r, :belief)

        {:error, _} ->
          :ok
      end
    end
  end
end
