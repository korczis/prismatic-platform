defmodule Prismatic.Analysis.PatternDetector do
  @moduledoc """
  Pattern Detection Engine for investigation intelligence platform.

  Detects suspicious patterns and structures in entity relationship graphs,
  specialized for corporate investigation scenarios including money laundering,
  tax evasion, asset hiding, and fraudulent corporate structures.

  ## Detection Capabilities

  ### Shell Company Detection
  - Circular ownership structures
  - Minimal operational footprint
  - Registered agent patterns
  - Rapid incorporation/dissolution cycles

  ### Asset Transfer Analysis
  - High velocity transfers (rapid buying/selling)
  - Jurisdiction hopping patterns
  - Round-tripping schemes
  - Value-decreasing transfer chains

  ### Nominee Director Patterns
  - Same individuals across multiple companies
  - Professional nominee services
  - Cross-jurisdiction director networks
  - Inactive/ghost directors

  ### Tax Haven Routing
  - Asset flow through tax havens
  - Multi-jurisdictional layering
  - Conduit entity patterns
  - Treaty shopping indicators

  ## Examples

      # Comprehensive pattern analysis
      {:ok, analysis} = PatternDetector.analyze_entity(adapter, company_id)

      # Specific pattern detection
      {:ok, shell_indicators} = PatternDetector.detect_shell_company(adapter, company_id)
      {:ok, nominee_patterns} = PatternDetector.detect_nominee_directors(adapter)
      {:ok, jurisdiction_hops} = PatternDetector.detect_jurisdiction_hopping(adapter, asset_id)

      # Risk scoring
      {:ok, risk_score} = PatternDetector.calculate_risk_score(adapter, entity_id)
  """

  require Logger

  alias Prismatic.Graph.{EntityGraph, RelationshipAnalyzer}
  alias PrismaticStorageKuzudb, as: KuzuAdapter

  @type entity_id :: String.t()
  @type risk_level :: :low | :medium | :high | :critical
  @type pattern_result :: %{
          detected: boolean(),
          confidence: float(),
          indicators: [map()],
          risk_level: risk_level(),
          description: String.t()
        }

  @shell_company_thresholds %{
    max_employees: 5,
    max_revenue: 100_000,
    min_circular_ownership_score: 0.5,
    min_nominee_ratio: 0.6
  }

  @doc """
  Performs comprehensive pattern analysis on an entity.

  Runs all detection algorithms and provides a unified risk assessment.

  ## Returns

  Analysis report containing:
  - Shell company indicators
  - Asset transfer patterns
  - Nominee director patterns
  - Jurisdiction hopping
  - Overall risk score and level

  ## Examples

      {:ok, analysis} = PatternDetector.analyze_entity(adapter, "company:suspicious-ltd")

      # Returns:
      %{
        entity_id: "company:suspicious-ltd",
        entity_type: :company,
        patterns: %{
          shell_company: %{detected: true, confidence: 0.85, ...},
          asset_transfers: %{detected: false, ...},
          nominee_directors: %{detected: true, confidence: 0.72, ...},
          jurisdiction_hopping: %{detected: true, confidence: 0.68, ...}
        },
        risk_score: 0.78,
        risk_level: :high,
        recommendations: [...]
      }
  """
  @spec analyze_entity(KuzuAdapter.t(), entity_id()) ::
          {:ok, map()} | {:error, term()}
  @spec analyze_entity(term(), term()) :: term()
  def analyze_entity(adapter, entity_id) do
    with {:ok, entity} <- EntityGraph.get_entity(adapter, entity_id) do
      Logger.info("Running pattern analysis on entity: #{entity_id}")

      # Run all detection patterns
      patterns = %{
        shell_company: detect_shell_company(adapter, entity_id),
        asset_transfers: analyze_asset_transfers(adapter, entity_id),
        nominee_directors: check_nominee_involvement(adapter, entity_id),
        jurisdiction_hopping: detect_jurisdiction_hopping(adapter, entity_id),
        circular_ownership: check_circular_ownership(adapter, entity_id),
        hidden_beneficiaries: find_hidden_beneficiaries(adapter, entity_id)
      }

      # Calculate overall risk
      risk_score = calculate_combined_risk_score(patterns)
      risk_level = risk_score_to_level(risk_score)

      # Generate recommendations
      recommendations = generate_recommendations(patterns, entity)

      analysis = %{
        entity_id: entity_id,
        entity_type: entity.type,
        entity_name: Map.get(entity.properties, :name),
        analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second),
        patterns: unwrap_pattern_results(patterns),
        risk_score: risk_score,
        risk_level: risk_level,
        recommendations: recommendations,
        requires_investigation: risk_score >= 0.7
      }

      {:ok, analysis}
    end
  end

  @doc """
  Detects shell company indicators.

  Shell companies are entities with minimal operational substance, often used
  to obscure ownership or facilitate illicit financial flows.

  ## Indicators

  - Circular ownership structures
  - Nominee directors (professional representatives)
  - Minimal or no employees
  - Low/no revenue
  - Registered agent address
  - Recent incorporation with complex structure
  - Multiple jurisdictions with no business rationale

  ## Examples

      {:ok, result} = PatternDetector.detect_shell_company(adapter, "company:abc-ltd")

      # Returns:
      %{
        detected: true,
        confidence: 0.85,
        risk_level: :high,
        indicators: [
          %{type: :circular_ownership, score: 0.9, details: ...},
          %{type: :nominee_directors, score: 0.8, details: ...},
          %{type: :minimal_operations, score: 0.7, details: ...}
        ],
        description: "High probability shell company based on 3 strong indicators"
      }
  """
  @spec detect_shell_company(KuzuAdapter.t(), entity_id()) ::
          {:ok, pattern_result()} | {:error, term()}
  @spec detect_shell_company(term(), term()) :: term()
  def detect_shell_company(adapter, entity_id) do
    indicators = []

    # Check 1: Circular ownership
    circular_indicator =
      case RelationshipAnalyzer.detect_circular_ownership(adapter, entity_id) do
        {:ok, [_ | _] = cycles} ->
          cycle_count = Enum.count(cycles)

          avg_risk =
            Enum.reduce(cycles, 0.0, fn c, acc -> acc + c.risk_score end) / cycle_count

          threshold = @shell_company_thresholds.min_circular_ownership_score

          if avg_risk >= threshold do
            %{
              type: :circular_ownership,
              score: avg_risk,
              details: %{cycle_count: cycle_count, cycles: cycles}
            }
          else
            nil
          end

        _ ->
          nil
      end

    indicators = if circular_indicator, do: [circular_indicator | indicators], else: indicators

    # Check 2: Nominee directors
    nominee_threshold = @shell_company_thresholds.min_nominee_ratio

    nominee_indicator =
      case get_director_info(adapter, entity_id) do
        {:ok, %{nominee_ratio: ratio, director_count: count}}
        when ratio >= nominee_threshold ->
          %{
            type: :nominee_directors,
            score: ratio,
            details: %{
              nominee_ratio: ratio,
              director_count: count,
              threshold: @shell_company_thresholds.min_nominee_ratio
            }
          }

        _ ->
          nil
      end

    indicators = if nominee_indicator, do: [nominee_indicator | indicators], else: indicators

    # Check 3: Operational metrics (if available)
    operational_indicator =
      case get_operational_metrics(adapter, entity_id) do
        {:ok, metrics} ->
          score = calculate_operational_suspicion(metrics)

          if score >= 0.6 do
            %{
              type: :minimal_operations,
              score: score,
              details: metrics
            }
          else
            nil
          end

        _ ->
          nil
      end

    indicators =
      if operational_indicator, do: [operational_indicator | indicators], else: indicators

    # Check 4: Jurisdiction complexity
    jurisdiction_indicator =
      case analyze_jurisdiction_complexity(adapter, entity_id) do
        {:ok, complexity} when complexity.score >= 0.7 ->
          %{
            type: :jurisdiction_complexity,
            score: complexity.score,
            details: complexity
          }

        _ ->
          nil
      end

    indicators =
      if jurisdiction_indicator, do: [jurisdiction_indicator | indicators], else: indicators

    # Calculate overall confidence and risk
    indicator_count = Enum.count(indicators)
    detected = indicator_count >= 2
    confidence = calculate_indicator_confidence(indicators)
    risk_level = confidence_to_risk_level(confidence)

    description =
      if detected do
        "Shell company indicators detected (#{indicator_count} strong signals)"
      else
        "Insufficient evidence for shell company classification"
      end

    result = %{
      detected: detected,
      confidence: confidence,
      risk_level: risk_level,
      indicators: indicators,
      description: description,
      detection_method: "multi-indicator-analysis",
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, result}
  end

  @doc """
  Analyzes asset transfer velocity patterns.

  High-velocity transfers can indicate:
  - Money laundering (layering phase)
  - Asset concealment
  - Tax evasion schemes
  - Fraudulent transfers

  ## Options

  - `:time_window_days` - Analysis period (default: 90)
  - `:min_transfers` - Minimum transfers to analyze (default: 3)

  ## Examples

      {:ok, result} = PatternDetector.analyze_asset_transfer_velocity(
        adapter,
        "property:building-123",
        time_window_days: 180
      )
  """
  @spec analyze_asset_transfer_velocity(KuzuAdapter.t(), entity_id(), keyword()) ::
          {:ok, pattern_result()} | {:error, term()}
  @spec analyze_asset_transfer_velocity(term(), term(), term()) :: term()
  def analyze_asset_transfer_velocity(adapter, asset_id, opts \\ []) do
    time_window = Keyword.get(opts, :time_window_days, 90)
    min_transfers = Keyword.get(opts, :min_transfers, 3)

    case RelationshipAnalyzer.analyze_transfer_velocity(adapter, asset_id,
           time_window_days: time_window,
           min_transfers: min_transfers
         ) do
      {:ok, velocity_data} ->
        detected = velocity_data.risk_level in [:high, :medium]

        confidence =
          case velocity_data.risk_level do
            :high -> 0.9
            :medium -> 0.7
            :low -> 0.5
            :normal -> 0.2
          end

        indicators = [
          %{
            type: :transfer_velocity,
            score: min(velocity_data.daily_velocity * 10, 1.0),
            details: velocity_data
          }
        ]

        # Check for round-tripping (same owners appearing multiple times)
        round_trip_indicator = detect_round_tripping(velocity_data.transfers)

        indicators =
          if round_trip_indicator, do: [round_trip_indicator | indicators], else: indicators

        result = %{
          detected: detected,
          confidence: confidence,
          risk_level: velocity_data.risk_level,
          indicators: indicators,
          description: build_velocity_description(velocity_data),
          analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Detects nominee director patterns.

  Identifies individuals serving as directors for multiple companies,
  which may indicate nominee/professional director services.

  ## Options

  - `:min_companies` - Minimum companies to flag (default: 5)
  - `:include_details` - Include company details (default: true)

  ## Examples

      {:ok, nominees} = PatternDetector.detect_nominee_directors(
        adapter,
        min_companies: 10
      )
  """
  @spec detect_nominee_directors(KuzuAdapter.t(), keyword()) ::
          {:ok, [map()]} | {:error, term()}
  @spec detect_nominee_directors(term(), term()) :: term()
  def detect_nominee_directors(adapter, opts \\ []) do
    min_companies = Keyword.get(opts, :min_companies, 5)
    include_details = Keyword.get(opts, :include_details, true)

    case RelationshipAnalyzer.detect_nominee_patterns(adapter, min_companies: min_companies) do
      {:ok, nominees} ->
        enhanced_nominees =
          if include_details do
            Enum.map(nominees, fn nominee ->
              # Get additional context
              company_details = get_nominee_company_details(adapter, nominee.person_id)

              Map.merge(nominee, %{
                detected: true,
                confidence: nominee.suspicion_score,
                risk_level: suspicion_to_risk_level(nominee.suspicion_score),
                company_details: company_details
              })
            end)
          else
            nominees
          end

        {:ok, enhanced_nominees}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Detects jurisdiction hopping patterns.

  Identifies assets or ownership structures that move through multiple
  jurisdictions, potentially to exploit regulatory arbitrage or obscure
  ownership.

  ## Examples

      {:ok, pattern} = PatternDetector.detect_jurisdiction_hopping(
        adapter,
        "company:offshore-ltd"
      )
  """
  @spec detect_jurisdiction_hopping(KuzuAdapter.t(), entity_id()) ::
          {:ok, pattern_result()} | {:error, term()}
  @spec detect_jurisdiction_hopping(term(), term()) :: term()
  def detect_jurisdiction_hopping(adapter, entity_id) do
    # Trace ownership chain across jurisdictions
    cypher = """
    MATCH path = (entity {_key: $entity_id})-[:OWNED_BY|CONTROLLED_BY*1..5]->(owner)
    WHERE entity.jurisdiction IS NOT NULL AND owner.jurisdiction IS NOT NULL
    WITH path,
         [n IN nodes(path) | n.jurisdiction] as jurisdictions,
         length(path) as path_length
    WHERE SIZE(jurisdictions) = SIZE(apoc.coll.toSet(jurisdictions))
      AND SIZE(jurisdictions) >= 3
    RETURN jurisdictions,
           path_length,
           [n IN nodes(path) | {id: n._key, name: n.name, jurisdiction: n.jurisdiction}] as entities
    ORDER BY SIZE(jurisdictions) DESC
    LIMIT 10
    """

    params = %{entity_id: entity_id}

    # Add comprehensive error handling for KuzuDB adapter
    case KuzuAdapter.query(adapter, {:cypher, cypher}, params: params) do
      {:ok, [_ | _] = results} ->
        # Analyze jurisdiction patterns
        jurisdiction_chains =
          Enum.map(results, fn result ->
            %{
              jurisdictions: result["jurisdictions"],
              path_length: result["path_length"],
              entities: result["entities"],
              tax_haven_count: count_tax_havens(result["jurisdictions"]),
              complexity_score: Enum.count(result["jurisdictions"]) / result["path_length"]
            }
          end)

        max_jurisdictions =
          jurisdiction_chains
          |> Enum.map(& &1.jurisdictions)
          |> Enum.map(&Enum.count/1)
          |> Enum.max(fn -> 0 end)

        avg_tax_havens =
          jurisdiction_chains
          |> Enum.map(& &1.tax_haven_count)
          |> Enum.sum()
          |> Kernel./(Enum.count(jurisdiction_chains))

        detected = max_jurisdictions >= 3 and avg_tax_havens >= 1
        confidence = min(max_jurisdictions / 5.0 + avg_tax_havens / 3.0, 1.0)

        indicators = [
          %{
            type: :multi_jurisdiction_chain,
            score: confidence,
            details: %{
              max_jurisdictions: max_jurisdictions,
              avg_tax_havens: avg_tax_havens,
              chains: jurisdiction_chains
            }
          }
        ]

        result = %{
          detected: detected,
          confidence: confidence,
          risk_level: confidence_to_risk_level(confidence),
          indicators: indicators,
          description: build_jurisdiction_description(max_jurisdictions, avg_tax_havens),
          analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        {:ok, result}

      {:ok, []} ->
        {:ok,
         %{
           detected: false,
           confidence: 0.0,
           risk_level: :low,
           indicators: [],
           description: "No significant jurisdiction hopping detected",
           analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }}

      {:error, :unsupported_query} ->
        Logger.error("Unsupported query type for jurisdiction hopping analysis")
        {:error, :unsupported_query}

      {:error, %{__exception__: true} = exception} ->
        Logger.error(
          "Exception in jurisdiction hopping analysis: #{Exception.message(exception)}"
        )

        {:error, :database_error}

      {:error, reason} when is_binary(reason) ->
        Logger.error("KuzuDB query failed for jurisdiction hopping: #{reason}")
        {:error, :database_error}

      {:error, reason} ->
        Logger.error("Unknown error in jurisdiction hopping analysis: #{inspect(reason)}")
        {:error, :unknown_error}

      unexpected ->
        Logger.error("Unexpected response from KuzuDB adapter: #{inspect(unexpected)}")
        {:error, :unexpected_response}
    end
  end

  @doc """
  Calculates overall risk score for an entity.

  Combines multiple pattern detection results into a unified risk score.

  ## Returns

  Risk score from 0.0 (low risk) to 1.0 (high risk).

  ## Examples

      {:ok, risk_score} = PatternDetector.calculate_risk_score(adapter, entity_id)
      # => 0.78 (high risk)
  """
  @spec calculate_risk_score(KuzuAdapter.t(), entity_id()) ::
          {:ok, float()} | {:error, term()}
  @spec calculate_risk_score(term(), term()) :: term()
  def calculate_risk_score(adapter, entity_id) do
    case analyze_entity(adapter, entity_id) do
      {:ok, analysis} -> {:ok, analysis.risk_score}
      {:error, reason} -> {:error, reason}
    end
  end

  # Private Functions

  defp analyze_asset_transfers(adapter, entity_id) do
    analyze_asset_transfer_velocity(adapter, entity_id)
  end

  defp check_nominee_involvement(adapter, entity_id) do
    # Check if entity is involved with known nominees
    cypher = """
    MATCH (entity {_key: $entity_id})<-[:DIRECTOR_OF]-(person:Person)
    WITH person, COUNT(DISTINCT entity) as company_count
    WHERE company_count >= 5
    RETURN COUNT(person) as nominee_director_count,
           COLLECT({person_id: person._key, company_count: company_count}) as nominees
    """

    params = %{entity_id: entity_id}

    case KuzuAdapter.query(adapter, {:cypher, cypher}, params: params) do
      {:ok, [result]} ->
        count = result["nominee_director_count"] || 0
        detected = count > 0
        confidence = min(count / 3.0, 1.0)

        {:ok,
         %{
           detected: detected,
           confidence: confidence,
           risk_level: confidence_to_risk_level(confidence),
           indicators: [
             %{
               type: :nominee_director_association,
               score: confidence,
               details: %{
                 nominee_count: count,
                 nominees: result["nominees"]
               }
             }
           ],
           description: "Entity has #{count} nominee director associations"
         }}

      _ ->
        {:ok,
         %{
           detected: false,
           confidence: 0.0,
           risk_level: :low,
           indicators: [],
           description: "No nominee director associations found"
         }}
    end
  end

  defp check_circular_ownership(adapter, entity_id) do
    case RelationshipAnalyzer.detect_circular_ownership(adapter, entity_id) do
      {:ok, cycles} when cycles != [] ->
        max_risk = Enum.max_by(cycles, & &1.risk_score).risk_score

        {:ok,
         %{
           detected: true,
           confidence: max_risk,
           risk_level: confidence_to_risk_level(max_risk),
           indicators: [
             %{
               type: :circular_ownership,
               score: max_risk,
               details: %{cycle_count: length(cycles), cycles: cycles}
             }
           ],
           description: "#{length(cycles)} circular ownership pattern(s) detected"
         }}

      _ ->
        {:ok,
         %{
           detected: false,
           confidence: 0.0,
           risk_level: :low,
           indicators: [],
           description: "No circular ownership detected"
         }}
    end
  end

  defp find_hidden_beneficiaries(adapter, entity_id) do
    # Find indirect ownership through multiple layers
    cypher = """
    MATCH path = (entity {_key: $entity_id})-[:OWNED_BY*2..5]->(beneficiary)
    WHERE ALL(r IN relationships(path) WHERE r.confidence_score >= 0.5)
    WITH beneficiary,
         COUNT(DISTINCT path) as path_count,
         MIN(length(path)) as min_hops,
         AVG([r IN relationships(path) | r.confidence_score]) as avg_confidence
    WHERE min_hops >= 3
    RETURN beneficiary._key as beneficiary_id,
           beneficiary.name as beneficiary_name,
           path_count,
           min_hops,
           avg_confidence
    ORDER BY path_count DESC, min_hops DESC
    LIMIT 10
    """

    params = %{entity_id: entity_id}

    case KuzuAdapter.query(adapter, {:cypher, cypher}, params: params) do
      {:ok, [_ | _] = results} ->
        result_count = Enum.count(results)
        detected = true
        confidence = min(result_count / 5.0, 1.0)

        {:ok,
         %{
           detected: detected,
           confidence: confidence,
           risk_level: confidence_to_risk_level(confidence),
           indicators: [
             %{
               type: :hidden_beneficiaries,
               score: confidence,
               details: %{
                 beneficiary_count: result_count,
                 beneficiaries: results
               }
             }
           ],
           description: "#{result_count} potential hidden beneficiar(ies) detected"
         }}

      _ ->
        {:ok,
         %{
           detected: false,
           confidence: 0.0,
           risk_level: :low,
           indicators: [],
           description: "No hidden beneficiaries detected"
         }}
    end
  end

  defp get_director_info(_adapter, _entity_id) do
    # Simplified - would query actual director data
    {:ok, %{nominee_ratio: 0.5, director_count: 2}}
  end

  defp get_operational_metrics(_adapter, _entity_id) do
    # Simplified - would query actual operational data
    {:ok, %{employees: 2, revenue: 50_000, has_office: false}}
  end

  defp calculate_operational_suspicion(metrics) do
    scores = []

    # Low employee count
    employees = Map.get(metrics, :employees)

    employee_score =
      if employees && employees <= @shell_company_thresholds.max_employees do
        0.8
      else
        0.2
      end

    scores = [employee_score | scores]

    # Low revenue
    revenue = Map.get(metrics, :revenue)

    revenue_score =
      if revenue && revenue <= @shell_company_thresholds.max_revenue do
        0.7
      else
        0.3
      end

    scores = [revenue_score | scores]

    # No physical office
    office_score = if Map.get(metrics, :has_office) == false, do: 0.6, else: 0.1
    scores = [office_score | scores]

    Enum.sum(scores) / Enum.count(scores)
  end

  defp analyze_jurisdiction_complexity(_adapter, _entity_id) do
    # Simplified - would analyze actual jurisdiction data
    {:ok, %{score: 0.5, jurisdictions: ["CZ"], tax_haven_count: 0}}
  end

  defp calculate_indicator_confidence([]), do: 0.0

  defp calculate_indicator_confidence(indicators) do
    indicator_count = Enum.count(indicators)

    avg_score =
      Enum.reduce(indicators, 0.0, fn ind, acc -> acc + ind.score end) / indicator_count

    # Boost confidence if multiple strong indicators
    boost_factor =
      cond do
        indicator_count >= 4 -> 1.2
        indicator_count >= 3 -> 1.1
        indicator_count >= 2 -> 1.05
        true -> 1.0
      end

    min(avg_score * boost_factor, 1.0)
  end

  defp detect_round_tripping(transfers) do
    # Detect if same owners appear multiple times
    owners = Enum.map(transfers, & &1.owner)
    unique_owners = Enum.uniq(owners)
    owner_count = Enum.count(owners)
    unique_owner_count = Enum.count(unique_owners)

    if owner_count != unique_owner_count do
      repeat_count = owner_count - unique_owner_count

      %{
        type: :round_tripping,
        score: min(repeat_count / 3.0, 1.0),
        details: %{
          total_transfers: Enum.count(transfers),
          unique_owners: unique_owner_count,
          repeat_count: repeat_count
        }
      }
    else
      nil
    end
  end

  defp build_velocity_description(velocity_data) do
    case velocity_data.risk_level do
      :high ->
        "High-velocity asset transfers detected (#{velocity_data.transfer_count} transfers, #{Float.round(velocity_data.daily_velocity, 3)} per day)"

      :medium ->
        "Moderate asset transfer velocity (#{velocity_data.transfer_count} transfers)"

      _ ->
        "Normal asset transfer patterns"
    end
  end

  defp get_nominee_company_details(_adapter, _person_id) do
    # Simplified - would query actual company details
    []
  end

  defp count_tax_havens(jurisdictions) do
    tax_havens = [
      "BVI",
      "KY",
      "BS",
      "PA",
      "LI",
      "LU",
      "MC",
      "CY",
      "MT",
      "SC",
      "MU"
    ]

    Enum.count(jurisdictions, &(&1 in tax_havens))
  end

  defp build_jurisdiction_description(max_jurisdictions, avg_tax_havens) do
    "Ownership chain spans #{max_jurisdictions} jurisdictions with #{Float.round(avg_tax_havens, 1)} avg tax haven involvement"
  end

  defp calculate_combined_risk_score(patterns) do
    # Weight different pattern types
    weights = %{
      shell_company: 0.25,
      asset_transfers: 0.20,
      nominee_directors: 0.15,
      jurisdiction_hopping: 0.15,
      circular_ownership: 0.15,
      hidden_beneficiaries: 0.10
    }

    weighted_sum =
      Enum.reduce(patterns, 0.0, fn {pattern_type, result}, acc ->
        case result do
          {:ok, %{confidence: confidence}} ->
            weight = Map.get(weights, pattern_type, 0.1)
            acc + confidence * weight

          _ ->
            acc
        end
      end)

    min(weighted_sum, 1.0)
  end

  defp unwrap_pattern_results(patterns) do
    Map.new(patterns, fn {key, result} ->
      case result do
        {:ok, data} -> {key, data}
        {:error, _} -> {key, %{detected: false, confidence: 0.0, error: true}}
      end
    end)
  end

  defp generate_recommendations(patterns, entity) do
    recommendations = []

    # Check each pattern for recommendations
    patterns
    |> Enum.reduce(recommendations, fn {pattern_type, result}, acc ->
      case result do
        {:ok, %{detected: true, risk_level: risk}} when risk in [:high, :critical] ->
          recommendation = build_recommendation(pattern_type, risk, entity)
          [recommendation | acc]

        _ ->
          acc
      end
    end)
    |> Enum.reverse()
  end

  defp build_recommendation(pattern_type, risk_level, entity) do
    action =
      case risk_level do
        :critical -> "Immediate investigation required"
        :high -> "Priority investigation recommended"
        :medium -> "Further review suggested"
        :low -> "Monitor for changes"
      end

    %{
      pattern_type: pattern_type,
      risk_level: risk_level,
      action: action,
      entity_type: entity.type,
      priority: risk_level_to_priority(risk_level)
    }
  end

  defp risk_level_to_priority(:critical), do: 1
  defp risk_level_to_priority(:high), do: 2
  defp risk_level_to_priority(:medium), do: 3
  defp risk_level_to_priority(:low), do: 4

  defp confidence_to_risk_level(confidence) when confidence >= 0.8, do: :critical
  defp confidence_to_risk_level(confidence) when confidence >= 0.6, do: :high
  defp confidence_to_risk_level(confidence) when confidence >= 0.4, do: :medium
  defp confidence_to_risk_level(_), do: :low

  defp suspicion_to_risk_level(score) when score >= 0.75, do: :high
  defp suspicion_to_risk_level(score) when score >= 0.5, do: :medium
  defp suspicion_to_risk_level(_), do: :low

  defp risk_score_to_level(score) when score >= 0.8, do: :critical
  defp risk_score_to_level(score) when score >= 0.6, do: :high
  defp risk_score_to_level(score) when score >= 0.4, do: :medium
  defp risk_score_to_level(_), do: :low
end
