defmodule PrismaticDd.Decision.BehavioralModel do
  @moduledoc """
  Actor behavioral modeling layer for the Decision Engine runtime.

  For each actor (person, organization, entity) in a decision context,
  infers behavioral characteristics that influence decision outcomes:

  - **dominant_driver**: Primary motivation (status/control/security/gain/ideology/legacy)
  - **fear_vector**: What the actor most fears (social_loss/financial_loss/exposure/legal/reputation)
  - **compliance_probability**: Likelihood of cooperative/compliant behavior [0,1]
  - **volatility**: Behavioral unpredictability [0,1]

  ## Inference Model

  Uses a weighted evidence accumulation model:

  1. Extract behavioral indicators from text/evidence (keyword patterns)
  2. Map indicators to trait dimensions using the TraitsRegistry
  3. Compute driver probabilities via softmax over trait-weighted scores
  4. Derive compliance and volatility from trait combinations

  ## Driver Detection

  Each driver has associated linguistic indicators:

  - **status**: "reputation", "image", "prestige", "recognition", "standing"
  - **control**: "power", "authority", "control", "influence", "dominate"
  - **security**: "protect", "safe", "stable", "preserve", "defend"
  - **gain**: "profit", "revenue", "growth", "return", "acquisition"
  - **ideology**: "belief", "principle", "mission", "cause", "values"
  - **legacy**: "legacy", "succession", "heritage", "tradition", "future"

  ## Fear Vector Detection

  - **social_loss**: "shame", "embarrassment", "ostracize", "scandal"
  - **financial_loss**: "bankruptcy", "debt", "loss", "insolvent", "default"
  - **exposure**: "reveal", "expose", "investigate", "audit", "transparency"
  - **legal**: "lawsuit", "prosecution", "regulation", "penalty", "violation"
  - **reputation**: "damage", "tarnish", "credibility", "trust", "public"

  ## Compliance Probability

  `P(comply) = sigmoid(w1*security_trait + w2*(1-control_trait) + w3*gain_alignment - w4*volatility_raw)`

  ## Volatility

  `V = entropy(driver_distribution) * (1 - consistency_of_evidence)`

  High entropy in drivers + inconsistent evidence = high volatility.
  """

  require Logger

  @drivers [:status, :control, :security, :gain, :ideology, :legacy]
  @fears [:social_loss, :financial_loss, :exposure, :legal, :reputation]

  @driver_indicators %{
    status: ["reputation", "image", "prestige", "recognition", "standing"],
    control: ["power", "authority", "control", "influence", "dominate"],
    security: ["protect", "safe", "stable", "preserve", "defend"],
    gain: ["profit", "revenue", "growth", "return", "acquisition"],
    ideology: ["belief", "principle", "mission", "cause", "values"],
    legacy: ["legacy", "succession", "heritage", "tradition", "future"]
  }

  @fear_indicators %{
    social_loss: ["shame", "embarrassment", "ostracize", "scandal"],
    financial_loss: ["bankruptcy", "debt", "loss", "insolvent", "default"],
    exposure: ["reveal", "expose", "investigate", "audit", "transparency"],
    legal: ["lawsuit", "prosecution", "regulation", "penalty", "violation"],
    reputation: ["damage", "tarnish", "credibility", "trust", "public"]
  }

  @compliance_weights %{
    security: 0.35,
    control: 0.25,
    gain: 0.20,
    volatility: 0.20
  }

  @type actor_profile :: %{
          actor_id: String.t(),
          actor_name: String.t(),
          dominant_driver: driver(),
          driver_distribution: %{driver() => float()},
          fear_vector: fear(),
          fear_distribution: %{fear() => float()},
          compliance_probability: float(),
          volatility: float(),
          trait_scores: %{String.t() => float()},
          evidence_indicators: [indicator()],
          confidence: float()
        }

  @type driver :: :status | :control | :security | :gain | :ideology | :legacy
  @type fear :: :social_loss | :financial_loss | :exposure | :legal | :reputation

  @type indicator :: %{
          text: String.t(),
          category: :driver | :fear,
          target: driver() | fear(),
          weight: float(),
          source: String.t()
        }

  @doc """
  Builds a behavioral profile for a single actor from evidence inputs.

  Takes an actor descriptor `%{id, name, type}` and a list of normalized
  inputs mentioning this actor. Returns a comprehensive behavioral profile
  with driver distribution, fear vector, compliance probability, and volatility.

  ## Examples

      iex> actor = %{id: "actor_1", name: "Test Corp", type: "organization"}
      iex> inputs = [
      ...>   %{
      ...>     source_metadata: %{origin: "registry"},
      ...>     text: "The company seeks profit and revenue growth through acquisition",
      ...>     evidence: [%{category: "financial", direction: "positive", magnitude: 0.8}]
      ...>   }
      ...> ]
      iex> {:ok, profile} = PrismaticDd.Decision.BehavioralModel.profile(actor, inputs)
      iex> profile.actor_id
      "actor_1"
      iex> profile.dominant_driver in [:status, :control, :security, :gain, :ideology, :legacy]
      true
      iex> profile.compliance_probability >= 0.0 and profile.compliance_probability <= 1.0
      true

      iex> PrismaticDd.Decision.BehavioralModel.profile(%{}, [])
      {:error, :invalid_actor}
  """
  @spec profile(map(), list(map())) :: {:ok, actor_profile()} | {:error, term()}
  def profile(actor, inputs) when is_map(actor) and is_list(inputs) do
    actor_id = Map.get(actor, :id) || Map.get(actor, "id")
    actor_name = Map.get(actor, :name) || Map.get(actor, "name")

    if is_nil(actor_id) do
      {:error, :invalid_actor}
    else
      texts = extract_texts(inputs)
      indicators = scan_indicators(texts)

      driver_scores = compute_driver_scores(indicators)
      driver_dist = softmax(driver_scores, @drivers)
      dominant = dominant_key(driver_dist, @drivers)

      fear_scores = compute_fear_scores(indicators)
      fear_dist = softmax(fear_scores, @fears)
      dominant_fear = dominant_key(fear_dist, @fears)

      trait_scores = build_trait_scores(driver_scores, fear_scores)

      vol = compute_volatility(driver_dist, indicators)
      compliance = compute_compliance(driver_dist, vol)
      confidence = compute_confidence(indicators)

      profile = %{
        actor_id: to_string(actor_id),
        actor_name: to_string(actor_name || actor_id),
        dominant_driver: dominant,
        driver_distribution: driver_dist,
        fear_vector: dominant_fear,
        fear_distribution: fear_dist,
        compliance_probability: compliance,
        volatility: vol,
        trait_scores: trait_scores,
        evidence_indicators: indicators,
        confidence: confidence
      }

      Logger.debug(
        "[BehavioralModel] profiled #{actor_id}: " <>
          "driver=#{dominant}, fear=#{dominant_fear}, " <>
          "compliance=#{Float.round(compliance, 3)}, volatility=#{Float.round(vol, 3)}"
      )

      {:ok, profile}
    end
  end

  def profile(_actor, _inputs), do: {:error, :invalid_actor}

  @doc """
  Profiles all actors at once from their descriptors and shared inputs.

  Each actor descriptor should have `id`, `name`, and `type` fields.
  The inputs are filtered per actor by checking if the actor's name or id
  appears in the input text.

  ## Examples

      iex> actors = [
      ...>   %{id: "a1", name: "Alpha Corp", type: "organization"},
      ...>   %{id: "a2", name: "Beta Ltd", type: "organization"}
      ...> ]
      iex> inputs = [
      ...>   %{
      ...>     source_metadata: %{origin: "src"},
      ...>     text: "Alpha Corp has strong authority and control over the market",
      ...>     evidence: []
      ...>   },
      ...>   %{
      ...>     source_metadata: %{origin: "src"},
      ...>     text: "Beta Ltd faces lawsuit and prosecution risks",
      ...>     evidence: []
      ...>   }
      ...> ]
      iex> {:ok, profiles} = PrismaticDd.Decision.BehavioralModel.profile_actors(actors, inputs)
      iex> length(profiles)
      2
  """
  @spec profile_actors(list(map()), list(map())) :: {:ok, [actor_profile()]} | {:error, term()}
  def profile_actors(actors, inputs) when is_list(actors) and is_list(inputs) do
    if actors == [] do
      {:error, :no_actors}
    else
      results =
        Enum.map(actors, fn actor ->
          actor_name = Map.get(actor, :name) || Map.get(actor, "name") || ""
          actor_id = Map.get(actor, :id) || Map.get(actor, "id") || ""

          actor_inputs =
            Enum.filter(inputs, fn input ->
              text = extract_text(input)
              name_str = to_string(actor_name)
              id_str = to_string(actor_id)
              downcased = String.downcase(text)

              (name_str != "" and String.contains?(downcased, String.downcase(name_str))) or
                (id_str != "" and String.contains?(downcased, String.downcase(id_str)))
            end)

          profile(actor, actor_inputs)
        end)

      errors = Enum.filter(results, &match?({:error, _}, &1))

      if errors != [] do
        {:error, {:partial_failure, length(errors)}}
      else
        profiles = Enum.map(results, fn {:ok, p} -> p end)
        {:ok, profiles}
      end
    end
  end

  @doc """
  Computes the compliance probability from an existing actor profile.

  Uses the sigmoid-weighted combination of security trait, inverse control
  trait, gain alignment, and inverse volatility.

  ## Examples

      iex> profile = %{
      ...>   driver_distribution: %{
      ...>     status: 0.1, control: 0.1, security: 0.5,
      ...>     gain: 0.1, ideology: 0.1, legacy: 0.1
      ...>   },
      ...>   volatility: 0.2
      ...> }
      iex> p = PrismaticDd.Decision.BehavioralModel.compliance_probability(profile)
      iex> p >= 0.0 and p <= 1.0
      true
  """
  @spec compliance_probability(actor_profile() | map()) :: float()
  def compliance_probability(%{driver_distribution: driver_dist, volatility: vol}) do
    compute_compliance(driver_dist, vol)
  end

  @doc """
  Computes the volatility from an existing actor profile.

  Volatility = normalized entropy of driver distribution * (1 - evidence consistency).

  ## Examples

      iex> profile = %{
      ...>   driver_distribution: %{
      ...>     status: 0.167, control: 0.167, security: 0.167,
      ...>     gain: 0.167, ideology: 0.167, legacy: 0.165
      ...>   },
      ...>   evidence_indicators: []
      ...> }
      iex> v = PrismaticDd.Decision.BehavioralModel.volatility(profile)
      iex> v >= 0.0 and v <= 1.0
      true
  """
  @spec volatility(actor_profile() | map()) :: float()
  def volatility(%{driver_distribution: driver_dist, evidence_indicators: indicators}) do
    compute_volatility(driver_dist, indicators)
  end

  # --- Private Implementation ---

  @spec extract_texts(list(map())) :: list({String.t(), String.t()})
  defp extract_texts(inputs) do
    Enum.flat_map(inputs, fn input ->
      source = get_source(input)
      text = extract_text(input)

      if text != "" do
        [{text, source}]
      else
        []
      end
    end)
  end

  @spec extract_text(map()) :: String.t()
  defp extract_text(input) do
    # Support both raw maps (:text) and normalized inputs (:normalized_text)
    text =
      Map.get(input, :text) ||
        Map.get(input, "text") ||
        Map.get(input, :normalized_text) ||
        Map.get(input, "normalized_text") ||
        ""

    # Support both raw evidence lists and normalized structured_data
    evidence_text =
      case Map.get(input, :evidence) || Map.get(input, "evidence") do
        list when is_list(list) and list != [] ->
          list
          |> Enum.map(fn ev -> Map.get(ev, :text) || Map.get(ev, "text") || "" end)
          |> Enum.join(" ")

        _ ->
          # Fall back to structured_data string values (from InputNormalizer output)
          structured = Map.get(input, :structured_data) || Map.get(input, "structured_data") || %{}

          structured
          |> Map.values()
          |> Enum.filter(&is_binary/1)
          |> Enum.join(" ")
      end

    String.trim("#{text} #{evidence_text}")
  end

  @spec get_source(map()) :: String.t()
  defp get_source(input) do
    get_in(input, [:source_metadata, :origin]) ||
      get_in(input, ["source_metadata", "origin"]) ||
      "unknown"
  end

  @spec scan_indicators(list({String.t(), String.t()})) :: [indicator()]
  defp scan_indicators(text_sources) do
    driver_indicators =
      Enum.flat_map(text_sources, fn {text, source} ->
        downcased = String.downcase(text)

        Enum.flat_map(@driver_indicators, fn {driver, keywords} ->
          Enum.flat_map(keywords, fn keyword ->
            if String.contains?(downcased, keyword) do
              [
                %{
                  text: keyword,
                  category: :driver,
                  target: driver,
                  weight: 1.0,
                  source: source
                }
              ]
            else
              []
            end
          end)
        end)
      end)

    fear_indicators =
      Enum.flat_map(text_sources, fn {text, source} ->
        downcased = String.downcase(text)

        Enum.flat_map(@fear_indicators, fn {fear, keywords} ->
          Enum.flat_map(keywords, fn keyword ->
            if String.contains?(downcased, keyword) do
              [
                %{
                  text: keyword,
                  category: :fear,
                  target: fear,
                  weight: 1.0,
                  source: source
                }
              ]
            else
              []
            end
          end)
        end)
      end)

    driver_indicators ++ fear_indicators
  end

  @spec compute_driver_scores(list(indicator())) :: %{driver() => float()}
  defp compute_driver_scores(indicators) do
    base = Map.new(@drivers, fn d -> {d, 0.0} end)

    indicators
    |> Enum.filter(fn ind -> ind.category == :driver end)
    |> Enum.reduce(base, fn ind, acc ->
      Map.update!(acc, ind.target, fn current -> current + ind.weight end)
    end)
  end

  @spec compute_fear_scores(list(indicator())) :: %{fear() => float()}
  defp compute_fear_scores(indicators) do
    base = Map.new(@fears, fn f -> {f, 0.0} end)

    indicators
    |> Enum.filter(fn ind -> ind.category == :fear end)
    |> Enum.reduce(base, fn ind, acc ->
      Map.update!(acc, ind.target, fn current -> current + ind.weight end)
    end)
  end

  @spec softmax(%{atom() => float()}, list(atom())) :: %{atom() => float()}
  defp softmax(scores, keys) do
    values = Enum.map(keys, fn k -> Map.get(scores, k, 0.0) end)
    max_val = Enum.max(values)
    exps = Enum.map(values, fn v -> :math.exp(v - max_val) end)
    sum_exp = Enum.sum(exps)

    keys
    |> Enum.zip(exps)
    |> Map.new(fn {k, e} ->
      {k, Float.round(e / sum_exp, 4)}
    end)
  end

  @spec dominant_key(%{atom() => float()}, list(atom())) :: atom()
  defp dominant_key(distribution, keys) do
    Enum.max_by(keys, fn k -> Map.get(distribution, k, 0.0) end)
  end

  @spec build_trait_scores(%{driver() => float()}, %{fear() => float()}) :: %{String.t() => float()}
  defp build_trait_scores(driver_scores, fear_scores) do
    driver_traits =
      Map.new(driver_scores, fn {k, v} ->
        {to_string(k), clamp(v / max(total_score(driver_scores), 1.0))}
      end)

    fear_traits =
      Map.new(fear_scores, fn {k, v} ->
        {"fear_#{k}", clamp(v / max(total_score(fear_scores), 1.0))}
      end)

    Map.merge(driver_traits, fear_traits)
  end

  @spec total_score(%{atom() => float()}) :: float()
  defp total_score(scores) do
    scores |> Map.values() |> Enum.sum()
  end

  @spec compute_compliance(%{driver() => float()}, float()) :: float()
  defp compute_compliance(driver_dist, volatility_val) do
    security_trait = Map.get(driver_dist, :security, 0.0)
    control_trait = Map.get(driver_dist, :control, 0.0)
    gain_trait = Map.get(driver_dist, :gain, 0.0)

    w = @compliance_weights

    raw =
      w.security * security_trait +
        w.control * (1.0 - control_trait) +
        w.gain * gain_trait -
        w.volatility * volatility_val

    sigmoid(raw * 4.0)
  end

  @spec compute_volatility(%{driver() => float()}, list(indicator())) :: float()
  defp compute_volatility(driver_dist, indicators) do
    driver_entropy = normalized_entropy(driver_dist, length(@drivers))
    evidence_consistency = compute_evidence_consistency(indicators)
    clamp(driver_entropy * (1.0 - evidence_consistency))
  end

  @spec normalized_entropy(%{atom() => float()}, non_neg_integer()) :: float()
  defp normalized_entropy(_dist, n) when n <= 1, do: 0.0

  defp normalized_entropy(dist, n) do
    max_entropy = :math.log2(n)

    if max_entropy == 0.0 do
      0.0
    else
      entropy =
        dist
        |> Map.values()
        |> Enum.filter(fn p -> p > 0.0 end)
        |> Enum.map(fn p -> -p * :math.log2(p) end)
        |> Enum.sum()

      clamp(entropy / max_entropy)
    end
  end

  @spec compute_evidence_consistency(list(indicator())) :: float()
  defp compute_evidence_consistency([]), do: 0.0

  defp compute_evidence_consistency(indicators) do
    driver_indicators = Enum.filter(indicators, fn i -> i.category == :driver end)

    if driver_indicators == [] do
      0.0
    else
      target_freq =
        driver_indicators
        |> Enum.map(& &1.target)
        |> Enum.frequencies()

      max_count = target_freq |> Map.values() |> Enum.max(fn -> 0 end)
      total = length(driver_indicators)

      if total == 0, do: 0.0, else: max_count / total
    end
  end

  @spec compute_confidence(list(indicator())) :: float()
  defp compute_confidence(indicators) do
    count = length(indicators)
    min(1.0, count / 10.0) |> Float.round(4)
  end

  @spec sigmoid(float()) :: float()
  defp sigmoid(x) do
    Float.round(1.0 / (1.0 + :math.exp(-x)), 4)
  end

  @spec clamp(float()) :: float()
  defp clamp(value) when value < 0.0, do: 0.0
  defp clamp(value) when value > 1.0, do: 1.0
  defp clamp(value), do: Float.round(value, 4)
end
