# REAL:SIMULATION_OK - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticTracking.Fingerprint.Behavioral do
  @moduledoc """
  Behavioral fingerprinting implementation.

  Behavioral fingerprinting analyzes user interaction patterns to create
  unique identifiers based on how users interact with the browser.
  This includes mouse movements, typing patterns, scroll behavior,
  and other interaction characteristics.

  ## Collected Data

  - Mouse movement patterns and velocity
  - Typing rhythm and cadence
  - Scroll behavior patterns
  - Touch gesture patterns (mobile)
  - Click patterns and timing

  ## Privacy Implications

  Behavioral fingerprinting is powerful because:
  - Patterns are subconscious and hard to fake
  - They persist across sessions
  - They're unique like a signature
  - They work even with other mitigations
  """

  require Logger

  @type session_id :: binary()
  @type behavioral_data :: %{
          mouse_patterns: [map()],
          typing_patterns: map(),
          scroll_patterns: map(),
          interaction_score: float(),
          behavioral_hash: String.t(),
          entropy_bits: float()
        }

  @doc """
  Collect behavioral fingerprint data.

  Note: In a real implementation, this would require JavaScript
  to track user interactions over time. This simulation provides
  the structure and interface for behavioral analysis.

  ## Examples

      iex> {:ok, behavioral_data} = Behavioral.collect("session_123", %{user_agent: "Mozilla..."})
      iex> Map.has_key?(behavioral_data, :mouse_patterns)
      true

  ## Returns

  - `{:ok, behavioral_data()}` - Behavioral fingerprint data
  - `{:error, reason}` - Collection error
  """
  @spec collect(session_id(), map()) :: {:ok, behavioral_data()} | {:error, term()}
  def collect(session_id, browser_data) when is_binary(session_id) and is_map(browser_data) do
    Logger.debug("[Behavioral] Starting behavioral fingerprint collection for session: #{session_id}")

    try do
      # Simulate behavioral fingerprint
      # In production, this would be populated by JavaScript event tracking
      behavioral_data = simulate_behavioral_fingerprint(browser_data)

      Logger.debug("[Behavioral] Behavioral fingerprint collected for session: #{session_id}")
      {:ok, behavioral_data}
    rescue
      e in [RuntimeError, ArgumentError] ->
        Logger.error("[Behavioral] Behavioral collection failed: #{inspect(e)}")
        {:error, :behavioral_collection_failed}
    end
  end

  # Handle invalid inputs gracefully
  def collect(_session_id, _browser_data), do: {:error, :invalid_input}

  @doc """
  Analyze mouse movement patterns.

  Extracts velocity, acceleration, and path characteristics
  from mouse movement data.

  ## Examples

      iex> movements = [%{x: 0, y: 0, t: 0}, %{x: 100, y: 50, t: 100}]
      iex> analysis = Behavioral.analyze_mouse_patterns(movements)
      iex> Map.has_key?(analysis, :average_velocity)
      true

  """
  @spec analyze_mouse_patterns([map()]) :: map()
  def analyze_mouse_patterns([]), do: %{average_velocity: 0, path_curvature: 0, pause_count: 0}
  def analyze_mouse_patterns(movements) when length(movements) < 2 do
    %{average_velocity: 0, path_curvature: 0, pause_count: 0}
  end
  def analyze_mouse_patterns(movements) do
    velocities = calculate_velocities(movements)

    %{
      average_velocity: safe_average(velocities),
      max_velocity: safe_max(velocities),
      path_curvature: calculate_curvature(movements),
      pause_count: count_pauses(movements),
      direction_changes: count_direction_changes(movements)
    }
  end

  @doc """
  Analyze typing rhythm patterns.

  Extracts keystroke timing characteristics from typing data.

  ## Examples

      iex> keystrokes = [%{key: "h", t: 0}, %{key: "i", t: 100}]
      iex> analysis = Behavioral.analyze_typing_patterns(keystrokes)
      iex> Map.has_key?(analysis, :average_interval)
      true

  """
  @spec analyze_typing_patterns([map()]) :: map()
  def analyze_typing_patterns([]), do: %{average_interval: 0, rhythm_variance: 0}
  def analyze_typing_patterns(keystrokes) when length(keystrokes) < 2 do
    %{average_interval: 0, rhythm_variance: 0}
  end
  def analyze_typing_patterns(keystrokes) do
    intervals = calculate_keystroke_intervals(keystrokes)

    %{
      average_interval: safe_average(intervals),
      min_interval: safe_min(intervals),
      max_interval: safe_max(intervals),
      rhythm_variance: calculate_variance(intervals),
      typing_speed_wpm: calculate_wpm(intervals)
    }
  end

  @doc """
  Detect behavioral spoofing attempts.

  Checks for signs of automated or spoofed behavior.

  ## Examples

      iex> Behavioral.detect_spoofing(%{mouse_patterns: [%{velocity: 0}]})
      false

  """
  @spec detect_spoofing(map()) :: boolean()
  def detect_spoofing(behavioral_data) do
    typing_patterns = Map.get(behavioral_data, :typing_patterns, %{})
    mouse_patterns = Map.get(behavioral_data, :mouse_patterns)
    rhythm_variance = Map.get(typing_patterns, :rhythm_variance)
    typing_speed_wpm = Map.get(typing_patterns, :typing_speed_wpm)

    cond do
      # Perfect timing intervals suggest automation
      rhythm_variance == 0 and
        is_list(mouse_patterns) and
        length(mouse_patterns) > 5 -> true

      # Impossibly fast typing
      is_number(typing_speed_wpm) and typing_speed_wpm > 300 -> true

      # Impossibly high mouse velocity
      is_list(mouse_patterns) and
        Enum.any?(mouse_patterns, fn p ->
          velocity = Map.get(p, :velocity)
          is_number(velocity) and velocity > 10_000
        end) -> true

      true -> false
    end
  end

  ## Private Functions

  @spec simulate_behavioral_fingerprint(map()) :: behavioral_data()
  defp simulate_behavioral_fingerprint(browser_data) do # REAL:DEMO_OK - demo/simulation data generator
    user_agent = Map.get(browser_data, :user_agent, "")
    device_type = detect_device_type(user_agent)

    mouse_patterns = simulate_mouse_patterns(device_type)
    typing_patterns = simulate_typing_patterns()
    scroll_patterns = simulate_scroll_patterns(device_type)

    behavioral_string = "#{inspect(mouse_patterns)}|#{inspect(typing_patterns)}"
    behavioral_hash = :crypto.hash(:sha256, behavioral_string) |> Base.encode16(case: :lower) |> String.slice(0, 16)

    %{
      mouse_patterns: mouse_patterns,
      typing_patterns: typing_patterns,
      scroll_patterns: scroll_patterns,
      interaction_score: calculate_interaction_score(mouse_patterns, typing_patterns),
      behavioral_hash: behavioral_hash,
      entropy_bits: calculate_entropy(mouse_patterns, typing_patterns)
    }
  end

  @spec detect_device_type(String.t()) :: atom()
  defp detect_device_type(user_agent) do
    ua_lower = String.downcase(user_agent)

    cond do
      String.contains?(ua_lower, ["mobile", "android", "iphone"]) -> :mobile
      String.contains?(ua_lower, ["ipad", "tablet"]) -> :tablet
      true -> :desktop
    end
  end

  @spec simulate_mouse_patterns(atom()) :: [map()]
  defp simulate_mouse_patterns(:mobile), do: []  # Touch devices don't have traditional mouse # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_mouse_patterns(:tablet), do: [] # REAL:DEMO_OK - demo/simulation data generator
  defp simulate_mouse_patterns(:desktop) do # REAL:DEMO_OK - demo/simulation data generator
    # Simulate typical mouse movement characteristics
    [
      %{type: :move, velocity: 450 + :rand.uniform(200), acceleration: 1.2},
      %{type: :move, velocity: 380 + :rand.uniform(150), acceleration: 0.9},
      %{type: :pause, duration: 200 + :rand.uniform(300)},
      %{type: :move, velocity: 520 + :rand.uniform(180), acceleration: 1.5},
      %{type: :click, delay: 50 + :rand.uniform(100)}
    ]
  end

  @spec simulate_typing_patterns() :: map()
  defp simulate_typing_patterns do # REAL:DEMO_OK - demo/simulation data generator
    base_interval = 80 + :rand.uniform(60)  # 80-140ms between keystrokes

    %{
      average_interval: base_interval,
      min_interval: base_interval - 30,
      max_interval: base_interval + 100,
      rhythm_variance: 15.0 + :rand.uniform() * 20,
      typing_speed_wpm: round(60_000 / (base_interval * 5))  # Assuming 5 chars per word
    }
  end

  @spec simulate_scroll_patterns(atom()) :: map()
  defp simulate_scroll_patterns(device_type) do # REAL:DEMO_OK - demo/simulation data generator
    case device_type do
      :desktop ->
        %{
          type: :wheel,
          average_delta: 100 + :rand.uniform(50),
          scroll_speed: :medium,
          momentum: false
        }

      :mobile ->
        %{
          type: :touch,
          average_delta: 200 + :rand.uniform(100),
          scroll_speed: :fast,
          momentum: true
        }

      :tablet ->
        %{
          type: :touch,
          average_delta: 150 + :rand.uniform(75),
          scroll_speed: :medium,
          momentum: true
        }
    end
  end

  @spec calculate_velocities([map()]) :: [float()]
  defp calculate_velocities(movements) do
    movements
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [p1, p2] ->
      dx = Map.get(p2, :x, 0) - Map.get(p1, :x, 0)
      dy = Map.get(p2, :y, 0) - Map.get(p1, :y, 0)
      dt = Map.get(p2, :t, 1) - Map.get(p1, :t, 0)
      dt = if dt == 0, do: 1, else: dt

      :math.sqrt(dx * dx + dy * dy) / dt
    end)
  end

  @spec calculate_curvature([map()]) :: float()
  defp calculate_curvature(movements) when length(movements) < 3, do: 0.0
  defp calculate_curvature(movements) do
    # Simplified curvature calculation
    movements
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.map(fn [p1, p2, p3] ->
      # Angle at middle point
      v1 = {Map.get(p2, :x, 0) - Map.get(p1, :x, 0), Map.get(p2, :y, 0) - Map.get(p1, :y, 0)}
      v2 = {Map.get(p3, :x, 0) - Map.get(p2, :x, 0), Map.get(p3, :y, 0) - Map.get(p2, :y, 0)}

      dot = elem(v1, 0) * elem(v2, 0) + elem(v1, 1) * elem(v2, 1)
      mag1 = :math.sqrt(elem(v1, 0) * elem(v1, 0) + elem(v1, 1) * elem(v1, 1))
      mag2 = :math.sqrt(elem(v2, 0) * elem(v2, 0) + elem(v2, 1) * elem(v2, 1))

      if mag1 * mag2 > 0 do
        cos_angle = dot / (mag1 * mag2)
        :math.acos(min(1.0, max(-1.0, cos_angle)))
      else
        0.0
      end
    end)
    |> safe_average()
  end

  @spec count_pauses([map()]) :: integer()
  defp count_pauses(movements) do
    movements
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.count(fn [p1, p2] ->
      dt = Map.get(p2, :t, 0) - Map.get(p1, :t, 0)
      dt > 100  # Pause threshold: 100ms
    end)
  end

  @spec count_direction_changes([map()]) :: integer()
  defp count_direction_changes(movements) when length(movements) < 3, do: 0
  defp count_direction_changes(movements) do
    movements
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.count(fn [p1, p2, p3] ->
      dx1 = Map.get(p2, :x, 0) - Map.get(p1, :x, 0)
      dx2 = Map.get(p3, :x, 0) - Map.get(p2, :x, 0)
      dy1 = Map.get(p2, :y, 0) - Map.get(p1, :y, 0)
      dy2 = Map.get(p3, :y, 0) - Map.get(p2, :y, 0)

      # Direction change if sign changes
      (dx1 * dx2 < 0) or (dy1 * dy2 < 0)
    end)
  end

  @spec calculate_keystroke_intervals([map()]) :: [integer()]
  defp calculate_keystroke_intervals(keystrokes) do
    keystrokes
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [k1, k2] ->
      Map.get(k2, :t, 0) - Map.get(k1, :t, 0)
    end)
  end

  @spec calculate_variance([number()]) :: float()
  defp calculate_variance([]), do: 0.0
  defp calculate_variance(values) do
    avg = safe_average(values)
    sum_sq_diff = Enum.reduce(values, 0, fn v, acc -> acc + (v - avg) * (v - avg) end)
    sum_sq_diff / length(values)
  end

  @spec calculate_wpm([integer()]) :: integer()
  defp calculate_wpm([]), do: 0
  defp calculate_wpm(intervals) do
    avg_interval = safe_average(intervals)
    if avg_interval > 0 do
      round(60_000 / (avg_interval * 5))  # 5 chars per word average
    else
      0
    end
  end

  @spec calculate_interaction_score([map()], map()) :: float()
  defp calculate_interaction_score(mouse_patterns, typing_patterns) do
    mouse_score = length(mouse_patterns) * 0.1
    typing_speed_wpm = Map.get(typing_patterns, :typing_speed_wpm)
    typing_score = if typing_speed_wpm && typing_speed_wpm > 0, do: 0.5, else: 0.0

    min(mouse_score + typing_score, 1.0)
  end

  @spec calculate_entropy([map()], map()) :: float()
  defp calculate_entropy(mouse_patterns, typing_patterns) do
    # Mouse patterns provide moderate entropy
    mouse_entropy = min(length(mouse_patterns) * 0.3, 2.0)

    # Typing rhythm provides additional entropy
    rhythm_variance = Map.get(typing_patterns, :rhythm_variance)
    typing_entropy = if rhythm_variance && rhythm_variance > 0, do: 1.0, else: 0.0

    mouse_entropy + typing_entropy
  end

  @spec safe_average([number()]) :: float()
  defp safe_average([]), do: 0.0
  defp safe_average(values) do
    Enum.sum(values) / length(values)
  end

  @spec safe_max([number()]) :: number()
  defp safe_max([]), do: 0
  defp safe_max(values), do: Enum.max(values)

  @spec safe_min([number()]) :: number()
  defp safe_min([]), do: 0
  defp safe_min(values), do: Enum.min(values)
end
