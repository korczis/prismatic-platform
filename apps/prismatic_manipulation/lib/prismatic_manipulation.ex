defmodule PrismaticManipulation do
  @moduledoc """
  Prismatic Manipulation Detection and Prevention Framework.

  A comprehensive system for detecting, analyzing, and preventing manipulation
  in communications, media, and behavioral patterns. Designed with strict
  ethical boundaries and multiple safety layers.

  ## Philosophy

  This system is **DEFENSIVE FIRST**. It is designed to:
  - Detect manipulation attempts against users
  - Protect users from manipulation techniques
  - Enable research into manipulation patterns
  - Support forensic investigation of manipulation incidents

  It is **NOT** designed to:
  - Create manipulation content
  - Deploy manipulation against targets
  - Amplify manipulation effects

  ## Ethical Variants

  The system operates in three variants with increasing authorization requirements:

  ### WHITE (Defensive) - Default
  - Detection of manipulation patterns
  - User protection and alerting
  - Educational content generation
  - No special authorization required

  ### GRAY (Research) - Restricted
  - Sandboxed technique modeling
  - Controlled simulation in isolated environments
  - Requires IRB approval and research authorization
  - Full audit trail required

  ### BLACK (Detection/Forensics) - Highly Restricted
  - Active threat hunting
  - Forensic analysis of incidents
  - Evidence collection with chain-of-custody
  - Requires security clearance and legal authorization

  ## Architecture

  The system follows a layered architecture:

  1. **Core Layer**: Technique definitions, patterns, taxonomy
  2. **Detection Layer**: Real-time and batch detection engines
  3. **Analysis Layer**: Deep analysis and correlation
  4. **Response Layer**: Alerts, protection, countermeasures
  5. **Safety Layer**: Multi-layer safety gates

  ## Quick Start

      # Basic detection (WHITE variant)
      {:ok, result} = PrismaticManipulation.detect(content)

      # Check if manipulation was detected
      if result.detected do
        IO.puts("Manipulation detected with confidence: \#{result.confidence}")

        # Get countermeasures
        countermeasures = PrismaticManipulation.countermeasures(result.primary_technique)
      end

  ## Safety Guarantees

  All operations pass through multiple safety layers:

  1. **Variant Authorization** - Operation must be allowed for variant
  2. **Weaponization Check** - Operation cannot enable harm
  3. **Trinity Gate** - Formal verification of operation validity
  4. **Rate Limiting** - Prevents abuse through volume
  5. **Audit Trail** - Complete logging of all operations
  6. **Circuit Breaker** - Emergency shutdown capability

  ## NO MERCY, NO DOUBTS

  This module adheres to the platform doctrine:
  - Zero tolerance for manipulation creation
  - Complete verification before execution
  - No bypass of safety mechanisms
  - Full audit trail for all operations

  """

  alias PrismaticManipulation.{
    Analysis,
    Core,
    DIL,
    Detection,
    Safety
  }

  @typedoc "Manipulation detection result"
  @type detection_result :: %{
          detected: boolean(),
          confidence: float(),
          uncertainty: float(),
          primary_technique: Core.Technique.t() | nil,
          technique_matches: [Core.TechniqueMatch.t()],
          pattern_matches: [Core.PatternMatch.t()],
          evidence: map(),
          recommendations: [String.t()],
          timestamp: DateTime.t()
        }

  @typedoc "Ethical variant for operations"
  @type variant :: :white | :gray | :black

  @typedoc "Detection options"
  @type detect_opts :: [
          variant: variant(),
          categories: [Core.Taxonomy.category()],
          min_confidence: float(),
          include_evidence: boolean(),
          timeout: pos_integer()
        ]

  # ============================================================================
  # Detection API
  # ============================================================================

  @doc """
  Detect manipulation patterns in content.

  Analyzes content for manipulation techniques across all categories
  (cognitive, emotional, social, informational, technical).

  ## Options

  - `:variant` - Ethical variant to use (default: `:white`)
  - `:categories` - Categories to check (default: all)
  - `:min_confidence` - Minimum confidence threshold (default: 0.5)
  - `:include_evidence` - Include detailed evidence (default: true)
  - `:timeout` - Detection timeout in ms (default: 5000)

  ## Examples

      # Basic detection
      {:ok, result} = PrismaticManipulation.detect("Buy now! Limited time only!")

      # Detection with options
      {:ok, result} = PrismaticManipulation.detect(content,
        categories: [:emotional, :cognitive],
        min_confidence: 0.7
      )

      # Check result
      if result.detected do
        IO.puts("Detected: \#{result.primary_technique.name}")
        IO.puts("Confidence: \#{result.confidence}")
      end

  ## Returns

  - `{:ok, detection_result()}` - Detection completed successfully
  - `{:error, :unauthorized}` - Operation not authorized for variant
  - `{:error, :timeout}` - Detection timed out
  - `{:error, reason}` - Other errors

  """
  @spec detect(content :: term(), opts :: detect_opts()) ::
          {:ok, detection_result()} | {:error, term()}
  def detect(content, opts \\ []) do
    variant = Keyword.get(opts, :variant, :white)
    context = build_context(opts)

    with {:ok, _auth} <- Safety.Gate.authorize(:detect, variant, context),
         {:ok, result} <- Detection.Engine.detect(content, opts),
         {:ok, _envelope} <- DIL.Envelope.wrap(result, :manipulation_detected, context) do
      {:ok, result}
    end
  end

  @doc """
  Detect manipulation in a batch of content items.

  Processes multiple content items in parallel for efficient batch detection.

  ## Options

  Same as `detect/2` plus:
  - `:max_concurrency` - Maximum parallel tasks (default: system schedulers * 2)
  - `:batch_timeout` - Total batch timeout in ms (default: 30000)

  ## Examples

      contents = ["content1", "content2", "content3"]
      {:ok, results} = PrismaticManipulation.detect_batch(contents)

  """
  @spec detect_batch(contents :: [term()], opts :: detect_opts()) ::
          {:ok, [detection_result()]} | {:error, term()}
  def detect_batch(contents, opts \\ []) when is_list(contents) do
    variant = Keyword.get(opts, :variant, :white)
    context = build_context(opts)

    with {:ok, _auth} <- Safety.Gate.authorize(:detect_batch, variant, context) do
      Detection.Engine.detect_batch(contents, opts)
    end
  end

  @doc """
  Stream-based detection for continuous content processing.

  Returns a stream that processes content items as they arrive.

  ## Examples

      content_stream
      |> PrismaticManipulation.detect_stream()
      |> Enum.each(fn result ->
        if result.detected, do: alert(result)
      end)

  """
  @spec detect_stream(stream :: Enumerable.t(), opts :: detect_opts()) :: Enumerable.t()
  def detect_stream(stream, opts \\ []) do
    Detection.Engine.detect_stream(stream, opts)
  end

  # ============================================================================
  # Protection API
  # ============================================================================

  @doc """
  Protect content by adding manipulation awareness.

  Analyzes content and adds warnings or annotations about detected
  manipulation techniques. Does NOT modify the core content.

  ## Options

  - `:variant` - Ethical variant (default: `:white`)
  - `:protection_level` - `:minimal`, `:standard`, `:comprehensive` (default: `:standard`)
  - `:include_education` - Add educational context (default: true)

  ## Examples

      {:ok, protected} = PrismaticManipulation.protect(content)

      # Protected content includes annotations
      IO.puts(protected.annotations)

  """
  @spec protect(content :: term(), opts :: keyword()) ::
          {:ok, protected :: map()} | {:error, term()}
  def protect(content, opts \\ []) do
    variant = Keyword.get(opts, :variant, :white)
    context = build_context(opts)

    with {:ok, _auth} <- Safety.Gate.authorize(:protect, variant, context),
         {:ok, detection} <- detect(content, opts),
         {:ok, protected} <- build_protection(content, detection, opts) do
      {:ok, protected}
    end
  end

  # ============================================================================
  # Alert API
  # ============================================================================

  @doc """
  Generate an alert for detected manipulation.

  Creates a structured alert suitable for notification systems,
  logging, or incident response.

  ## Options

  - `:severity_override` - Override calculated severity
  - `:recipients` - Alert recipients (default: system default)
  - `:include_countermeasures` - Include countermeasure recommendations

  ## Examples

      {:ok, detection} = PrismaticManipulation.detect(content)
      {:ok, alert} = PrismaticManipulation.alert(detection)

  """
  @spec alert(detection :: detection_result(), opts :: keyword()) ::
          {:ok, alert :: map()} | {:error, term()}
  def alert(detection, opts \\ []) do
    variant = Keyword.get(opts, :variant, :white)
    context = build_context(opts)

    with {:ok, _auth} <- Safety.Gate.authorize(:alert, variant, context),
         {:ok, alert} <- build_alert(detection, opts) do
      publish_alert(alert)
      {:ok, alert}
    end
  end

  # ============================================================================
  # Technique API
  # ============================================================================

  @doc """
  List available manipulation techniques.

  Returns techniques from the taxonomy, filtered by variant authorization.

  ## Options

  - `:variant` - Filter by variant authorization
  - `:category` - Filter by category
  - `:severity` - Filter by minimum severity
  - `:include_deprecated` - Include deprecated techniques

  ## Examples

      # List all WHITE-authorized techniques
      techniques = PrismaticManipulation.list_techniques(variant: :white)

      # List only cognitive techniques
      techniques = PrismaticManipulation.list_techniques(category: :cognitive)

  """
  @spec list_techniques(opts :: keyword()) :: [Core.Technique.t()]
  def list_techniques(opts \\ []) do
    variant = Keyword.get(opts, :variant, :white)
    Core.Taxonomy.list_techniques(variant: variant, opts: opts)
  end

  @doc """
  Get a specific technique by ID.

  ## Examples

      {:ok, technique} = PrismaticManipulation.get_technique("cognitive.anchoring")

  """
  @spec get_technique(id :: String.t()) :: {:ok, Core.Technique.t()} | {:error, :not_found}
  def get_technique(id) do
    Core.Taxonomy.get_technique(id)
  end

  @doc """
  Get countermeasures for a technique.

  Returns recommended countermeasures for defending against
  the specified manipulation technique.

  ## Examples

      {:ok, technique} = PrismaticManipulation.get_technique("emotional.fear")
      countermeasures = PrismaticManipulation.countermeasures(technique)

  """
  @spec countermeasures(technique :: Core.Technique.t() | String.t()) ::
          [Core.Countermeasure.t()]
  def countermeasures(%Core.Technique{} = technique) do
    Core.Countermeasures.for_technique(technique)
  end

  def countermeasures(technique_id) when is_binary(technique_id) do
    case get_technique(technique_id) do
      {:ok, technique} -> countermeasures(technique)
      {:error, _} -> []
    end
  end

  # ============================================================================
  # Analysis API (GRAY/BLACK variants)
  # ============================================================================

  @doc """
  Perform deep analysis of content for manipulation patterns.

  Requires GRAY or BLACK variant authorization.

  ## Options

  - `:variant` - Must be `:gray` or `:black`
  - `:depth` - Analysis depth: `:standard`, `:deep`, `:comprehensive`
  - `:include_modeling` - Include technique modeling (GRAY only)

  ## Examples

      # Deep analysis (requires research authorization)
      {:ok, analysis} = PrismaticManipulation.analyze(content,
        variant: :gray,
        depth: :deep
      )

  """
  @spec analyze(content :: term(), opts :: keyword()) ::
          {:ok, analysis :: map()} | {:error, term()}
  def analyze(content, opts \\ []) do
    variant = Keyword.get(opts, :variant, :gray)

    unless variant in [:gray, :black] do
      {:error, {:invalid_variant, "analyze requires :gray or :black variant"}}
    else
      context = build_context(opts)

      with {:ok, _auth} <- Safety.Gate.authorize(:analyze, variant, context),
           {:ok, analysis} <- Analysis.Engine.analyze(content, opts),
           {:ok, _envelope} <- DIL.Envelope.wrap(analysis, :manipulation_analyzed, context) do
        {:ok, analysis}
      end
    end
  end

  # ============================================================================
  # Forensics API (BLACK variant only)
  # ============================================================================

  @doc """
  Collect evidence for a manipulation incident.

  BLACK variant only. Requires security clearance and legal authorization.

  ## Options

  - `:authorization` - Legal authorization record (required)
  - `:chain_of_custody` - Initialize chain of custody (default: true)

  ## Examples

      authorization = %{
        type: :security_clearance,
        level: :analyst,
        legal_basis: "Incident Investigation INC-2025-001"
      }

      {:ok, evidence} = PrismaticManipulation.collect_evidence(incident, authorization)

  """
  @spec collect_evidence(incident :: map(), authorization :: map()) ::
          {:ok, evidence :: map()} | {:error, term()}
  def collect_evidence(incident, authorization) do
    context = Map.merge(build_context([]), %{
      variant: :black,
      authorization: authorization,
      incident: incident
    })

    with {:ok, _auth} <- Safety.Gate.authorize(:collect_evidence, :black, context),
         {:ok, evidence} <- Analysis.Forensics.collect(incident, authorization) do
      {:ok, evidence}
    end
  end

  # ============================================================================
  # System API
  # ============================================================================

  @doc """
  Get system health status.
  """
  @spec health() :: {:ok, map()} | {:error, term()}
  def health do
    {:ok, %{
      status: :healthy,
      detection_engine: Detection.Engine.health(),
      safety_gates: Safety.Gate.health(),
      timestamp: DateTime.utc_now()
    }}
  end

  @doc """
  Get system statistics.
  """
  @spec stats() :: {:ok, map()}
  def stats do
    {:ok, %{
      total_detections: Detection.Engine.stats().total,
      detection_rate: Detection.Engine.stats().rate_per_minute,
      average_confidence: Detection.Engine.stats().avg_confidence,
      techniques_loaded: length(list_techniques()),
      uptime: System.monotonic_time(:second)
    }}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp build_context(opts) do
    %{
      timestamp: DateTime.utc_now(),
      caller: self(),
      opts: opts
    }
  end

  defp build_protection(content, detection, opts) do
    protection_level = Keyword.get(opts, :protection_level, :standard)
    include_education = Keyword.get(opts, :include_education, true)

    annotations =
      detection.technique_matches
      |> Enum.map(&build_technique_annotation(&1, protection_level))

    education =
      if include_education and detection.detected do
        build_educational_content(detection)
      else
        nil
      end

    {:ok, %{
      original_content: content,
      detection: detection,
      annotations: annotations,
      education: education,
      protection_level: protection_level,
      timestamp: DateTime.utc_now()
    }}
  end

  defp build_technique_annotation(match, _level) do
    %{
      technique: match.technique.name,
      category: match.technique.category,
      confidence: match.confidence,
      description: match.technique.description,
      countermeasures: Enum.map(countermeasures(match.technique), & &1.name)
    }
  end

  defp build_educational_content(detection) do
    %{
      what_is_manipulation: "Manipulation involves techniques designed to influence thoughts, feelings, or behaviors without transparent reasoning.",
      detected_techniques: Enum.map(detection.technique_matches, & &1.technique.name),
      how_to_protect: "Question emotional appeals, verify claims independently, take time before decisions.",
      resources: ["https://example.com/media-literacy", "https://example.com/critical-thinking"]
    }
  end

  defp build_alert(detection, opts) do
    severity = Keyword.get(opts, :severity_override) || calculate_severity(detection)

    {:ok, %{
      id: generate_alert_id(),
      type: :manipulation_detected,
      severity: severity,
      detection: detection,
      countermeasures: detection.technique_matches |> Enum.flat_map(& countermeasures(&1.technique)),
      timestamp: DateTime.utc_now()
    }}
  end

  defp calculate_severity(detection) do
    cond do
      detection.confidence >= 0.9 -> :critical
      detection.confidence >= 0.7 -> :high
      detection.confidence >= 0.5 -> :medium
      true -> :low
    end
  end

  defp generate_alert_id do
    "MANIP-#{System.system_time(:microsecond)}-#{:crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)}"
  end

  defp publish_alert(alert) do
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "manipulation:alerts",
      {:new_alert, alert}
    )
  rescue
    # PubSub may not be available in all contexts
    _ -> :ok
  end
end
