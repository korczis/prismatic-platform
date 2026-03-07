defmodule PrismaticCrisis.NegotiationEngine do
  @moduledoc """
  Negotiation simulation engine with deterministic AI opponent behavior modeling.

  Provides the core simulation logic for negotiation training exercises,
  including session management, AI opponent response generation, offer
  processing, and cultural/psychological factor modeling across multiple
  negotiation contexts (business, diplomatic, hostage, etc.).

  ## Offer Evaluation Algorithm

  The engine evaluates offers against the opponent's profile using a weighted
  multi-factor scoring system:

    1. **Concession Analysis** - Measures how much the offer concedes relative
       to the opponent's priorities. Higher alignment = more favorable response.
    2. **Technique Effectiveness** - Evaluates whether the user's chosen
       negotiation technique is appropriate for the opponent's communication
       style and experience level.
    3. **Relationship Impact** - Tracks rapport/trust through cumulative
       relationship scoring bounded to 0-100.
    4. **Cultural Alignment** - Penalizes or rewards offers based on cultural
       protocol adherence (e.g., face-saving in diplomatic contexts).

  ## Counter-Offer Generation

  Counter-offers are generated deterministically based on:
    - Opponent risk tolerance (aggressive vs. conservative counter-proposals)
    - Current relationship score (higher trust = more generous counters)
    - Negotiation type constraints (hostage vs. business dynamics)
    - Round progression (urgency increases as rounds deplete)

  ## Outcome Determination

  Final outcomes are computed from cumulative relationship score and
  round-specific performance:
    - `:success` - Relationship score >= 70 and all priority areas addressed
    - `:partial_success` - Relationship score >= 45 or majority priorities met
    - `:failure` - Relationship score < 30 or critical escalation occurred
    - `:deadlock` - Repeated non-progress across 3+ rounds
    - `:walkaway` - Relationship score drops below 15
  """

  @type session :: %{
          id: String.t(),
          negotiation_type: atom(),
          user_id: term(),
          status: :active | :concluded | :abandoned,
          total_rounds: pos_integer(),
          current_round: non_neg_integer(),
          time_limit: pos_integer(),
          relationship_score: float(),
          opponent_profile: map(),
          available_techniques: [atom()],
          cultural_factors: [String.t()],
          round_history: [map()],
          created_at: DateTime.t()
        }

  @type offer_response :: %{
          status: :active | :concluded,
          counter_offer: map(),
          mood_change: :positive | :neutral | :negative | :frustrated,
          relationship_impact: integer(),
          outcome_probability: %{success: integer(), partial: integer(), failure: integer()},
          final_outcome: :success | :partial_success | :failure | :deadlock | :walkaway | nil,
          round: non_neg_integer(),
          analysis: map()
        }

  # Technique effectiveness matrix: {technique, opponent_style} => effectiveness_modifier
  @technique_effectiveness %{
    {:anchoring, :analytical} => 0.8,
    {:anchoring, :competitive} => 0.6,
    {:anchoring, :collaborative} => 0.4,
    {:anchoring, :assertive} => 0.5,
    {:concession_strategy, :collaborative} => 0.9,
    {:concession_strategy, :analytical} => 0.7,
    {:concession_strategy, :competitive} => 0.3,
    {:concession_strategy, :assertive} => 0.5,
    {:active_listening, :assertive} => 0.9,
    {:active_listening, :collaborative} => 0.8,
    {:active_listening, :competitive} => 0.6,
    {:active_listening, :analytical} => 0.5,
    {:mirroring, :collaborative} => 0.8,
    {:mirroring, :assertive} => 0.7,
    {:mirroring, :competitive} => 0.5,
    {:mirroring, :analytical} => 0.4,
    {:emotional_intelligence, :assertive} => 0.9,
    {:emotional_intelligence, :collaborative} => 0.8,
    {:emotional_intelligence, :competitive} => 0.4,
    {:emotional_intelligence, :analytical} => 0.3,
    {:reframing, :analytical} => 0.9,
    {:reframing, :collaborative} => 0.7,
    {:reframing, :assertive} => 0.6,
    {:reframing, :competitive} => 0.5,
    {:deadline_pressure, :competitive} => 0.7,
    {:deadline_pressure, :assertive} => 0.6,
    {:deadline_pressure, :analytical} => 0.4,
    {:deadline_pressure, :collaborative} => 0.2,
    {:analytical, :analytical} => 0.9,
    {:analytical, :collaborative} => 0.6,
    {:analytical, :assertive} => 0.5,
    {:analytical, :competitive} => 0.4
  }

  # Client API

  @doc """
  Starts a new negotiation session with an AI opponent.

  Creates a fully initialized session with opponent profile, available
  techniques, and cultural factors based on the negotiation type.

  ## Parameters

    * `negotiation_type` - Atom identifying the type:
      `:business_contract`, `:hostage_situation`, `:diplomatic_treaty`,
      `:labor_dispute`, `:merger_acquisition`
    * `user_id` - Identifier of the trainee

  ## Returns

    * `{:ok, session}` - Initialized session map
    * `{:error, :invalid_parameters}` - When type or user_id is nil
  """
  @spec start_session(atom(), term()) :: {:ok, session()} | {:error, :invalid_parameters}
  def start_session(negotiation_type, user_id) do
    if is_nil(negotiation_type) or is_nil(user_id) do
      {:error, :invalid_parameters}
    else
      session = %{
        id: generate_session_id(),
        negotiation_type: negotiation_type,
        user_id: user_id,
        status: :active,
        total_rounds: get_total_rounds(negotiation_type),
        current_round: 0,
        time_limit: get_time_limit(negotiation_type) * 60,
        relationship_score: 50.0,
        opponent_profile: generate_opponent_profile(negotiation_type),
        available_techniques: get_available_techniques(negotiation_type),
        cultural_factors: get_cultural_factors(negotiation_type),
        round_history: [],
        created_at: DateTime.utc_now()
      }

      {:ok, session}
    end
  end

  @doc """
  Processes an offer from the user and generates an AI opponent response.

  Evaluates the offer against the opponent profile, calculates relationship
  impact, generates a counter-offer, and determines whether the negotiation
  continues or concludes.

  ## Parameters

    * `session` - The current session state (map with opponent_profile,
      relationship_score, current_round, total_rounds, etc.)
    * `offer_params` - Map containing the offer details:
      * `"primary_offer"` - Main offer text/terms
      * `"technique"` - Negotiation technique used (atom)
      * `"concessions"` - List of concessions offered
      * `"conditions"` - List of conditions attached
      * `"tone"` - Communication tone (`:assertive`, `:collaborative`, etc.)

  ## Returns

    * `{:ok, response}` - Response map with counter-offer, mood, relationship impact
    * `{:error, :empty_offer}` - When offer_params is nil or empty
    * `{:error, :session_concluded}` - When session is already concluded
  """
  @spec process_offer(session() | term(), map()) :: {:ok, offer_response()} | {:error, term()}
  def process_offer(%{status: :concluded}, _offer_params), do: {:error, :session_concluded}
  def process_offer(%{status: :abandoned}, _offer_params), do: {:error, :session_concluded}

  def process_offer(session, offer_params) when is_map(session) and is_map(offer_params) do
    if offer_params == %{} do
      {:error, :empty_offer}
    else
      opponent = Map.get(session, :opponent_profile, %{})
      current_score = Map.get(session, :relationship_score, 50.0)
      current_round = Map.get(session, :current_round, 0) + 1
      total_rounds = Map.get(session, :total_rounds, 7)
      neg_type = Map.get(session, :negotiation_type, :general)

      # 1. Evaluate technique effectiveness
      technique = extract_technique(offer_params)
      opponent_style = Map.get(opponent, :communication_style, :collaborative)
      technique_score = evaluate_technique(technique, opponent_style)

      # 2. Evaluate concession alignment with opponent priorities
      concession_score = evaluate_concessions(offer_params, opponent, neg_type)

      # 3. Calculate cultural alignment
      cultural_score = evaluate_cultural_alignment(offer_params, neg_type)

      # 4. Calculate tone appropriateness
      tone = extract_tone(offer_params)
      tone_score = evaluate_tone(tone, opponent_style, current_score)

      # 5. Compute composite relationship impact
      raw_impact =
        compute_relationship_impact(
          technique_score,
          concession_score,
          cultural_score,
          tone_score
        )

      new_score = clamp(current_score + raw_impact, 0.0, 100.0)

      # 6. Determine mood based on impact direction and magnitude
      mood = determine_mood(raw_impact, new_score)

      # 7. Generate counter-offer based on opponent profile and state
      counter_offer =
        generate_counter_offer(
          offer_params,
          opponent,
          new_score,
          current_round,
          total_rounds,
          neg_type
        )

      # 8. Calculate outcome probabilities
      probabilities = calculate_outcome_probabilities(new_score, current_round, total_rounds)

      # 9. Determine if session concludes
      {status, final_outcome} =
        determine_session_status(
          new_score,
          current_round,
          total_rounds,
          Map.get(session, :round_history, []),
          raw_impact
        )

      response = %{
        status: status,
        counter_offer: counter_offer,
        mood_change: mood,
        relationship_impact: round(raw_impact),
        outcome_probability: probabilities,
        final_outcome: final_outcome,
        round: current_round,
        analysis: %{
          technique_effectiveness: Float.round(technique_score, 2),
          concession_alignment: Float.round(concession_score, 2),
          cultural_alignment: Float.round(cultural_score, 2),
          tone_appropriateness: Float.round(tone_score, 2),
          new_relationship_score: Float.round(new_score, 1)
        }
      }

      {:ok, response}
    end
  end

  def process_offer(_session_id, offer_params) do
    if is_nil(offer_params) or offer_params == %{} do
      {:error, :empty_offer}
    else
      # Legacy API: session_id passed instead of session map
      # Create a default session context for backward compatibility
      default_session = %{
        opponent_profile: %{communication_style: :collaborative, risk_tolerance: :medium},
        relationship_score: 50.0,
        current_round: 0,
        total_rounds: 7,
        negotiation_type: :general,
        round_history: [],
        status: :active
      }

      process_offer(default_session, offer_params)
    end
  end

  @doc """
  Cleans up a negotiation session, releasing any held resources.
  """
  @spec cleanup_session(term()) :: :ok
  def cleanup_session(_session_id), do: :ok

  @doc """
  Returns the updated session state after processing an offer response.

  Merges the response data back into the session for the next round.
  """
  @spec apply_response(session(), offer_response()) :: session()
  def apply_response(session, response) do
    round_record = %{
      round: response.round,
      mood: response.mood_change,
      impact: response.relationship_impact,
      counter_offer: response.counter_offer,
      analysis: response.analysis,
      timestamp: DateTime.utc_now()
    }

    %{
      session
      | current_round: response.round,
        relationship_score: response.analysis.new_relationship_score,
        status: response.status,
        round_history: Map.get(session, :round_history, []) ++ [round_record]
    }
  end

  # Evaluation Functions

  @doc false
  @spec evaluate_technique(atom() | nil, atom()) :: float()
  def evaluate_technique(nil, _opponent_style), do: 0.3

  def evaluate_technique(technique, opponent_style) do
    Map.get(@technique_effectiveness, {technique, opponent_style}, 0.4)
  end

  @doc false
  @spec evaluate_concessions(map(), map(), atom()) :: float()
  def evaluate_concessions(offer_params, opponent, neg_type) do
    priorities = Map.get(opponent, :priorities, get_opponent_priorities(neg_type))
    concessions = Map.get(offer_params, "concessions", [])
    offer_text = Map.get(offer_params, "primary_offer", "")
    combined_text = to_searchable(offer_text, concessions)

    if priorities == [] do
      0.5
    else
      matches =
        Enum.count(priorities, fn priority ->
          priority_lower = String.downcase(priority)
          keywords = String.split(priority_lower, ~r/\s+/)

          Enum.any?(keywords, fn kw ->
            String.length(kw) > 3 and String.contains?(combined_text, kw)
          end)
        end)

      min(matches / length(priorities), 1.0)
    end
  end

  @doc false
  @spec evaluate_cultural_alignment(map(), atom()) :: float()
  def evaluate_cultural_alignment(offer_params, :diplomatic_treaty) do
    tone = extract_tone(offer_params)
    text = Map.get(offer_params, "primary_offer", "")
    lower = String.downcase(text)

    base = 0.4

    # Formal language bonus
    formal_bonus = if tone in [:formal, :collaborative, :respectful], do: 0.2, else: 0.0

    # Face-saving language detection
    face_saving =
      if String.contains?(lower, "mutual") or
           String.contains?(lower, "respect") or
           String.contains?(lower, "honor") or
           String.contains?(lower, "together"), do: 0.2, else: 0.0

    # Aggressive language penalty
    penalty = if tone in [:aggressive, :demanding], do: -0.3, else: 0.0

    clamp(base + formal_bonus + face_saving + penalty, 0.0, 1.0)
  end

  def evaluate_cultural_alignment(offer_params, :hostage_situation) do
    tone = extract_tone(offer_params)

    case tone do
      :empathetic -> 0.9
      :calm -> 0.8
      :collaborative -> 0.7
      :assertive -> 0.4
      :aggressive -> 0.1
      _ -> 0.5
    end
  end

  def evaluate_cultural_alignment(_offer_params, _neg_type), do: 0.6

  # Private Functions

  defp extract_technique(offer_params) do
    case Map.get(offer_params, "technique") do
      nil -> nil
      t when is_atom(t) -> t
      t when is_binary(t) -> safe_to_existing_atom(t)
    end
  end

  defp extract_tone(offer_params) do
    case Map.get(offer_params, "tone") do
      nil -> :neutral
      t when is_atom(t) -> t
      t when is_binary(t) -> safe_to_existing_atom(t) || :neutral
    end
  end

  defp safe_to_existing_atom(str) do
    try do
      String.to_existing_atom(str)
    rescue
      ArgumentError -> nil
    end
  end

  defp evaluate_tone(:collaborative, :collaborative, _score), do: 0.9
  defp evaluate_tone(:collaborative, :assertive, _score), do: 0.7
  defp evaluate_tone(:assertive, :competitive, _score), do: 0.7
  defp evaluate_tone(:assertive, :assertive, _score), do: 0.6
  defp evaluate_tone(:empathetic, :assertive, _score), do: 0.8
  defp evaluate_tone(:empathetic, :collaborative, _score), do: 0.7
  defp evaluate_tone(:aggressive, _, score) when score < 30, do: 0.1
  defp evaluate_tone(:aggressive, :competitive, _score), do: 0.4
  defp evaluate_tone(:aggressive, _, _score), do: 0.2
  defp evaluate_tone(:neutral, _, _score), do: 0.5
  defp evaluate_tone(_, _, _score), do: 0.5

  defp compute_relationship_impact(technique, concession, cultural, tone) do
    # Weighted composite: technique 25%, concession 30%, cultural 20%, tone 25%
    raw = technique * 0.25 + concession * 0.30 + cultural * 0.20 + tone * 0.25
    # Map 0.0-1.0 score to -20..+20 impact range
    (raw - 0.5) * 40
  end

  defp determine_mood(impact, _score) when impact >= 10, do: :positive
  defp determine_mood(impact, _score) when impact >= -3, do: :neutral
  defp determine_mood(impact, _score) when impact >= -10, do: :negative
  defp determine_mood(_impact, _score), do: :frustrated

  defp generate_counter_offer(offer_params, opponent, rel_score, round, total, neg_type) do
    risk = Map.get(opponent, :risk_tolerance, :medium)
    priorities = Map.get(opponent, :priorities, get_opponent_priorities(neg_type))

    # Generosity factor: higher relationship = more generous, later rounds = more urgent
    generosity = rel_score / 100.0
    urgency = round / max(total, 1)

    risk_mod =
      case risk do
        :very_high -> 0.3
        :high -> 0.5
        :medium -> 0.7
        :low -> 0.9
      end

    # Counter-offer adjusts original offer based on opponent behavior
    primary = Map.get(offer_params, "primary_offer", "")

    adjustment =
      cond do
        generosity > 0.7 -> "Accepts most terms with minor adjustments"
        generosity > 0.5 -> "Proposes moderate modifications to key terms"
        generosity > 0.3 -> "Pushes back significantly on main points"
        true -> "Rejects most terms and presents alternative framework"
      end

    conditions =
      cond do
        urgency > 0.8 and generosity > 0.5 ->
          ["Final round concession: expedited timeline"]

        risk_mod < 0.6 ->
          ["Demands additional guarantees", "Requires performance milestones"]

        true ->
          Enum.take(priorities, min(2, length(priorities)))
          |> Enum.map(&"Requires attention to: #{&1}")
      end

    %{
      "primary_offer" => "Counter to '#{String.slice(primary, 0..60)}': #{adjustment}",
      "conditions" => conditions,
      "rationale" => build_rationale(generosity, urgency, risk_mod),
      "generosity_factor" => Float.round(generosity * risk_mod, 2),
      "urgency_factor" => Float.round(urgency, 2)
    }
  end

  defp build_rationale(generosity, urgency, _risk) do
    cond do
      generosity > 0.7 and urgency > 0.5 ->
        "Given the productive dialogue and limited remaining time, we see value in reaching agreement."

      generosity > 0.5 ->
        "We appreciate the progress made and propose these adjustments to better serve both parties."

      urgency > 0.7 ->
        "Time constraints require us to focus on essential terms. Let's prioritize the key issues."

      true ->
        "Our position requires further consideration of core priorities before we can advance."
    end
  end

  defp calculate_outcome_probabilities(score, round, total) do
    progress = if total > 0, do: round / total, else: 0.5
    base_success = clamp(score * 1.2 - 10, 5, 95) |> round()
    base_partial = clamp(30 + (score - 50) * 0.5 + progress * 10, 5, 50) |> round()
    base_failure = clamp(100 - base_success - base_partial, 5, 80) |> round()

    %{
      success: base_success,
      partial: base_partial,
      failure: base_failure
    }
  end

  defp determine_session_status(score, round, total, _history, _impact) when round >= total do
    outcome =
      cond do
        score >= 70 -> :success
        score >= 45 -> :partial_success
        true -> :failure
      end

    {:concluded, outcome}
  end

  defp determine_session_status(score, _round, _total, _history, _impact) when score <= 15 do
    {:concluded, :walkaway}
  end

  defp determine_session_status(_score, round, _total, history, _impact) when round >= 3 do
    # Check for deadlock: 3 consecutive rounds with minimal movement
    recent = Enum.take(history, -3)

    if length(recent) >= 3 do
      impacts = Enum.map(recent, fn r -> abs(Map.get(r, :impact, 0)) end)
      avg_movement = Enum.sum(impacts) / length(impacts)

      if avg_movement < 2.0 do
        {:concluded, :deadlock}
      else
        {:active, nil}
      end
    else
      {:active, nil}
    end
  end

  defp determine_session_status(_score, _round, _total, _history, _impact) do
    {:active, nil}
  end

  # Session setup helpers

  @spec generate_session_id() :: String.t()
  defp generate_session_id do
    "neg_#{8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)}"
  end

  @spec get_total_rounds(atom()) :: pos_integer()
  defp get_total_rounds(:business_contract), do: 8
  defp get_total_rounds(:hostage_situation), do: 6
  defp get_total_rounds(:diplomatic_treaty), do: 10
  defp get_total_rounds(:labor_dispute), do: 8
  defp get_total_rounds(:merger_acquisition), do: 9
  defp get_total_rounds(_), do: 7

  @spec get_time_limit(atom()) :: pos_integer()
  defp get_time_limit(:business_contract), do: 60
  defp get_time_limit(:diplomatic_treaty), do: 90
  defp get_time_limit(:hostage_situation), do: 30
  defp get_time_limit(:merger_acquisition), do: 75
  defp get_time_limit(_), do: 45

  @spec generate_opponent_profile(atom()) :: map()
  defp generate_opponent_profile(negotiation_type) do
    {style, risk, experience} = opponent_traits(negotiation_type)

    %{
      communication_style: style,
      risk_tolerance: risk,
      priorities: get_opponent_priorities(negotiation_type),
      cultural_background: get_cultural_background(negotiation_type),
      experience_level: experience
    }
  end

  defp opponent_traits(:business_contract), do: {:analytical, :medium, :senior}
  defp opponent_traits(:hostage_situation), do: {:assertive, :very_high, :junior}
  defp opponent_traits(:diplomatic_treaty), do: {:collaborative, :low, :expert}
  defp opponent_traits(:labor_dispute), do: {:competitive, :medium, :senior}
  defp opponent_traits(:merger_acquisition), do: {:analytical, :high, :expert}
  defp opponent_traits(_), do: {:collaborative, :medium, :senior}

  @spec get_available_techniques(atom()) :: [atom()]
  defp get_available_techniques(:business_contract) do
    [:anchoring, :concession_strategy, :deadline_pressure, :analytical]
  end

  defp get_available_techniques(:hostage_situation) do
    [:active_listening, :mirroring, :emotional_intelligence, :reframing]
  end

  defp get_available_techniques(:diplomatic_treaty) do
    [:active_listening, :concession_strategy, :reframing, :analytical]
  end

  defp get_available_techniques(_) do
    [:active_listening, :anchoring, :mirroring, :reframing]
  end

  @spec get_cultural_factors(atom()) :: [String.t()]
  defp get_cultural_factors(:diplomatic_treaty) do
    ["High-context communication", "Formal protocols", "Face-saving important"]
  end

  defp get_cultural_factors(:hostage_situation) do
    ["Crisis context", "Emotional volatility", "De-escalation priority"]
  end

  defp get_cultural_factors(_), do: ["Direct communication", "Time-conscious", "Results-focused"]

  @spec get_opponent_priorities(atom()) :: [String.t()]
  defp get_opponent_priorities(:business_contract) do
    ["Cost reduction", "Implementation timeline", "Support level"]
  end

  defp get_opponent_priorities(:hostage_situation) do
    ["Safety of hostages", "Peaceful resolution", "Minimal escalation"]
  end

  defp get_opponent_priorities(:diplomatic_treaty) do
    ["Sovereignty preservation", "Trade terms", "Security commitments"]
  end

  defp get_opponent_priorities(:labor_dispute) do
    ["Wage increase", "Working conditions", "Job security"]
  end

  defp get_opponent_priorities(:merger_acquisition) do
    ["Valuation fairness", "Key personnel retention", "Brand preservation"]
  end

  defp get_opponent_priorities(_) do
    ["Mutual benefit", "Long-term relationship", "Fair outcome"]
  end

  @spec get_cultural_background(atom()) :: String.t()
  defp get_cultural_background(:diplomatic_treaty), do: "International diplomatic corps"
  defp get_cultural_background(:business_contract), do: "Corporate enterprise culture"
  defp get_cultural_background(:hostage_situation), do: "Crisis negotiation unit"
  defp get_cultural_background(_), do: "Professional business environment"

  defp to_searchable(text, list) when is_list(list) do
    combined = [text | Enum.map(list, &to_string/1)]
    combined |> Enum.join(" ") |> String.downcase()
  end

  defp to_searchable(text, _), do: String.downcase(to_string(text))

  defp clamp(value, min_val, max_val) do
    value
    |> max(min_val)
    |> min(max_val)
  end
end
