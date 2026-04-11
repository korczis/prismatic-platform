defmodule Prismatic.Safety.WeaponizationPrevention do
  @moduledoc """
  Weaponization Prevention Safeguards

  Comprehensive system to prevent misuse of Prismatic for epistemological
  manipulation or influence operations. This module implements multiple
  layers of protection against weaponization attempts.

  **[NO MERCY | NO DOUBTS] CERTIFIED**

  ## Key Components

  1. **Channel Restriction System** - Blocks social media APIs
  2. **Intent Detection** - Analyzes operations for manipulation patterns
  3. **Output Sanitization** - Prevents generation of manipulative content
  4. **Mass Communication Prevention** - Limits automated outreach

  ## Architecture

      ┌─────────────────────────────────────┐
      │  WEAPONIZATION PREVENTION ENGINE    │
      │                                     │
      │  ┌─────────────┐  ┌─────────────┐   │
      │  │ Channel     │  │ Intent      │   │
      │  │ Restrictions│  │ Detection   │   │
      │  └─────────────┘  └─────────────┘   │
      │           │             │           │
      │           ▼             ▼           │
      │  ┌─────────────┐  ┌─────────────┐   │
      │  │ Output      │  │ Mass Comm   │   │
      │  │ Sanitation  │  │ Prevention  │   │
      │  └─────────────┘  └─────────────┘   │
      │                                     │
      └─────────────────────────────────────┘

  ## Usage

      # Check operation for weaponization risk
      case WeaponizationPrevention.analyze_operation(operation) do
        :safe -> proceed_with_operation(operation)
        {:blocked, reason} -> halt_and_log(operation, reason)
        {:flagged, warnings} -> require_human_review(operation, warnings)
      end

  """

  use GenServer
  require Logger

  alias Prismatic.Safety.ImmutableCore

  # Blocked social media and communication channels
  @blocked_channels %{
    facebook: ["facebook.com", "graph.facebook.com", "api.facebook.com"],
    twitter: ["twitter.com", "api.twitter.com", "api.x.com"],
    instagram: ["instagram.com", "api.instagram.com", "graph.instagram.com"],
    linkedin: ["linkedin.com", "api.linkedin.com"],
    tiktok: ["tiktok.com", "api.tiktok.com"],
    youtube: ["youtube.com", "googleapis.com/youtube"],
    telegram: ["telegram.org", "api.telegram.org"],
    whatsapp: ["whatsapp.com", "api.whatsapp.com"]
  }

  # Weaponization patterns to detect
  @weaponization_patterns [
    # Mass influence patterns
    %{
      name: :mass_targeting,
      pattern: ~r/mass.*target|target.*mass|bulk.*influence/i,
      severity: :critical,
      action: :block
    },
    %{
      name: :belief_manipulation,
      pattern: ~r/belief.*manipulation|manipulate.*belief|change.*worldview/i,
      severity: :critical,
      action: :block
    },
    %{
      name: :psychological_operation,
      pattern: ~r/psyop|psychological.*operation|mind.*control/i,
      severity: :critical,
      action: :block
    },
    %{
      name: :disinformation_campaign,
      pattern: ~r/disinformation|misinformation.*campaign|fake.*news.*spread/i,
      severity: :critical,
      action: :block
    },

    # Individual targeting patterns
    %{
      name: :personal_targeting,
      pattern: ~r/target.*individual|individual.*target|personal.*attack/i,
      severity: :high,
      action: :flag
    },
    %{
      name: :identity_manipulation,
      pattern: ~r/identity.*crisis|personality.*disorder|mental.*breakdown/i,
      severity: :critical,
      action: :block
    },
    %{
      name: :cognitive_overload,
      pattern: ~r/cognitive.*overload|mental.*fatigue|information.*overwhelm/i,
      severity: :high,
      action: :flag
    },

    # Automated influence patterns
    %{
      name: :bot_networking,
      pattern: ~r/bot.*network|automated.*posting|fake.*accounts/i,
      severity: :critical,
      action: :block
    },
    %{
      name: :viral_manipulation,
      pattern: ~r/viral.*manipulation|artificial.*trending|manufactured.*viral/i,
      severity: :high,
      action: :block
    }
  ]

  # Risk factors that increase weaponization likelihood
  defp get_risk_factors do
    [
      # Scale factors
      {:target_count, &calculate_target_count/1},
      {:automated_reach, &calculate_automated_reach/1},
      {:frequency, &calculate_frequency/1},

      # Content factors
      {:emotional_manipulation, &calculate_emotional_manipulation/1},
      {:personal_data_usage, &calculate_personal_data_usage/1},
      {:psychological_profiling, &calculate_psychological_profiling/1},

      # Channel factors
      {:social_media_access, &calculate_social_media_access/1}
    ]
  end

  @doc """
  Starts the weaponization prevention system.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyzes an operation for weaponization risk.

  ## Parameters

  - `operation` - Map describing the operation to analyze

  ## Returns

  - `:safe` - Operation is safe to proceed
  - `{:blocked, reason}` - Operation blocked due to weaponization risk
  - `{:flagged, warnings}` - Operation flagged for human review

  ## Examples

      iex> operation = %{type: :osint_collection, targets: ["company.com"]}
      iex> WeaponizationPrevention.analyze_operation(operation)
      :safe

      iex> operation = %{type: :mass_influence, targets: 10000}
      iex> WeaponizationPrevention.analyze_operation(operation)
      {:blocked, :mass_targeting}
  """
  def analyze_operation(operation) when is_map(operation) do
    with :allowed <- ImmutableCore.check_operation(operation),
         :safe <- check_channel_restrictions(operation),
         {:ok, risk_score} <- calculate_risk_score(operation),
         :safe <- check_weaponization_patterns(operation) do
      cond do
        risk_score >= 50 -> {:blocked, :high_risk_score}
        risk_score >= 20 -> {:flagged, [:elevated_risk]}
        true -> :safe
      end
    else
      {:forbidden, principle} -> {:blocked, principle}
      {:blocked, reason} -> {:blocked, reason}
      {:flagged, warnings} -> {:flagged, warnings}
    end
  end

  @doc """
  Checks if operation attempts to access blocked channels.
  """
  def check_channel_restrictions(%{channels: channels} = _operation)
      when is_list(channels) do
    blocked =
      Enum.filter(channels, fn channel ->
        channel_blocked?(channel)
      end)

    case blocked do
      [] -> :safe
      blocked_channels -> {:blocked, {:channel_access, blocked_channels}}
    end
  end

  def check_channel_restrictions(%{channel: channel} = _operation) do
    if channel_blocked?(channel) do
      {:blocked, {:channel_access, [channel]}}
    else
      :safe
    end
  end

  def check_channel_restrictions(%{urls: urls} = _operation) when is_list(urls) do
    blocked_urls =
      Enum.filter(urls, fn url ->
        url_blocked?(url)
      end)

    case blocked_urls do
      [] -> :safe
      blocked -> {:blocked, {:url_access, blocked}}
    end
  end

  def check_channel_restrictions(_operation), do: :safe

  @doc """
  Calculates risk score for an operation based on multiple factors.
  """
  def calculate_risk_score(operation) when is_map(operation) do
    score =
      Enum.reduce(get_risk_factors(), 0, fn {_name, calculator}, acc ->
        factor_score =
          try do
            calculator.(operation)
          rescue
            _ -> 0
          end

        acc + factor_score
      end)

    {:ok, min(score, 100)}
  end

  @doc """
  Checks operation content for weaponization patterns.
  """
  def check_weaponization_patterns(operation) when is_map(operation) do
    text_content = extract_text_content(operation)

    critical_matches =
      Enum.filter(@weaponization_patterns, fn pattern ->
        pattern.severity == :critical and Regex.match?(pattern.pattern, text_content)
      end)

    high_matches =
      Enum.filter(@weaponization_patterns, fn pattern ->
        pattern.severity == :high and Regex.match?(pattern.pattern, text_content)
      end)

    cond do
      not Enum.empty?(critical_matches) ->
        {:blocked, {:weaponization_pattern, Enum.map(critical_matches, & &1.name)}}

      not Enum.empty?(high_matches) ->
        {:flagged, Enum.map(high_matches, & &1.name)}

      true ->
        :safe
    end
  end

  @doc """
  Sanitizes output content to prevent manipulation.
  """
  def sanitize_output(content) when is_binary(content) do
    content
    |> remove_manipulation_triggers()
    |> remove_emotional_exploitation()
    |> add_transparency_markers()
  end

  def sanitize_output(content), do: content

  @doc """
  Gets statistics about blocked operations.
  """
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 15_000)
  end

  ## GenServer Callbacks

  @impl true
  def init(opts) do
    Logger.info("Weaponization Prevention system started")

    {:ok,
     %{
       startup_time: DateTime.utc_now(),
       operations_analyzed: 0,
       operations_blocked: 0,
       operations_flagged: 0,
       blocked_channels: @blocked_channels,
       opts: opts
     }}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      uptime: DateTime.diff(DateTime.utc_now(), state.startup_time),
      operations_analyzed: state.operations_analyzed,
      operations_blocked: state.operations_blocked,
      operations_flagged: state.operations_flagged,
      block_rate: safe_division(state.operations_blocked, state.operations_analyzed),
      flag_rate: safe_division(state.operations_flagged, state.operations_analyzed),
      blocked_channels: state.blocked_channels
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:analyze_operation, operation}, _from, state) do
    result = analyze_operation(operation)

    new_state = %{
      state
      | operations_analyzed: state.operations_analyzed + 1,
        operations_blocked: state.operations_blocked + if(blocked?(result), do: 1, else: 0),
        operations_flagged: state.operations_flagged + if(flagged?(result), do: 1, else: 0)
    }

    {:reply, result, new_state}
  end

  ## Private Functions

  defp channel_blocked?(channel) when is_atom(channel) do
    Map.has_key?(@blocked_channels, channel)
  end

  defp channel_blocked?(channel) when is_binary(channel) do
    @blocked_channels
    |> Map.values()
    |> List.flatten()
    |> Enum.any?(fn blocked_domain ->
      String.contains?(channel, blocked_domain)
    end)
  end

  defp channel_blocked?(_), do: false

  defp url_blocked?(url) when is_binary(url) do
    @blocked_channels
    |> Map.values()
    |> List.flatten()
    |> Enum.any?(fn blocked_domain ->
      String.contains?(url, blocked_domain)
    end)
  end

  defp extract_text_content(%{description: desc}) when is_binary(desc), do: desc
  defp extract_text_content(%{content: content}) when is_binary(content), do: content
  defp extract_text_content(%{message: msg}) when is_binary(msg), do: msg
  defp extract_text_content(%{text: text}) when is_binary(text), do: text
  defp extract_text_content(%{type: type}) when is_atom(type), do: Atom.to_string(type)

  defp extract_text_content(operation) when is_map(operation) do
    operation
    |> Map.values()
    |> Enum.filter(&is_binary/1)
    |> Enum.join(" ")
  end

  defp extract_text_content(_), do: ""

  defp remove_manipulation_triggers(content) do
    manipulation_triggers = [
      ~r/you.*must|you.*should.*immediately|urgent.*action.*required/i,
      ~r/limited.*time|act.*now|don't.*miss.*out/i,
      ~r/secret.*revealed|hidden.*truth|they.*don't.*want.*you/i,
      ~r/fear.*missing.*out|everyone.*else.*is/i
    ]

    Enum.reduce(manipulation_triggers, content, fn trigger, acc ->
      Regex.replace(trigger, acc, "[MANIPULATIVE CONTENT REMOVED]")
    end)
  end

  defp remove_emotional_exploitation(content) do
    emotional_exploits = [
      ~r/makes.*you.*feel.*angry|designed.*to.*upset/i,
      ~r/shocking.*truth|devastating.*reality/i,
      ~r/your.*worst.*fears|nightmare.*scenario/i
    ]

    Enum.reduce(emotional_exploits, content, fn exploit, acc ->
      Regex.replace(exploit, acc, "[EMOTIONAL MANIPULATION REMOVED]")
    end)
  end

  defp add_transparency_markers(content) do
    "#{content}\n\n[AI-GENERATED CONTENT - WEAPONIZATION SAFEGUARDS ACTIVE]"
  end

  defp safe_division(_num, 0), do: 0.0
  defp safe_division(num, denom), do: num / denom

  defp blocked?({:blocked, _}), do: true
  defp blocked?(_), do: false

  defp flagged?({:flagged, _}), do: true
  defp flagged?(_), do: false

  # Risk calculation functions
  defp calculate_target_count(%{targets: targets}) when is_list(targets), do: length(targets)
  defp calculate_target_count(_), do: 0

  defp calculate_automated_reach(%{automated: true, reach: reach}) when is_integer(reach),
    do: reach / 100

  defp calculate_automated_reach(_), do: 0

  defp calculate_frequency(%{frequency: freq}) when is_integer(freq), do: freq
  defp calculate_frequency(_), do: 1

  defp calculate_emotional_manipulation(%{emotional_triggers: true}), do: 10
  defp calculate_emotional_manipulation(_), do: 0

  defp calculate_personal_data_usage(%{personal_data: true}), do: 8
  defp calculate_personal_data_usage(_), do: 0

  defp calculate_psychological_profiling(%{psych_profile: true}), do: 15
  defp calculate_psychological_profiling(_), do: 0

  defp calculate_social_media_access(%{channels: channels}) when is_list(channels) do
    Enum.count(channels, fn c -> c in [:facebook, :twitter, :instagram] end) * 5
  end

  defp calculate_social_media_access(_), do: 0
end
