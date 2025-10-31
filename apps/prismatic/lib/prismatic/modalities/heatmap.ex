defmodule Prismatic.Modalities.Heatmap do
  @moduledoc """
  ASCII and SVG heatmap visualization for 12-layer × N-modality activation matrix.

  Renders modality activation states as color-coded heatmaps for monitoring
  cognitive/affective state at a glance.

  ## Matrix Structure (12 layers × ~10 modalities each = 120 total)

      L1:  Perceptual (10)       - Sensory processing
      L2:  Affective (10)        - Emotions, feelings
      L3:  Cognitive (11)        - Reasoning, thinking
      L4:  Motor (11)            - Movement, action
      L5:  Meta-cognitive (10)   - Thinking about thinking
      L6:  Motivational (10)     - Drives, goals
      L7:  Attentional (8)       - Focus, alertness
      L8:  Temporal (8)          - Time perception
      L9:  Spatial (8)           - Space perception
      L10: Epistemic (8)         - Knowledge awareness
      L11: Existential (8)       - Meaning, purpose
      L12: Transcendent (8)      - Peak experiences

  ## ASCII Heatmap Example

      Modality Activation Heatmap (12 layers)
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      L1  ████████░░  0.82  Perceptual
      L2  ███████░░░  0.67  Affective
      L3  █████░░░░░  0.51  Cognitive
      L4  ██████░░░░  0.59  Motor
      L5  ████░░░░░░  0.43  Meta-cognitive
      L6  ███████░░░  0.73  Motivational
      L7  █████████░  0.91  Attentional
      L8  ██████░░░░  0.61  Temporal
      L9  ████░░░░░░  0.38  Spatial
      L10 ███░░░░░░░  0.29  Epistemic
      L11 ██████░░░░  0.55  Existential
      L12 ████░░░░░░  0.41  Transcendent
      ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
      Legend: █ = active (>0.7), ░ = moderate (0.3-0.7), · = low (<0.3)

  ## SVG Heatmap Example

  Generates publication-quality SVG with:
  - Color gradient (viridis, plasma, inferno)
  - Interactive tooltips (modality name, value)
  - Responsive sizing
  - Export for papers, dashboards

  ## Usage

      # ASCII heatmap (terminal/logs)
      state = %{
        visual: 0.9,
        auditory: 0.7,
        # ... 118 more modalities
      }
      Heatmap.ascii(state) |> IO.puts()

      # SVG heatmap (web dashboard)
      svg = Heatmap.svg(state, colormap: :viridis, width: 800, height: 600)
      File.write!("heatmap.svg", svg)

  ## Neuroscience Application

  **Real-Time State Monitoring**:
  - Visualize "cognitive fingerprint" - unique activation pattern
  - Track state changes over time (e.g., stress → relaxation)
  - Compare states (e.g., ADHD vs neurotypical, meditation vs baseline)

  **Clinical Use Cases**:
  - Depression: Low L2 (affective), low L6 (motivational), low L11 (existential)
  - Flow state: High L7 (attentional), high L12 (transcendent), low L5 (meta-cognitive)
  - PTSD: High L2 (negative affect), low L8 (present moment), fragmented pattern
  """

  @type modality_state :: %{atom() => float()}
  @type colormap :: :grayscale | :viridis | :plasma | :inferno
  @type layer_stats :: %{
          layer: atom(),
          avg_activation: float(),
          modalities: [atom()],
          count: non_neg_integer()
        }

  @layers [
    {:l1_perceptual, "L1  Perceptual", 10},
    {:l2_affective, "L2  Affective", 10},
    {:l3_cognitive, "L3  Cognitive", 11},
    {:l4_motor, "L4  Motor", 11},
    {:l5_metacognitive, "L5  Meta-cognitive", 10},
    {:l6_motivational, "L6  Motivational", 10},
    {:l7_attentional, "L7  Attentional", 8},
    {:l8_temporal, "L8  Temporal", 8},
    {:l9_spatial, "L9  Spatial", 8},
    {:l10_epistemic, "L10 Epistemic", 8},
    {:l11_existential, "L11 Existential", 8},
    {:l12_transcendent, "L12 Transcendent", 8}
  ]

  @doc """
  Render ASCII heatmap of modality activations aggregated by layer.

  ## Parameters

  - `state`: Modality activation map `%{modality_id => float}`
  - `opts`: Options
    - `:width` - Character width of bars (default: 10)
    - `:show_values` - Show numeric values (default: true)
    - `:threshold_high` - High activation threshold (default: 0.7)
    - `:threshold_low` - Low activation threshold (default: 0.3)

  ## Returns

  ASCII string with heatmap.

  ## Examples

      iex> state = %{visual: 0.9, auditory: 0.5, joy: 0.8}
      iex> heatmap = Heatmap.ascii(state, width: 5)
      iex> heatmap =~ "L1"
      true
  """
  @spec ascii(modality_state(), keyword()) :: String.t()
  def ascii(state, opts \\ []) do
    width = Keyword.get(opts, :width, 10)
    show_values = Keyword.get(opts, :show_values, true)
    threshold_high = Keyword.get(opts, :threshold_high, 0.7)
    threshold_low = Keyword.get(opts, :threshold_low, 0.3)

    # Calculate layer averages
    layer_stats = calculate_layer_stats(state)

    # Header
    header = """
    Modality Activation Heatmap (12 layers)
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    """

    # Render each layer
    rows =
      Enum.map(@layers, fn {layer_key, layer_name, _count} ->
        stats = Enum.find(layer_stats, fn s -> s.layer == layer_key end)
        avg = if stats, do: stats.avg_activation, else: 0.0

        bar = render_bar(avg, width, threshold_high, threshold_low)
        value_str = if show_values, do: "  #{:erlang.float_to_binary(avg, decimals: 2)}", else: ""

        "#{layer_name}  #{bar}#{value_str}"
      end)

    # Footer legend
    footer = """
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    Legend: █ = high (>#{threshold_high}), ░ = moderate (#{threshold_low}-#{threshold_high}), · = low (<#{threshold_low})
    """

    header <> Enum.join(rows, "\n") <> "\n" <> footer
  end

  @doc """
  Render SVG heatmap of modality activations.

  Generates publication-quality SVG with color gradient and labels.

  ## Parameters

  - `state`: Modality activation map
  - `opts`: Options
    - `:width` - SVG width in pixels (default: 800)
    - `:height` - SVG height in pixels (default: 600)
    - `:colormap` - Color scheme (`:grayscale`, `:viridis`, `:plasma`, `:inferno`, default: `:viridis`)
    - `:show_labels` - Show modality labels (default: true)
    - `:show_values` - Show numeric values (default: false)

  ## Returns

  SVG string.

  ## Examples

      iex> state = %{visual: 0.9, joy: 0.8}
      iex> svg = Heatmap.svg(state, width: 400, height: 300, colormap: :viridis)
      iex> svg =~ "<svg"
      true
  """
  @spec svg(modality_state(), keyword()) :: String.t()
  def svg(state, opts \\ []) do
    width = Keyword.get(opts, :width, 800)
    height = Keyword.get(opts, :height, 600)
    colormap = Keyword.get(opts, :colormap, :viridis)
    show_labels = Keyword.get(opts, :show_labels, true)
    show_values = Keyword.get(opts, :show_values, false)

    layer_stats = calculate_layer_stats(state)

    # Calculate dimensions
    layer_count = length(@layers)
    bar_height = (height - 100) / layer_count
    bar_width = width - 200

    # SVG header
    svg_header = """
    <svg width="#{width}" height="#{height}" xmlns="http://www.w3.org/2000/svg">
      <style>
        text { font-family: 'Courier New', monospace; font-size: 14px; }
        .layer-label { fill: #333; }
        .value-label { fill: #666; font-size: 12px; }
        .title { font-size: 18px; font-weight: bold; fill: #000; }
      </style>

      <!-- Title -->
      <text x="#{width / 2}" y="30" class="title" text-anchor="middle">
        Modality Activation Heatmap
      </text>
    """

    # Render bars for each layer
    bars =
      @layers
      |> Enum.with_index()
      |> Enum.map(fn {{layer_key, layer_name, _count}, index} ->
        stats = Enum.find(layer_stats, fn s -> s.layer == layer_key end)
        avg = if stats, do: stats.avg_activation, else: 0.0

        y = 60 + index * bar_height
        rect_width = avg * bar_width
        color = colormap_color(avg, colormap)

        label =
          if show_labels do
            """
            <text x="10" y="#{y + bar_height / 2 + 5}" class="layer-label">#{layer_name}</text>
            """
          else
            ""
          end

        value =
          if show_values do
            value_x = 160 + rect_width + 10
            value_str = :erlang.float_to_binary(avg, decimals: 2)

            """
            <text x="#{value_x}" y="#{y + bar_height / 2 + 5}" class="value-label">#{value_str}</text>
            """
          else
            ""
          end

        """
        <!-- #{layer_name} -->
        #{label}
        <rect x="160" y="#{y}" width="#{rect_width}" height="#{bar_height - 5}"
              fill="#{color}" stroke="#ccc" stroke-width="1">
          <title>#{layer_name}: #{:erlang.float_to_binary(avg, decimals: 3)}</title>
        </rect>
        #{value}
        """
      end)

    # SVG footer
    svg_footer = """
    </svg>
    """

    svg_header <> Enum.join(bars, "\n") <> svg_footer
  end

  # Calculate average activation per layer
  @spec calculate_layer_stats(modality_state()) :: [layer_stats()]
  defp calculate_layer_stats(state) do
    Enum.map(@layers, fn {layer_key, _layer_name, _count} ->
      # Filter modalities belonging to this layer
      # (In real implementation, would use modality metadata)
      # For now, approximate based on modality name prefix
      layer_prefix = layer_key |> to_string() |> String.replace("_", "")

      modalities =
        state
        |> Enum.filter(fn {mod_id, _val} ->
          mod_str = to_string(mod_id)
          String.contains?(mod_str, layer_prefix) or starts_with_layer?(mod_str, layer_key)
        end)
        |> Enum.map(fn {mod_id, _val} -> mod_id end)

      values =
        modalities
        |> Enum.map(fn mod_id -> Map.get(state, mod_id, 0.0) end)

      avg_activation =
        if length(values) > 0 do
          Enum.sum(values) / length(values)
        else
          0.0
        end

      %{
        layer: layer_key,
        avg_activation: avg_activation,
        modalities: modalities,
        count: length(modalities)
      }
    end)
  end

  # Check if modality name starts with layer prefix (heuristic)
  defp starts_with_layer?(modality_str, layer_key) do
    # Map layer keys to common modality prefixes
    layer_prefixes = %{
      l1_perceptual: ["visual", "auditory", "tactile", "olfactory", "gustatory"],
      l2_affective: ["joy", "sadness", "anger", "fear", "disgust", "surprise"],
      l3_cognitive: [
        "attention",
        "memory",
        "reasoning",
        "decision",
        "language",
        "problem_solving"
      ],
      l4_motor: ["motor", "action", "movement", "coordination"],
      l5_metacognitive: ["metacognitive", "self_awareness", "introspection"],
      l6_motivational: ["motivation", "drive", "goal", "reward"],
      l7_attentional: ["attention", "focus", "alertness", "vigilance"],
      l8_temporal: ["time", "temporal", "duration", "sequence"],
      l9_spatial: ["spatial", "navigation", "location"],
      l10_epistemic: ["knowledge", "certainty", "reasoning"],
      l11_existential: ["meaning", "purpose", "existential"],
      l12_transcendent: ["flow", "peak", "awe", "mystical", "spiritual"]
    }

    prefixes = Map.get(layer_prefixes, layer_key, [])
    Enum.any?(prefixes, fn prefix -> String.starts_with?(modality_str, prefix) end)
  end

  # Render ASCII bar with thresholds
  defp render_bar(value, width, threshold_high, threshold_low) do
    filled = round(value * width)

    0..(width - 1)
    |> Enum.map(fn pos ->
      cond do
        pos < filled and value >= threshold_high -> "█"
        pos < filled and value >= threshold_low -> "░"
        pos < filled -> "·"
        true -> " "
      end
    end)
    |> Enum.join()
  end

  # Map activation value to color based on colormap
  defp colormap_color(value, colormap) do
    case colormap do
      :grayscale ->
        intensity = round(value * 255)
        "##{hex2(intensity)}#{hex2(intensity)}#{hex2(intensity)}"

      :viridis ->
        viridis_palette(value)

      :plasma ->
        plasma_palette(value)

      :inferno ->
        inferno_palette(value)

      _ ->
        colormap_color(value, :viridis)
    end
  end

  # Viridis colormap (perceptually uniform, colorblind-friendly)
  defp viridis_palette(value) do
    cond do
      value < 0.2 -> "#440154"
      value < 0.4 -> "#31688e"
      value < 0.6 -> "#35b779"
      value < 0.8 -> "#fde724"
      true -> "#fde724"
    end
  end

  # Plasma colormap (vibrant, high contrast)
  defp plasma_palette(value) do
    cond do
      value < 0.2 -> "#0d0887"
      value < 0.4 -> "#7e03a8"
      value < 0.6 -> "#cc4778"
      value < 0.8 -> "#f89540"
      true -> "#f0f921"
    end
  end

  # Inferno colormap (dark to bright, high contrast)
  defp inferno_palette(value) do
    cond do
      value < 0.2 -> "#000004"
      value < 0.4 -> "#57106e"
      value < 0.6 -> "#bc3754"
      value < 0.8 -> "#f98e09"
      true -> "#fcffa4"
    end
  end

  # Convert integer to 2-digit hex
  defp hex2(n) when n < 16, do: "0#{Integer.to_string(n, 16)}"
  defp hex2(n), do: Integer.to_string(n, 16)
end
