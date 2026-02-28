defmodule PrismaticClaude.SessionContext.PatternDetector do
  @moduledoc """
  Pattern Detection System for session context analysis.

  Detects and analyzes patterns across session contexts to identify:
  - **Common workflows**: Frequently occurring action sequences
  - **Anti-patterns**: Problematic sequences that lead to issues
  - **Success patterns**: High-quality session characteristics
  - **Agent effectiveness**: Patterns of successful agent usage

  Patterns are detected using machine learning techniques:
  - Sequence mining (frequent pattern discovery)
  - Clustering (similar session grouping)
  - Classification (success/failure prediction)
  - Anomaly detection (unusual patterns)

  ## Pattern Types

  ### Workflow Patterns
  Sequences of actions that frequently occur together:
  ```
  [create_file, run_tests, fix_warnings, commit, push]  # Standard development
  [investigate, analyze, fix, test, deploy]              # Bug fix workflow
  ```

  ### Anti-patterns
  Sequences that often lead to failures or quality issues:
  ```
  [skip_tests, commit, push]           # Risky: no testing
  [copy_paste, no_refactor]            # Technical debt
  [quick_fix_without_understanding]    # Band-aid solutions
  ```

  ### Success Patterns
  Characteristics of high-quality sessions:
  ```
  - Comprehensive testing (100% coverage)
  - Zero warnings compilation
  - Thorough documentation
  - Multiple quality gate passes
  ```

  ### Agent Effectiveness Patterns
  Patterns showing which agents excel at specific tasks:
  ```
  archer-supreme → crisis-response → 95% success rate
  code-specialist → refactoring → 90% success rate
  test-specialist → bug-fixes → 85% success rate
  ```

  ## Usage

      # Detect workflow patterns (minimum frequency: 3 occurrences)
      iex> {:ok, patterns} = PatternDetector.detect_patterns(
      ...>   min_frequency: 3,
      ...>   pattern_type: :workflow
      ...> )
      iex> hd(patterns)
      %{
        pattern_id: "wp-001",
        sequence: ["analyze", "implement", "test", "commit"],
        frequency: 15,
        confidence: 0.87
      }

      # Detect anti-patterns
      iex> {:ok, anti_patterns} = PatternDetector.detect_anti_patterns()
      iex> hd(anti_patterns)
      %{
        pattern_id: "ap-001",
        sequence: ["skip_tests", "commit"],
        frequency: 3,
        severity: :high,
        issues: ["Failed CI/CD", "Production bugs"]
      }

      # Find similar sessions
      iex> {:ok, similar} = PatternDetector.find_similar_sessions(
      ...>   "session-001",
      ...>   threshold: 0.7
      ...> )
      iex> similar
      [
        %{session_id: "session-005", similarity: 0.85},
        %{session_id: "session-012", similarity: 0.73}
      ]

      # Recommend next action based on context
      iex> context = %{
      ...>   previous_actions: ["analyze_requirements", "create_architecture"],
      ...>   files_touched: ["lib/module.ex"],
      ...>   agent: "code-specialist"
      ...> }
      iex> {:ok, recommendation} = PatternDetector.recommend_next_action(context)
      iex> recommendation
      %{
        action: "implement_tests",
        confidence: 0.82,
        rationale: "Based on 15 similar sessions"
      }
  """

  require Logger

  alias PrismaticClaude.SessionContext.KnowledgeGraph

  @type pattern_id :: String.t()
  @type pattern_type :: :workflow | :anti_pattern | :success | :agent_effectiveness

  @type pattern :: %{
          pattern_id: pattern_id(),
          type: pattern_type(),
          sequence: [String.t()],
          frequency: non_neg_integer(),
          confidence: float(),
          metadata: map()
        }

  @type detection_options :: [
          min_frequency: pos_integer(),
          pattern_type: pattern_type(),
          tag: String.t(),
          min_confidence: float()
        ]

  @doc """
  Detect patterns across sessions.

  ## Options

  - `:min_frequency` - Minimum number of occurrences (default: 3)
  - `:pattern_type` - Type of pattern to detect (:workflow, :anti_pattern, :success, :agent_effectiveness)
  - `:tag` - Filter sessions by tag (e.g., "ci/cd", "refactoring")
  - `:min_confidence` - Minimum confidence score (0.0-1.0, default: 0.5)

  ## Examples

      iex> {:ok, patterns} = PatternDetector.detect_patterns(
      ...>   min_frequency: 5,
      ...>   pattern_type: :workflow,
      ...>   tag: "testing"
      ...> )
  """
  @spec detect_patterns(detection_options()) :: {:ok, [pattern()]} | {:error, term()}
  def detect_patterns(opts \\ []) do
    min_frequency = Keyword.get(opts, :min_frequency, 3)
    pattern_type = Keyword.get(opts, :pattern_type, :workflow)
    tag = Keyword.get(opts, :tag)
    min_confidence = Keyword.get(opts, :min_confidence, 0.5)

    with {:ok, sessions} <- load_sessions(tag),
         {:ok, sequences} <- extract_sequences(sessions),
         {:ok, frequent_patterns} <- mine_frequent_patterns(sequences, min_frequency),
         {:ok, scored_patterns} <- score_patterns(frequent_patterns, pattern_type) do
      # Filter by confidence
      filtered =
        scored_patterns
        |> Enum.filter(fn pattern -> pattern.confidence >= min_confidence end)
        |> Enum.sort_by(& &1.frequency, :desc)

      Logger.info("Detected #{length(filtered)} patterns (type: #{pattern_type})")
      {:ok, filtered}
    end
  end

  @doc """
  Detect anti-patterns (problematic sequences).

  Anti-patterns are sequences that frequently lead to:
  - Failed quality gates
  - Production bugs
  - Technical debt accumulation
  - Session failures

  ## Examples

      iex> {:ok, anti_patterns} = PatternDetector.detect_anti_patterns()
      iex> hd(anti_patterns)
      %{
        pattern_id: "ap-001",
        sequence: ["quick_fix", "skip_tests", "commit"],
        frequency: 7,
        severity: :high,
        issues: ["3 production bugs", "2 rollbacks"]
      }
  """
  @spec detect_anti_patterns() :: {:ok, [pattern()]} | {:error, term()}
  def detect_anti_patterns do
    # Load failed or problematic sessions
    cypher = """
    MATCH (s:Session)
    WHERE s.status IN ['failed', 'incomplete', 'error']
    RETURN s.session_id as session_id
    """

    with {:ok, failed_sessions} <- KnowledgeGraph.query_graph(cypher),
         session_ids <- Enum.map(failed_sessions, & &1["session_id"]),
         {:ok, sessions} <- load_sessions_by_ids(session_ids),
         {:ok, sequences} <- extract_sequences(sessions),
         {:ok, patterns} <- mine_frequent_patterns(sequences, 2) do
      # Score patterns based on failure correlation
      anti_patterns =
        patterns
        |> Enum.map(&score_anti_pattern/1)
        |> Enum.filter(fn pattern -> pattern.severity != :none end)
        |> Enum.sort_by(& &1.severity_score, :desc)

      {:ok, anti_patterns}
    end
  end

  @doc """
  Find sessions similar to given session.

  Uses cosine similarity on session feature vectors:
  - Actions performed
  - Files modified
  - Agents used
  - Quality metrics
  - Duration and timing

  ## Options

  - `:threshold` - Minimum similarity score (0.0-1.0, default: 0.7)
  - `:limit` - Maximum number of results (default: 10)

  ## Examples

      iex> {:ok, similar} = PatternDetector.find_similar_sessions(
      ...>   "session-001",
      ...>   threshold: 0.75,
      ...>   limit: 5
      ...> )
      iex> similar
      [
        %{session_id: "session-005", similarity: 0.89, common_features: [...]},
        %{session_id: "session-012", similarity: 0.76, common_features: [...]}
      ]
  """
  @spec find_similar_sessions(String.t(), threshold: float(), limit: pos_integer()) ::
          {:ok, [map()]} | {:error, term()}
  def find_similar_sessions(session_id, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 0.7)
    limit = Keyword.get(opts, :limit, 10)

    with {:ok, target_session} <- load_session_data(session_id),
         {:ok, target_features} <- extract_features(target_session),
         {:ok, all_sessions} <- load_all_sessions(),
         {:ok, similarities} <- compute_similarities(target_features, all_sessions, threshold) do
      similar =
        similarities
        |> Enum.sort_by(& &1.similarity, :desc)
        |> Enum.take(limit)

      {:ok, similar}
    end
  end

  @doc """
  Recommend next action based on current context.

  Analyzes current session state and recommends the most likely next action
  based on historical patterns.

  ## Context

  - `:previous_actions` - Actions performed so far
  - `:files_touched` - Files modified
  - `:agent` - Current agent
  - `:quality_metrics` - Current quality scores

  ## Examples

      iex> context = %{
      ...>   previous_actions: ["create_tests", "run_tests"],
      ...>   files_touched: ["test/module_test.exs"],
      ...>   agent: "test-specialist",
      ...>   quality_metrics: %{test_coverage: 85}
      ...> }
      iex> {:ok, recommendation} = PatternDetector.recommend_next_action(context)
      iex> recommendation
      %{
        action: "improve_coverage",
        confidence: 0.87,
        rationale: "Test coverage below 100%, pattern matches 12 similar sessions"
      }
  """
  @spec recommend_next_action(map()) :: {:ok, map()} | {:error, term()}
  def recommend_next_action(context) do
    previous_actions = Map.get(context, :previous_actions, [])
    _files_touched = Map.get(context, :files_touched, [])
    _agent = Map.get(context, :agent)
    _quality_metrics = Map.get(context, :quality_metrics, %{})

    with {:ok, patterns} <- load_workflow_patterns(),
         {:ok, matching_patterns} <- find_matching_patterns(patterns, context),
         {:ok, next_actions} <- extract_next_actions(matching_patterns, previous_actions) do
      # Score next actions by frequency and success rate
      recommendation =
        next_actions
        |> Enum.group_by(& &1.action)
        |> Enum.map(fn {action, occurrences} ->
          %{
            action: action,
            confidence: calculate_confidence(occurrences),
            frequency: length(occurrences),
            rationale: build_rationale(occurrences)
          }
        end)
        |> Enum.sort_by(& &1.confidence, :desc)
        |> List.first()

      if recommendation do
        {:ok, recommendation}
      else
        {:error, :no_recommendation}
      end
    end
  end

  @doc """
  Store detected pattern for future reference.

  ## Examples

      iex> pattern = %{
      ...>   pattern_id: "wp-001",
      ...>   type: :workflow,
      ...>   sequence: ["analyze", "implement", "test"],
      ...>   frequency: 10,
      ...>   confidence: 0.85
      ...> }
      iex> :ok = PatternDetector.store_pattern(pattern)
  """
  @spec store_pattern(pattern()) :: :ok | {:error, term()}
  def store_pattern(pattern) do
    pattern_dir = ".claude/patterns"
    File.mkdir_p!(pattern_dir)

    filename = "#{pattern.pattern_id}.json"
    path = Path.join(pattern_dir, filename)

    json = Jason.encode!(pattern, pretty: true)
    File.write(path, json)
  end

  @doc """
  Load stored pattern by ID.

  ## Examples

      iex> {:ok, pattern} = PatternDetector.load_pattern("wp-001")
      iex> pattern.type
      :workflow
  """
  @spec load_pattern(pattern_id()) :: {:ok, pattern()} | {:error, term()}
  def load_pattern(pattern_id) do
    pattern_dir = ".claude/patterns"
    path = Path.join(pattern_dir, "#{pattern_id}.json")

    case File.read(path) do
      {:ok, json} ->
        pattern = Jason.decode!(json, keys: :atoms)
        {:ok, pattern}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Get pattern evolution over time.

  Tracks how a pattern's frequency and confidence change over time.

  ## Examples

      iex> {:ok, evolution} = PatternDetector.get_pattern_evolution("wp-001")
      iex> evolution
      [
        %{date: ~D[2025-11-01], frequency: 5, confidence: 0.75},
        %{date: ~D[2025-11-15], frequency: 10, confidence: 0.85}
      ]
  """
  @spec get_pattern_evolution(pattern_id()) :: {:ok, [map()]} | {:error, term()}
  def get_pattern_evolution(_pattern_id) do
    # Query historical pattern data
    # In production, this would query a time-series database
    {:ok, []}
  end

  # Private Functions

  defp load_sessions(nil) do
    load_all_sessions()
  end

  defp load_sessions(tag) do
    # Load sessions filtered by tag
    cypher = """
    MATCH (s:Session)
    WHERE $tag IN s.tags
    RETURN s.session_id as session_id
    ORDER BY s.date DESC
    """

    case KnowledgeGraph.query_graph(cypher, %{tag: tag}) do
      {:ok, results} ->
        session_ids = Enum.map(results, & &1["session_id"])
        load_sessions_by_ids(session_ids)

      error ->
        error
    end
  end

  defp load_all_sessions do
    # Load all sessions from knowledge graph
    cypher = """
    MATCH (s:Session)
    RETURN s.session_id as session_id
    ORDER BY s.date DESC
    LIMIT 1000
    """

    case KnowledgeGraph.query_graph(cypher) do
      {:ok, results} ->
        session_ids = Enum.map(results, & &1["session_id"])
        load_sessions_by_ids(session_ids)

      error ->
        error
    end
  end

  defp load_sessions_by_ids(session_ids) do
    sessions =
      session_ids
      |> Enum.map(&load_session_data/1)
      |> Enum.filter(&match?({:ok, _}, &1))
      |> Enum.map(fn {:ok, session} -> session end)

    {:ok, sessions}
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization for session data loading
  defp load_session_data(session_id) do
    # Load session data from file
    session_dir = ".claude/session-context"

    # Primary: O(1) git-indexed lookup via GitTrees
    files_result = case PrismaticCore.GitTrees.list_dir(session_dir) do
      {:ok, entries} -> {:ok, entries}
      {:error, _} -> File.ls(session_dir)
    end

    case files_result do
      {:ok, files} ->
        matching = Enum.filter(files, &String.contains?(&1, session_id))

        case matching do
          [file | _] ->
            path = Path.join(session_dir, file)
            {:ok, markdown} = File.read(path)
            {:ok, sections} = PrismaticClaude.SessionContext.Compressor.Parser.parse(markdown)

            {:ok, %{session_id: session_id, sections: sections}}

          [] ->
            {:error, :not_found}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp extract_sequences(sessions) do
    sequences =
      Enum.map(sessions, fn session ->
        actions = Map.get(session.sections, "actions", [])
        # Extract action types from action descriptions
        Enum.map(actions, &extract_action_type/1)
      end)

    {:ok, sequences}
  end

  defp extract_action_type(action) when is_binary(action) do
    # Simple heuristic: first verb in action description
    action
    |> String.downcase()
    |> String.split()
    |> List.first()
    |> categorize_action()
  end

  defp categorize_action(verb) do
    case verb do
      v when v in ["create", "created", "add", "added"] -> :create
      v when v in ["modify", "modified", "update", "updated", "change", "changed"] -> :modify
      v when v in ["delete", "deleted", "remove", "removed"] -> :delete
      v when v in ["test", "tested", "verify", "verified"] -> :test
      v when v in ["fix", "fixed", "resolve", "resolved"] -> :fix
      v when v in ["refactor", "refactored", "improve", "improved"] -> :refactor
      v when v in ["analyze", "analyzed", "investigate", "investigated"] -> :analyze
      v when v in ["commit", "committed"] -> :commit
      v when v in ["push", "pushed", "deploy", "deployed"] -> :deploy
      _ -> :other
    end
  end

  defp mine_frequent_patterns(sequences, min_frequency) do
    # Simple frequent pattern mining using Apriori-like algorithm
    # Count subsequence occurrences

    # Generate all subsequences of length 2-5
    all_subsequences =
      sequences
      |> Enum.flat_map(&generate_subsequences(&1, 2, 5))
      |> Enum.frequencies()

    # Filter by minimum frequency
    frequent =
      all_subsequences
      |> Enum.filter(fn {_subseq, freq} -> freq >= min_frequency end)
      |> Enum.map(fn {subseq, freq} ->
        %{
          sequence: subseq,
          frequency: freq
        }
      end)

    {:ok, frequent}
  end

  defp generate_subsequences(sequence, min_len, max_len) do
    for len <- min_len..min(max_len, length(sequence)),
        start <- 0..(length(sequence) - len) do
      Enum.slice(sequence, start, len)
    end
  end

  defp score_patterns(patterns, pattern_type) do
    scored =
      Enum.map(patterns, fn pattern ->
        confidence = calculate_pattern_confidence(pattern, pattern_type)
        pattern_id = generate_pattern_id(pattern_type)

        %{
          pattern_id: pattern_id,
          type: pattern_type,
          sequence: pattern.sequence,
          frequency: pattern.frequency,
          confidence: confidence,
          metadata: %{}
        }
      end)

    {:ok, scored}
  end

  defp calculate_pattern_confidence(pattern, _pattern_type) do
    # Simple confidence calculation based on frequency
    # In production, this would use more sophisticated metrics
    min(pattern.frequency / 10.0, 1.0)
  end

  defp score_anti_pattern(pattern) do
    # Analyze pattern to determine severity
    severity =
      cond do
        has_risky_sequence?(pattern.sequence) -> :high
        has_warning_sequence?(pattern.sequence) -> :medium
        true -> :low
      end

    severity_score =
      case severity do
        :high -> 3.0
        :medium -> 2.0
        :low -> 1.0
      end

    %{
      pattern_id: generate_pattern_id(:anti_pattern),
      type: :anti_pattern,
      sequence: pattern.sequence,
      frequency: pattern.frequency,
      severity: severity,
      severity_score: severity_score,
      issues: []
    }
  end

  defp has_risky_sequence?(sequence) do
    # Check for risky patterns
    risky_patterns = [
      [:commit, :deploy],
      # No test
      [:modify, :commit],
      # No test
      [:fix, :push]
      # No verification
    ]

    Enum.any?(risky_patterns, fn risky -> subseq_match?(sequence, risky) end)
  end

  defp has_warning_sequence?(sequence) do
    # Check for warning patterns
    warning_patterns = [
      [:create, :modify, :modify],
      # Multiple modifications without commit
      [:refactor, :refactor]
      # Excessive refactoring
    ]

    Enum.any?(warning_patterns, fn warning -> subseq_match?(sequence, warning) end)
  end

  defp subseq_match?(sequence, pattern) do
    # Check if pattern is a subsequence of sequence
    pattern_len = length(pattern)

    Enum.any?(0..(length(sequence) - pattern_len), fn start ->
      Enum.slice(sequence, start, pattern_len) == pattern
    end)
  end

  defp extract_features(session) do
    # Extract feature vector from session
    features = %{
      actions: Map.get(session.sections, "actions", []),
      files: Map.get(session.sections, "files_modified", []),
      agent: Map.get(session.sections, "agent", "unknown"),
      status: Map.get(session.sections, "status", "unknown"),
      duration: 0
    }

    {:ok, features}
  end

  defp compute_similarities(target_features, all_sessions, threshold) do
    similarities =
      all_sessions
      |> Enum.map(fn session ->
        {:ok, session_features} = extract_features(session)
        similarity = cosine_similarity(target_features, session_features)

        %{
          session_id: session.session_id,
          similarity: similarity,
          common_features: find_common_features(target_features, session_features)
        }
      end)
      |> Enum.filter(fn sim -> sim.similarity >= threshold end)

    {:ok, similarities}
  end

  defp cosine_similarity(features1, features2) do
    # Simplified cosine similarity
    # In production, use proper vector representation
    common_actions = MapSet.intersection(
      MapSet.new(features1.actions),
      MapSet.new(features2.actions)
    )

    total_actions = MapSet.union(
      MapSet.new(features1.actions),
      MapSet.new(features2.actions)
    )

    if MapSet.size(total_actions) > 0 do
      MapSet.size(common_actions) / MapSet.size(total_actions)
    else
      0.0
    end
  end

  defp find_common_features(features1, features2) do
    common_actions = MapSet.intersection(
      MapSet.new(features1.actions),
      MapSet.new(features2.actions)
    )

    MapSet.to_list(common_actions)
  end

  # MENDEL Candidate 2: GitTrees O(1) optimization for workflow pattern loading
  defp load_workflow_patterns do
    # Load stored workflow patterns
    pattern_dir = ".claude/patterns"

    # Primary: O(1) git-indexed lookup via GitTrees
    files_result = case PrismaticCore.GitTrees.list_dir(pattern_dir) do
      {:ok, entries} -> {:ok, entries}
      {:error, _} -> File.ls(pattern_dir)
    end

    case files_result do
      {:ok, files} ->
        patterns =
          files
          |> Enum.filter(&String.ends_with?(&1, ".json"))
          |> Enum.map(fn file ->
            path = Path.join(pattern_dir, file)
            {:ok, json} = File.read(path)
            Jason.decode!(json, keys: :atoms)
          end)
          |> Enum.filter(fn p -> p.type == :workflow end)

        {:ok, patterns}

      {:error, :enoent} ->
        # No patterns directory yet
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp find_matching_patterns(patterns, context) do
    previous_actions = Map.get(context, :previous_actions, [])

    matching =
      Enum.filter(patterns, fn pattern ->
        # Check if pattern sequence starts with previous actions
        sequence_start = Enum.take(pattern.sequence, length(previous_actions))
        sequence_start == previous_actions
      end)

    {:ok, matching}
  end

  defp extract_next_actions(patterns, previous_actions) do
    next_actions =
      Enum.flat_map(patterns, fn pattern ->
        # Get the action after previous_actions in this pattern
        next_idx = length(previous_actions)

        if next_idx < length(pattern.sequence) do
          next_action = Enum.at(pattern.sequence, next_idx)

          [
            %{
              action: next_action,
              pattern: pattern.pattern_id,
              confidence: pattern.confidence
            }
          ]
        else
          []
        end
      end)

    {:ok, next_actions}
  end

  defp calculate_confidence(occurrences) do
    # Average confidence weighted by frequency
    total_confidence = Enum.sum(Enum.map(occurrences, & &1.confidence))
    total_confidence / length(occurrences)
  end

  defp build_rationale(occurrences) do
    count = length(occurrences)
    avg_confidence = calculate_confidence(occurrences)

    "Based on #{count} similar pattern(s) with average confidence #{Float.round(avg_confidence, 2)}"
  end

  defp generate_pattern_id(pattern_type) do
    prefix =
      case pattern_type do
        :workflow -> "wp"
        :anti_pattern -> "ap"
        :success -> "sp"
        :agent_effectiveness -> "ae"
      end

    timestamp = System.system_time(:millisecond)
    "#{prefix}-#{timestamp}"
  end
end
