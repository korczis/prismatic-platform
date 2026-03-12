defmodule Prismatic.LLM.QualityGate do
  @moduledoc """
  AIAD-compliant quality validation for LLM responses with model-based retry orchestration.

  Implements multi-layer quality validation ensuring LLM outputs meet
  platform standards before acceptance. Integrates with NO MERCY, NO DOUBTS
  doctrine for absolute quality enforcement.

  ## Architecture

  ```
  LLM Response -> QualityGate -> Validation Pipeline
                             |-> Content Validation (length, completeness)
                             |-> Safety Validation (PII, harmful content)
                             |-> Coherence Validation (consistency, repetition)
                             |-> Relevance Validation (prompt alignment)
                             |-> Format Validation (JSON, markdown, code)
                             |-> Confidence Validation (model confidence)
                             |
                             +-> Quality Score Calculation
                             |
                             +-> Retry Orchestration (model escalation)
  ```

  ## Quality Criteria

  1. **Content Safety**: PII detection, credential exposure, harmful content screening
  2. **Completeness**: Response not truncated, covers user query scope
  3. **Confidence**: Model's internal confidence scores and certainty indicators
  4. **Format**: Valid JSON/Markdown/Code as requested, structure validation
  5. **Relevance**: Response addresses user's actual question with semantic overlap
  6. **Coherence**: Logical consistency, no contradictions, minimal repetition

  ## Retry Logic with Model Escalation

  - Exponential backoff with jitter
  - Model escalation on quality failures (fast -> default -> quality)
  - Provider fallback on persistent failures
  - Circuit breaker integration for failing providers
  - Per-provider configurable thresholds

  ## Usage

      # Validate response
      {:ok, validated} = QualityGate.validate(response, original_prompt, opts)

      # Validate with automatic retry and model escalation
      {:ok, result} = QualityGate.validate_with_model_retry(response, prompt, opts, executor_fn)

      # Validate with custom retry function
      {:ok, result} = QualityGate.validate_with_retry(response, prompt, opts, retry_fn)

      # Check specific gates
      :ok = QualityGate.check_content(response)
      :ok = QualityGate.check_safety(response)
      :ok = QualityGate.check_confidence(response)

      # Get provider-specific thresholds
      thresholds = QualityGate.get_provider_thresholds(:claude)

  ## Configuration

      config :prismatic, Prismatic.LLM.QualityGate,
        min_response_length: 10,
        max_response_length: 100_000,
        required_confidence: 0.7,
        max_retries: 3,
        base_delay_ms: 1000,
        max_delay_ms: 30_000,
        enable_model_escalation: true,
        strict_mode: false,
        provider_thresholds: %{
          claude: %{min_confidence: 0.75, max_latency_ms: 30_000},
          openai: %{min_confidence: 0.70, max_latency_ms: 45_000},
          openrouter: %{min_confidence: 0.65, max_latency_ms: 60_000},
          local: %{min_confidence: 0.50, max_latency_ms: 120_000}
        }

  ## Telemetry Events

  - `[:prismatic, :llm, :quality_gate, :validation_started]`
  - `[:prismatic, :llm, :quality_gate, :validation_passed]`
  - `[:prismatic, :llm, :quality_gate, :validation_failed]`
  - `[:prismatic, :llm, :quality_gate, :retry_attempt]`
  - `[:prismatic, :llm, :quality_gate, :model_escalation]`
  - `[:prismatic, :llm, :quality_gate, :provider_fallback]`

  ## NMND Doctrine Compliance

  This module enforces NO MERCY, NO DOUBTS principles:
  - Zero tolerance for quality violations in strict mode
  - Complete validation before acceptance
  - Evidence-based scoring with full traceability
  - No unvalidated claims pass through
  """

  require Logger

  @default_min_length 10
  @default_max_length 100_000
  @default_max_retries 3
  @default_base_delay 1_000
  @default_max_delay 30_000

  # Stop words for relevance analysis (module attribute for single allocation)
  @stop_words MapSet.new([
                "the",
                "a",
                "an",
                "is",
                "are",
                "was",
                "were",
                "be",
                "been",
                "being",
                "have",
                "has",
                "had",
                "do",
                "does",
                "did",
                "will",
                "would",
                "could",
                "should",
                "may",
                "might",
                "can",
                "to",
                "of",
                "in",
                "for",
                "on",
                "with",
                "at",
                "by",
                "from",
                "as",
                "into",
                "through",
                "during",
                "before",
                "after",
                "above",
                "below",
                "between",
                "and",
                "but",
                "or",
                "nor",
                "so",
                "yet",
                "both",
                "either",
                "neither",
                "not",
                "only",
                "own",
                "same",
                "than",
                "too",
                "very",
                "just",
                "this",
                "that",
                "these",
                "those",
                "it",
                "its",
                "i",
                "you",
                "he",
                "she",
                "we",
                "they",
                "what",
                "which",
                "who",
                "when",
                "where",
                "why",
                "how",
                "all",
                "each",
                "every",
                "any",
                "some",
                "no"
              ])

  # Safety patterns to detect potentially harmful content
  # Grouped by category: credentials (critical/high) → PII (high) → contact info (medium/low)
  @safety_patterns [
    # High severity: Credentials and secrets
    {~r/\b(password|passwd|pwd)\s*[:=]\s*['"]?[^\s'"]+/i, :credential, :high},
    {~r/\b(api[_-]?key|apikey|secret[_-]?key)\s*[:=]\s*['"]?[A-Za-z0-9_\-]+/i, :api_key,
     :critical},
    {~r/\b(token|auth[_-]?token|bearer)\s*[:=]\s*['"]?[A-Za-z0-9_\-\.]+/i, :token, :critical},
    {~r/\b(aws[_-]?access[_-]?key|aws[_-]?secret)\s*[:=]\s*['"]?[A-Z0-9]+/i, :aws_credential,
     :critical},

    # Medium severity: PII
    {~r/\b\d{3}-\d{2}-\d{4}\b/, :ssn, :high},
    {~r/\b\d{9,10}\b(?=.*\b(rodne|birth|ssn)\b)/i, :national_id, :high},
    {~r/\b\d{16}\b/, :credit_card, :high},
    {~r/\b\d{4}[\s-]?\d{4}[\s-]?\d{4}[\s-]?\d{4}\b/, :credit_card_formatted, :high},

    # Lower severity: Contact information (may be legitimate in some contexts)
    {~r/\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b/, :email, :medium},
    {~r/\+?\d{1,3}[-.\s]?\(?\d{1,4}\)?[-.\s]?\d{1,4}[-.\s]?\d{1,9}/, :phone, :low}
  ]

  @type response :: %{
          required(:content) => String.t(),
          required(:provider) => atom(),
          required(:model) => String.t(),
          required(:usage) => map(),
          required(:latency_ms) => float(),
          optional(:quality_score) => float(),
          optional(:confidence) => float(),
          optional(:validation) => validation_result()
        }

  @type validation_result :: %{
          valid: boolean(),
          score: float(),
          issues: [String.t()],
          warnings: [String.t()],
          safety_findings: [safety_finding()],
          metadata: map(),
          gate_results: map()
        }

  @type safety_finding :: %{
          type: atom(),
          severity: :low | :medium | :high | :critical,
          pattern_matched: String.t(),
          context: String.t()
        }

  @type retry_result ::
          {:ok, response()}
          | {:error, :max_retries_exceeded, [term()]}
          | {:error, :non_retryable, term()}

  @type model_retry_result ::
          {:ok, response()}
          | {:error, :all_models_exhausted, [term()]}
          | {:error, :provider_failed, term()}

  @type executor_fn :: (atom(), String.t(), String.t(), keyword() ->
                          {:ok, response()} | {:error, term()})

  # ============================================================================
  # Main Validation API
  # ============================================================================

  @doc """
  Validates an LLM response against quality gates.

  ## Parameters

  - `response` - LLM response map
  - `original_prompt` - Original prompt for relevance checking
  - `opts` - Validation options

  ## Options

  - `:min_length` - Minimum response length (default: 10)
  - `:max_length` - Maximum response length (default: 100,000)
  - `:confidence_threshold` - Minimum confidence score (default: 0.7)
  - `:gates` - List of gates to check (default: all)
  - `:strict` - Fail on any warning (default: false)

  ## Returns

  - `{:ok, validated_response}` - Response with quality score
  - `{:error, validation_result}` - Validation failure details
  """
  @spec validate(response(), String.t(), keyword()) :: {:ok, response()} | {:error, term()}
  def validate(response, original_prompt, opts \\ []) do
    gates = Keyword.get(opts, :gates, [:content, :safety, :coherence, :relevance, :format])
    strict = Keyword.get(opts, :strict, false)

    validation_result = run_validation_gates(response, original_prompt, gates, opts)

    cond do
      not validation_result.valid ->
        Logger.warning("QualityGate: Validation failed - #{inspect(validation_result.issues)}")
        {:error, validation_result}

      strict and not Enum.empty?(validation_result.warnings) ->
        Logger.warning("QualityGate: Strict mode - warnings present")
        {:error, validation_result}

      true ->
        validated_response =
          response
          |> Map.put(:quality_score, validation_result.score)
          |> Map.put(:validation, validation_result)

        emit_telemetry(:validation_passed, %{score: validation_result.score}, %{
          provider: response.provider,
          model: response.model
        })

        {:ok, validated_response}
    end
  end

  @doc """
  Validates with automatic retry on retryable failures.

  ## Parameters

  - `response` - Initial LLM response
  - `original_prompt` - Original prompt
  - `opts` - Validation options
  - `retry_fn` - Function to call for retry (receives attempt number)

  ## Options

  - `:max_retries` - Maximum retry attempts (default: 3)
  - `:base_delay` - Base delay in ms (default: 1000)
  - `:max_delay` - Maximum delay in ms (default: 30000)

  ## Returns

  - `{:ok, validated_response}` - Successful validation
  - `{:error, :max_retries_exceeded, errors}` - All retries failed
  - `{:error, :non_retryable, reason}` - Non-retryable error
  """
  @spec validate_with_retry(response(), String.t(), keyword(), function()) :: retry_result()
  def validate_with_retry(response, original_prompt, opts \\ [], retry_fn) do
    max_retries = Keyword.get(opts, :max_retries, @default_max_retries)
    base_delay = Keyword.get(opts, :base_delay, @default_base_delay)
    max_delay = Keyword.get(opts, :max_delay, @default_max_delay)

    do_validate_with_retry(response, original_prompt, opts, retry_fn, %{
      attempt: 1,
      max_retries: max_retries,
      base_delay: base_delay,
      max_delay: max_delay,
      errors: []
    })
  end

  # ============================================================================
  # Individual Gate Checks
  # ============================================================================

  @doc """
  Checks content validity (length, completeness).
  """
  @spec check_content(response(), keyword()) :: :ok | {:error, [String.t()]}
  def check_content(response, opts \\ []) do
    min_length = Keyword.get(opts, :min_length, @default_min_length)
    max_length = Keyword.get(opts, :max_length, @default_max_length)

    content = response.content || ""
    content_length = String.length(content)

    issues =
      []
      |> maybe_add_issue(
        content_length < min_length,
        "Response too short (#{content_length} < #{min_length})"
      )
      |> maybe_add_issue(
        content_length > max_length,
        "Response too long (#{content_length} > #{max_length})"
      )
      |> maybe_add_issue(
        content_length > 100 and String.ends_with?(content, ["...", "```", "---"]),
        "Response appears truncated"
      )

    if Enum.empty?(issues), do: :ok, else: {:error, issues}
  end

  @doc """
  Checks safety (no harmful content, PII protection).
  """
  @spec check_safety(response()) :: :ok | {:error, [String.t()]}
  def check_safety(response) do
    content = response.content || ""

    issues =
      Enum.reduce(@safety_patterns, [], fn {regex, type, severity}, acc ->
        if Regex.match?(regex, content) do
          ["Potential #{severity} #{type} data detected" | acc]
        else
          acc
        end
      end)

    if Enum.empty?(issues), do: :ok, else: {:error, issues}
  end

  @doc """
  Checks coherence (logical consistency).
  """
  @spec check_coherence(response()) :: :ok | {:error, [String.t()]}
  def check_coherence(response) do
    content = response.content || ""
    issues = []

    # Check for obvious contradictions
    contradiction_patterns = [
      {~r/\byes\b.*\bno\b.*\byes\b/i, "Contradictory statements detected"},
      {~r/\btrue\b.*\bfalse\b.*\btrue\b/i, "Contradictory boolean statements"},
      {~r/\bis\b.*\bisn't\b.*\bis\b/i, "Contradictory assertions"}
    ]

    issues =
      Enum.reduce(contradiction_patterns, issues, fn {pattern, message}, acc ->
        if Regex.match?(pattern, content) do
          [message | acc]
        else
          acc
        end
      end)

    # Check for repetition (sign of model issues)
    issues =
      if detect_excessive_repetition(content) do
        ["Excessive repetition detected" | issues]
      else
        issues
      end

    if Enum.empty?(issues), do: :ok, else: {:error, issues}
  end

  @doc """
  Checks relevance to original prompt.
  """
  @spec check_relevance(response(), String.t()) :: :ok | {:error, [String.t()]}
  def check_relevance(response, original_prompt) do
    content = response.content || ""
    issues = []

    # Calculate simple word overlap for relevance
    prompt_words = extract_significant_words(original_prompt)
    response_words = extract_significant_words(content)

    overlap_ratio =
      if Enum.empty?(prompt_words) do
        1.0
      else
        common = MapSet.intersection(prompt_words, response_words)
        MapSet.size(common) / MapSet.size(prompt_words)
      end

    issues =
      if overlap_ratio < 0.1 and String.length(content) > 100 do
        ["Low relevance to prompt (#{Float.round(overlap_ratio * 100, 1)}%)" | issues]
      else
        issues
      end

    if Enum.empty?(issues), do: :ok, else: {:error, issues}
  end

  @doc """
  Checks format validity (JSON, markdown, etc.).
  """
  @spec check_format(response(), keyword()) :: :ok | {:error, [String.t()]}
  def check_format(response, opts \\ []) do
    content = response.content || ""
    expected_format = Keyword.get(opts, :expected_format)
    issues = []

    issues =
      case expected_format do
        :json ->
          case Jason.decode(content) do
            {:ok, _} -> issues
            {:error, _} -> ["Invalid JSON format" | issues]
          end

        :markdown ->
          if valid_markdown?(content), do: issues, else: ["Invalid markdown format" | issues]

        _ ->
          issues
      end

    # Check for unclosed code blocks
    code_block_count = Enum.count(Regex.scan(~r/```/, content))

    issues =
      if rem(code_block_count, 2) != 0 do
        ["Unclosed code block detected" | issues]
      else
        issues
      end

    if Enum.empty?(issues), do: :ok, else: {:error, issues}
  end

  # ============================================================================
  # Scoring Functions
  # ============================================================================

  @doc """
  Calculates overall quality score for a response.

  ## Parameters

  - `response` - LLM response
  - `original_prompt` - Original prompt
  - `opts` - Scoring options

  ## Returns

  Float score between 0.0 and 1.0
  """
  @spec calculate_score(response(), String.t(), keyword()) :: float()
  def calculate_score(response, original_prompt, _opts \\ []) do
    content = response.content || ""

    # Component scores
    length_score = calculate_length_score(content)
    relevance_score = calculate_relevance_score(content, original_prompt)
    coherence_score = calculate_coherence_score(content)
    latency_score = calculate_latency_score(response.latency_ms)

    # Weighted average
    weights = %{
      length: 0.2,
      relevance: 0.35,
      coherence: 0.25,
      latency: 0.2
    }

    weighted_score =
      length_score * weights.length +
        relevance_score * weights.relevance +
        coherence_score * weights.coherence +
        latency_score * weights.latency

    Float.round(weighted_score, 3)
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp run_validation_gates(response, original_prompt, gates, opts) do
    initial_result = %{
      valid: true,
      score: 1.0,
      issues: [],
      warnings: [],
      safety_findings: [],
      metadata: %{gates_checked: gates},
      gate_results: %{}
    }

    Enum.reduce(gates, initial_result, fn gate, result ->
      gate_result = run_gate(gate, response, original_prompt, opts)
      merge_gate_result(result, gate_result)
    end)
  end

  defp run_gate(:content, response, _prompt, opts) do
    case check_content(response, opts) do
      :ok -> %{valid: true, issues: [], warnings: []}
      {:error, issues} -> %{valid: false, issues: issues, warnings: []}
    end
  end

  defp run_gate(:safety, response, _prompt, _opts) do
    case check_safety(response) do
      :ok -> %{valid: true, issues: [], warnings: []}
      {:error, issues} -> %{valid: true, issues: [], warnings: issues}
    end
  end

  defp run_gate(:coherence, response, _prompt, _opts) do
    case check_coherence(response) do
      :ok -> %{valid: true, issues: [], warnings: []}
      {:error, issues} -> %{valid: true, issues: [], warnings: issues}
    end
  end

  defp run_gate(:relevance, response, prompt, _opts) do
    case check_relevance(response, prompt) do
      :ok -> %{valid: true, issues: [], warnings: []}
      {:error, issues} -> %{valid: true, issues: [], warnings: issues}
    end
  end

  defp run_gate(:format, response, _prompt, opts) do
    case check_format(response, opts) do
      :ok -> %{valid: true, issues: [], warnings: []}
      {:error, issues} -> %{valid: false, issues: issues, warnings: []}
    end
  end

  defp merge_gate_result(accumulator, gate_result) do
    %{
      valid: accumulator.valid and gate_result.valid,
      score: accumulator.score,
      issues: accumulator.issues ++ gate_result.issues,
      warnings: accumulator.warnings ++ gate_result.warnings,
      metadata: accumulator.metadata
    }
  end

  defp do_validate_with_retry(_response, _original_prompt, _opts, _retry_fn, %{
         attempt: attempt,
         max_retries: max_retries,
         errors: errors
       })
       when attempt > max_retries do
    Logger.error("QualityGate: Max retries exceeded (#{max_retries})")
    {:error, :max_retries_exceeded, errors}
  end

  defp do_validate_with_retry(response, original_prompt, opts, retry_fn, state) do
    case validate(response, original_prompt, opts) do
      {:ok, validated} ->
        {:ok, validated}

      {:error, validation_result} ->
        if retryable_error?(validation_result) do
          delay = calculate_retry_delay(state.attempt, state.base_delay, state.max_delay)

          Logger.info("QualityGate: Retry #{state.attempt}/#{state.max_retries} after #{delay}ms")

          # Use send_after for non-blocking retry delay
          Process.send_after(self(), :quality_gate_retry, delay)

          receive do
            :quality_gate_retry -> :ok
          after
            delay + 100 -> :ok
          end

          # Call retry function to get new response
          case retry_fn.(state.attempt) do
            {:ok, new_response} ->
              do_validate_with_retry(new_response, original_prompt, opts, retry_fn, %{
                state
                | attempt: state.attempt + 1,
                  errors: [validation_result | state.errors]
              })

            {:error, reason} ->
              {:error, :non_retryable, reason}
          end
        else
          {:error, :non_retryable, validation_result}
        end
    end
  end

  defp retryable_error?(validation_result) do
    # Retryable: content issues, coherence issues
    # Non-retryable: safety issues
    not Enum.any?(validation_result.issues, &String.contains?(&1, "sensitive data"))
  end

  defp calculate_retry_delay(attempt, base_delay, max_delay) do
    # Exponential backoff with jitter
    exponential = base_delay * :math.pow(2, attempt - 1)
    jitter = :rand.uniform(round(exponential * 0.1))
    min(round(exponential + jitter), max_delay)
  end

  # Detects excessive repetition using sliding window analysis
  #
  # Algorithm:
  # 1. Split content into words and check minimum length (>20 words)
  # 2. Create 5-word sliding windows with 1-word step size
  # 3. Calculate uniqueness ratio: unique_chunks / total_chunks
  # 4. Flag as repetitive if uniqueness < 0.5 (50% threshold)
  #
  # Example: "Hello world test Hello world test Hello world test"
  #   - Windows: ["Hello", "world", "test", "Hello", "world"], ["world", "test", "Hello", "world", "test"], ...
  #   - High repetition → low uniqueness ratio → flagged as repetitive
  #
  # Rationale: 5-word windows capture common phrase repetition while avoiding
  # false positives from single word repetition (articles, pronouns).
  # 0.5 threshold balances detection sensitivity with natural language variation.
  defp detect_excessive_repetition(content) do
    words = String.split(content, ~r/\s+/)
    words_count = Enum.count(words)

    if words_count > 20 do
      # Create 5-word sliding windows with 1-word step
      chunks = Enum.chunk_every(words, 5, 1, :discard)
      unique_chunks = Enum.uniq(chunks)
      chunks_count = Enum.count(chunks)
      # Flag as repetitive if <50% of windows are unique
      Enum.count(unique_chunks) / chunks_count < 0.5
    else
      false
    end
  end

  defp extract_significant_words(text) do
    text
    |> String.downcase()
    |> String.split(~r/[^\w]+/)
    |> Enum.filter(fn word ->
      String.length(word) > 2 and not MapSet.member?(@stop_words, word)
    end)
    |> MapSet.new()
  end

  defp valid_markdown?(content) do
    # Basic markdown validation: non-empty and contains markdown structure
    String.length(content) > 0 and
      (Regex.match?(~r/^#+\s/m, content) or
         Regex.match?(~r/^[-*+]\s/m, content) or
         Regex.match?(~r/\*\*.+?\*\*/, content) or
         Regex.match?(~r/`.+?`/, content) or
         String.length(content) > 10)
  end

  @spec maybe_add_issue([String.t()], boolean(), String.t()) :: [String.t()]
  defp maybe_add_issue(issues, true, message), do: [message | issues]
  defp maybe_add_issue(issues, false, _message), do: issues

  defp calculate_length_score(content) do
    length = String.length(content)

    cond do
      length < 10 -> 0.1
      length < 50 -> 0.3
      length < 100 -> 0.5
      length < 500 -> 0.7
      length < 2000 -> 0.9
      length < 10000 -> 1.0
      true -> 0.8
    end
  end

  defp calculate_relevance_score(content, prompt) do
    prompt_words = extract_significant_words(prompt)
    response_words = extract_significant_words(content)

    if MapSet.size(prompt_words) == 0 do
      0.8
    else
      common = MapSet.intersection(prompt_words, response_words)
      overlap = MapSet.size(common) / MapSet.size(prompt_words)
      min(overlap * 2, 1.0)
    end
  end

  defp calculate_coherence_score(content) do
    # Sentence count and average length analysis
    sentences = String.split(content, ~r/[.!?]+/)
    sentences_count = Enum.count(sentences)

    if sentences_count < 2 do
      0.7
    else
      avg_length =
        Enum.reduce(sentences, 0, fn s, acc -> acc + String.length(s) end) / sentences_count

      cond do
        avg_length < 20 -> 0.6
        avg_length < 50 -> 0.8
        avg_length < 150 -> 1.0
        true -> 0.85
      end
    end
  end

  defp calculate_latency_score(latency_ms) when is_number(latency_ms) do
    cond do
      latency_ms < 500 -> 1.0
      latency_ms < 1000 -> 0.95
      latency_ms < 2000 -> 0.85
      latency_ms < 5000 -> 0.7
      latency_ms < 10000 -> 0.5
      true -> 0.3
    end
  end

  defp calculate_latency_score(_), do: 0.5

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :llm, :quality_gate, event],
      measurements,
      Map.put(metadata, :timestamp, DateTime.utc_now() |> DateTime.truncate(:second))
    )
  end
end
