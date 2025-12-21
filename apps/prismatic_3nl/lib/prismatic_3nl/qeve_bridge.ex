defmodule Prismatic3NL.QeveBridge do
  @moduledoc """
  Bridge between 3NL natural language processing and QEVE epistemic verification.

  Provides translation of natural language statements into epistemic beliefs,
  verification of natural language reasoning, and conversation session management
  for multi-turn epistemic dialogues.

  ## Features

  - **Natural Language to Epistemic Translation**: Convert NL to beliefs
  - **Verification**: Verify natural language statements
  - **Conversation Sessions**: Multi-turn epistemic dialogues
  - **Logical Reasoning Verification**: Verify if-then, therefore, because patterns

  ## Integration

  This module integrates with:
  - `Prismatic3NL.L3Language.NLPEngine` for NLP processing
  - `Prismatic3NL.L3Language.ContextManager` for conversation context
  - `PrismaticNabla.LeanBridge` for formal verification
  - `PrismaticMonteCarlo.EpistemicCalibration` for confidence calibration
  """

  alias Prismatic3NL.L3Language.{NLPEngine, ContextManager}

  @type epistemic_translation :: %{
          belief: String.t(),
          confidence: float(),
          logical_form: String.t(),
          evidence: [map()],
          certainty_markers: [String.t()],
          entities: [map()],
          original_text: String.t()
        }

  @type verification_result :: %{
          translation: epistemic_translation(),
          verification: map(),
          qeve_result: map(),
          processed_at: DateTime.t()
        }

  @type conversation_session :: %{
          session_id: String.t(),
          accumulated_beliefs: [map()],
          logical_context: String.t(),
          verification_goal: String.t() | nil,
          created_at: DateTime.t()
        }

  @type logical_verification :: %{
          premises: [String.t()],
          conclusion: String.t() | nil,
          logical_form: String.t(),
          verification: map(),
          reasoning_pattern: atom()
        }

  # Certainty markers for confidence extraction
  @high_certainty_markers ~w(certain definitely absolutely sure certainly clearly obviously)
  @low_certainty_markers ~w(possibly maybe might perhaps probably uncertain unclear)

  # ============================================================================
  # Natural Language to Epistemic Translation
  # ============================================================================

  @doc """
  Translates a natural language statement into an epistemic belief.

  Extracts the core proposition, confidence level, entities, and evidence
  from the natural language input.

  ## Options

  - `:context` - Additional context for translation

  ## Examples

      iex> {:ok, result} = QeveBridge.translate_to_epistemic("Company ABC exists")
      iex> is_binary(result.belief)
      true
      iex> result.confidence >= 0.0 and result.confidence <= 1.0
      true
  """
  @spec translate_to_epistemic(String.t(), map()) ::
          {:ok, epistemic_translation()} | {:error, term()}
  def translate_to_epistemic(input, context \\ %{}) do
    # Process through NLP engine (with fallback for standalone operation)
    nlp_result = process_nlp(input, context)

    # Extract certainty markers
    certainty_markers = extract_certainty_markers(input)

    # Calculate confidence from markers
    confidence = calculate_confidence_from_markers(certainty_markers)

    # Extract entities
    entities = extract_entities(nlp_result)

    # Generate logical form
    logical_form = generate_logical_form(input, nlp_result)

    # Generate belief proposition
    belief = generate_belief(input, nlp_result)

    # Extract evidence markers
    evidence = extract_evidence(input)

    {:ok,
     %{
       belief: belief,
       confidence: confidence,
       logical_form: logical_form,
       evidence: evidence,
       certainty_markers: certainty_markers,
       entities: entities,
       original_text: input
     }}
  end

  # ============================================================================
  # Natural Language Verification
  # ============================================================================

  @doc """
  Verifies a natural language statement by translating it to epistemic form
  and running verification.

  ## Examples

      iex> {:ok, result} = QeveBridge.verify_natural_language("The company exists")
      iex> Map.has_key?(result, :translation)
      true
      iex> Map.has_key?(result, :verification)
      true
  """
  @spec verify_natural_language(String.t(), map()) ::
          {:ok, verification_result()} | {:error, term()}
  def verify_natural_language(input, context \\ %{}) do
    now = DateTime.utc_now()

    # First translate to epistemic
    {:ok, translation} = translate_to_epistemic(input, context)

    # Create verification request
    verification = perform_verification(translation)

    # Generate QEVE result
    qeve_result = generate_qeve_result(translation, verification)

    {:ok,
     %{
       translation: translation,
       verification: verification,
       qeve_result: qeve_result,
       processed_at: now
     }}
  end

  # ============================================================================
  # Conversation Sessions
  # ============================================================================

  @doc """
  Starts a new conversation session for multi-turn epistemic dialogue.

  ## Examples

      iex> {:ok, session} = QeveBridge.start_conversation("session_123")
      iex> session.session_id == "session_123"
      true
      iex> session.accumulated_beliefs == []
      true
  """
  @spec start_conversation(String.t(), keyword()) ::
          {:ok, conversation_session()} | {:error, term()}
  def start_conversation(session_id, opts \\ []) do
    now = DateTime.utc_now()
    language = Keyword.get(opts, :language, :en)

    # Initialize context manager (with fallback for standalone operation)
    try_context_manager_create(session_id, language: language)

    {:ok,
     %{
       session_id: session_id,
       accumulated_beliefs: [],
       logical_context: "",
       verification_goal: nil,
       created_at: now
     }}
  end

  @doc """
  Adds a statement to an existing conversation session.

  Translates the statement to epistemic form and accumulates it.

  ## Examples

      iex> {:ok, session} = QeveBridge.start_conversation("test")
      iex> {:ok, updated} = QeveBridge.add_statement(session, "Entity X exists")
      iex> length(updated.accumulated_beliefs) == 1
      true
  """
  @spec add_statement(conversation_session(), String.t()) ::
          {:ok, conversation_session()} | {:error, term()}
  def add_statement(session, statement) do
    # Translate statement
    {:ok, translation} = translate_to_epistemic(statement, %{})

    # Add to context manager (with fallback for standalone operation)
    try_context_manager_add_turn(session.session_id, :user, statement)

    # Create belief entry
    belief_id = length(session.accumulated_beliefs) + 1

    belief_entry = %{
      belief_id: belief_id,
      statement: statement,
      translation: translation,
      added_at: DateTime.utc_now()
    }

    # Update logical context
    new_context = update_logical_context(session.logical_context, translation)

    updated_session = %{
      session
      | accumulated_beliefs: session.accumulated_beliefs ++ [belief_entry],
        logical_context: new_context
    }

    {:ok, updated_session}
  end

  @doc """
  Verifies all accumulated beliefs in a conversation session.

  ## Examples

      iex> {:ok, session} = QeveBridge.start_conversation("test")
      iex> {:ok, session} = QeveBridge.add_statement(session, "Entity exists")
      iex> {:ok, result} = QeveBridge.verify_conversation(session)
      iex> result.belief_count == 1
      true
  """
  @spec verify_conversation(conversation_session()) ::
          {:ok, map()} | {:error, term()}
  def verify_conversation(session) do
    beliefs = session.accumulated_beliefs

    # Verify each belief
    verifications =
      Enum.map(beliefs, fn b ->
        translation = b.translation
        verification = perform_verification(translation)
        %{belief_id: b.belief_id, verified: verification.verified}
      end)

    # Calculate overall result
    all_verified = Enum.all?(verifications, & &1.verified)

    {:ok,
     %{
       session_verified: all_verified,
       belief_count: length(beliefs),
       verifications: verifications,
       session_id: session.session_id,
       verified_at: DateTime.utc_now()
     }}
  end

  # ============================================================================
  # Logical Reasoning Verification
  # ============================================================================

  @doc """
  Verifies logical reasoning patterns in natural language.

  Detects and verifies patterns like:
  - Conditional (if-then)
  - Deductive (therefore, thus)
  - Causal (because, since)

  ## Examples

      iex> input = "If the company exists, then it is registered"
      iex> {:ok, result} = QeveBridge.verify_logical_reasoning(input)
      iex> result.reasoning_pattern == :conditional
      true
  """
  @spec verify_logical_reasoning(String.t(), map()) ::
          {:ok, logical_verification()} | {:error, term()}
  def verify_logical_reasoning(input, _opts \\ %{}) do
    # Detect reasoning pattern
    pattern = detect_reasoning_pattern(input)

    # Parse premises and conclusion based on pattern
    {premises, conclusion} = parse_reasoning_components(input, pattern)

    # Generate logical form
    logical_form = generate_reasoning_logical_form(premises, conclusion, pattern)

    # Verify the reasoning
    verification = verify_reasoning_validity(premises, conclusion, pattern)

    {:ok,
     %{
       premises: premises,
       conclusion: conclusion,
       logical_form: logical_form,
       verification: verification,
       reasoning_pattern: pattern
     }}
  end

  # ============================================================================
  # Private Functions - NLP Processing (with fallback for standalone operation)
  # ============================================================================

  defp process_nlp(input, context) do
    # Try to use NLPEngine if available, otherwise fallback to basic processing
    if Code.ensure_loaded?(NLPEngine) and function_exported?(NLPEngine, :process, 3) do
      case NLPEngine.process(input, context, []) do
        {:ok, result} -> result
        {:error, _} -> basic_nlp_result(input)
      end
    else
      basic_nlp_result(input)
    end
  end

  defp basic_nlp_result(input) do
    %{
      tokens: String.split(input, ~r/\s+/),
      entities: [],
      sentiment: :neutral,
      intent: :unknown
    }
  end

  defp try_context_manager_create(session_id, opts) do
    # Try to use ContextManager if available, otherwise silently skip
    if Code.ensure_loaded?(ContextManager) and function_exported?(ContextManager, :create, 2) do
      ContextManager.create(session_id, opts)
    else
      :ok
    end
  end

  defp try_context_manager_add_turn(session_id, role, content) do
    # Try to use ContextManager if available, otherwise silently skip
    if Code.ensure_loaded?(ContextManager) and function_exported?(ContextManager, :add_turn, 3) do
      ContextManager.add_turn(session_id, role, content)
    else
      :ok
    end
  end

  # ============================================================================
  # Private Functions - Certainty Extraction
  # ============================================================================

  defp extract_certainty_markers(input) do
    words = String.downcase(input) |> String.split(~r/\s+/)

    high_found = Enum.filter(@high_certainty_markers, fn m -> m in words end)
    low_found = Enum.filter(@low_certainty_markers, fn m -> m in words end)

    high_found ++ low_found
  end

  defp calculate_confidence_from_markers(markers) do
    if Enum.empty?(markers) do
      0.5  # Default neutral confidence
    else
      high_count = Enum.count(markers, fn m -> m in @high_certainty_markers end)
      low_count = Enum.count(markers, fn m -> m in @low_certainty_markers end)

      base = 0.5
      high_boost = high_count * 0.15
      low_penalty = low_count * 0.15

      result = base + high_boost - low_penalty
      Float.round(max(0.1, min(0.95, result)), 2)
    end
  end

  # ============================================================================
  # Private Functions - Entity Extraction
  # ============================================================================

  defp extract_entities(nlp_result) do
    # Get entities from NLP result if available
    entities = Map.get(nlp_result, :entities, [])

    if is_list(entities) do
      Enum.map(entities, fn e ->
        %{
          type: Map.get(e, :type, :unknown),
          value: Map.get(e, :value, ""),
          position: Map.get(e, :position, nil)
        }
      end)
    else
      []
    end
  end

  # ============================================================================
  # Private Functions - Logical Form Generation
  # ============================================================================

  defp generate_logical_form(input, _nlp_result) do
    # Check for negation
    has_negation = String.contains?(String.downcase(input), ["not", "no", "never", "n't"])

    # Extract subject and predicate (simplified)
    words = String.split(input, ~r/\s+/)

    # Find main verb position
    verb_patterns = ~w(is are was were has have had does do did exists exist)
    verb_idx = Enum.find_index(words, fn w -> String.downcase(w) in verb_patterns end)

    {subject, predicate} =
      if verb_idx do
        subj = words |> Enum.take(verb_idx) |> Enum.join(" ")
        pred = words |> Enum.drop(verb_idx) |> Enum.join(" ")
        {subj, pred}
      else
        {Enum.take(words, 2) |> Enum.join(" "), Enum.drop(words, 2) |> Enum.join(" ")}
      end

    # Generate logical form
    if has_negation do
      "¬(#{sanitize_proposition(subject)} ∧ #{sanitize_proposition(predicate)})"
    else
      "#{sanitize_proposition(subject)} ∧ #{sanitize_proposition(predicate)}"
    end
  end

  defp sanitize_proposition(text) do
    text
    |> String.trim()
    |> String.replace(~r/[^a-zA-Z0-9_\s]/, "")
    |> String.replace(~r/\s+/, "_")
    |> String.downcase()
  end

  defp generate_belief(input, _nlp_result) do
    # Normalize the input to a belief statement
    input
    |> String.trim()
    |> String.replace(~r/[.!?]+$/, "")
    |> String.downcase()
  end

  # ============================================================================
  # Private Functions - Evidence Extraction
  # ============================================================================

  defp extract_evidence(input) do
    # Look for evidence markers
    evidence_markers = ["according to", "based on", "verified by", "confirmed by", "from"]

    evidence =
      Enum.flat_map(evidence_markers, fn marker ->
        if String.contains?(String.downcase(input), marker) do
          [%{marker: marker, source: "inferred", confidence: 0.7}]
        else
          []
        end
      end)

    if Enum.empty?(evidence) do
      [%{source: "statement", confidence: 0.5}]
    else
      evidence
    end
  end

  # ============================================================================
  # Private Functions - Verification
  # ============================================================================

  defp perform_verification(translation) do
    # Simplified verification
    confidence = translation.confidence

    %{
      verified: confidence > 0.3,
      confidence_check: confidence,
      logical_form_valid: String.length(translation.logical_form) > 0,
      evidence_present: not Enum.empty?(translation.evidence)
    }
  end

  defp generate_qeve_result(translation, verification) do
    %{
      belief_validated: verification.verified,
      epistemic_confidence: translation.confidence,
      formal_verification: verification.logical_form_valid,
      evidence_strength: if(verification.evidence_present, do: 0.7, else: 0.3),
      qeve_score: calculate_qeve_score(translation, verification)
    }
  end

  defp calculate_qeve_score(translation, verification) do
    base_score = translation.confidence * 0.4

    logic_bonus = if verification.logical_form_valid, do: 0.2, else: 0.0
    evidence_bonus = if verification.evidence_present, do: 0.2, else: 0.0
    verified_bonus = if verification.verified, do: 0.2, else: 0.0

    Float.round(base_score + logic_bonus + evidence_bonus + verified_bonus, 2)
  end

  # ============================================================================
  # Private Functions - Context Management
  # ============================================================================

  defp update_logical_context(current_context, translation) do
    new_belief = translation.belief
    new_form = translation.logical_form

    if String.length(current_context) == 0 do
      "#{new_belief} [#{new_form}]"
    else
      "#{current_context}; #{new_belief} [#{new_form}]"
    end
  end

  # ============================================================================
  # Private Functions - Reasoning Pattern Detection
  # ============================================================================

  defp detect_reasoning_pattern(input) do
    lower_input = String.downcase(input)

    cond do
      String.contains?(lower_input, ["if ", "then "]) ->
        :conditional

      String.contains?(lower_input, ["therefore", "thus", "hence", "so "]) ->
        :deductive

      String.contains?(lower_input, ["because", "since ", "due to"]) ->
        :causal

      true ->
        :declarative
    end
  end

  defp parse_reasoning_components(input, pattern) do
    lower_input = String.downcase(input)

    case pattern do
      :conditional ->
        # Parse "If X, then Y"
        parts = String.split(lower_input, ~r/then\s+/)

        if length(parts) >= 2 do
          premise = parts |> hd() |> String.replace(~r/^if\s+/, "") |> String.trim()
          conclusion = parts |> Enum.at(1) |> String.trim()
          {[premise], conclusion}
        else
          {[input], nil}
        end

      :deductive ->
        # Parse "X. Therefore, Y"
        parts = String.split(lower_input, ~r/therefore|thus|hence/)

        if length(parts) >= 2 do
          premises =
            parts
            |> hd()
            |> String.split(~r/[.;]/)
            |> Enum.map(&String.trim/1)
            |> Enum.filter(&(String.length(&1) > 0))

          conclusion = parts |> Enum.at(1) |> String.trim()
          {premises, conclusion}
        else
          {[input], nil}
        end

      :causal ->
        # Parse "X because Y"
        parts = String.split(lower_input, ~r/because|since/)

        if length(parts) >= 2 do
          conclusion = parts |> hd() |> String.trim()
          premise = parts |> Enum.at(1) |> String.trim()
          {[premise], conclusion}
        else
          {[input], nil}
        end

      _ ->
        {[input], nil}
    end
  end

  defp generate_reasoning_logical_form(premises, conclusion, pattern) do
    premise_forms = Enum.map(premises, &sanitize_proposition/1)

    case pattern do
      :conditional ->
        if conclusion do
          "#{Enum.at(premise_forms, 0)} → #{sanitize_proposition(conclusion)}"
        else
          Enum.join(premise_forms, " ∧ ")
        end

      :deductive ->
        if conclusion do
          "(#{Enum.join(premise_forms, " ∧ ")}) ⊢ #{sanitize_proposition(conclusion)}"
        else
          Enum.join(premise_forms, " ∧ ")
        end

      :causal ->
        if conclusion do
          "#{Enum.at(premise_forms, 0)} ⇒ #{sanitize_proposition(conclusion)}"
        else
          Enum.join(premise_forms, " ∧ ")
        end

      _ ->
        Enum.join(premise_forms, " ∧ ")
    end
  end

  defp verify_reasoning_validity(premises, conclusion, pattern) do
    has_premises = not Enum.empty?(premises)
    has_conclusion = conclusion != nil

    valid =
      case pattern do
        :conditional -> has_premises and has_conclusion
        :deductive -> has_premises and has_conclusion
        :causal -> has_premises
        _ -> has_premises
      end

    %{
      valid: valid,
      premises_present: has_premises,
      conclusion_present: has_conclusion,
      pattern_valid: pattern in [:conditional, :deductive, :causal, :declarative]
    }
  end

  # ============================================================================
  # Private Functions - Standalone/GenServer Fallbacks
  # ============================================================================

  defp process_nlp(input, context) do
    # Try GenServer first, fall back to standalone processing
    try do
      case NLPEngine.process(input, context) do
        {:ok, result} -> result
        {:error, _} -> standalone_nlp(input)
      end
    catch
      :exit, _ -> standalone_nlp(input)
    end
  end

  defp standalone_nlp(input) do
    # Simple standalone NLP processing without GenServer
    words = String.split(input, ~r/\s+/)
    entities = extract_standalone_entities(input)

    %{
      tokens: words,
      entities: entities,
      semantic_structure: %{
        text: input,
        word_count: length(words)
      }
    }
  end

  defp extract_standalone_entities(input) do
    # Simple regex-based entity extraction
    entities = []

    # Email extraction
    entities =
      case Regex.run(~r/[\w.+-]+@[\w.-]+\.\w+/, input) do
        [email | _] -> [%{type: :email, value: email} | entities]
        nil -> entities
      end

    # URL extraction
    entities =
      case Regex.run(~r/https?:\/\/[\w.-]+(?:\/[\w\/?&=.-]*)?/, input) do
        [url | _] -> [%{type: :url, value: url} | entities]
        nil -> entities
      end

    # Phone extraction
    entities =
      case Regex.run(~r/\+?\d{1,3}[-.\s]?\(?\d{1,4}\)?[-.\s]?\d{1,4}[-.\s]?\d{1,9}/, input) do
        [phone | _] -> [%{type: :phone, value: phone} | entities]
        nil -> entities
      end

    # Money extraction
    entities =
      case Regex.run(~r/\$[\d,]+(?:\.\d{2})?|\d+(?:,\d{3})*(?:\.\d{2})?\s*(?:USD|EUR|CZK)/, input) do
        [money | _] -> [%{type: :money, value: money} | entities]
        nil -> entities
      end

    entities
  end

  defp try_context_manager_create(session_id, opts) do
    # Try GenServer, silently ignore failures for standalone operation
    try do
      ContextManager.create(session_id, opts)
    catch
      :exit, _ -> :ok
    end
  end

  defp try_context_manager_add_turn(session_id, role, content) do
    # Try GenServer, silently ignore failures for standalone operation
    try do
      ContextManager.add_turn(session_id, role, content)
    catch
      :exit, _ -> :ok
    end
  end
end
