defmodule Mix.Tasks.Dd.RuntimePipeline do
  @shortdoc "Run Decision Engine 10-stage runtime pipeline"

  @moduledoc """
  Run the Decision Engine 10-stage runtime pipeline from the CLI.

  Accepts raw multi-source input (text, structured data, OSINT findings) and
  exercises the full pipeline: normalization, signal analysis, source reliability,
  anomaly detection, actor profiling, scoring, uncertainty classification, and
  recommendation with reasoning trace.

  ## Usage

      mix dd.runtime_pipeline --example
      mix dd.runtime_pipeline --file inputs.txt --actors actors.txt
      mix dd.runtime_pipeline --input "Raw text 1" --input "Raw text 2" --actor "CEO|executive"

  ## Options

    * `--example` - Run with a built-in adversarial example scenario
    * `--file` - Path to file with one input per line
    * `--actors` - Path to file with one actor per line (format: `name|type`)
    * `--input` - Inline input text (can be repeated)
    * `--actor` - Inline actor (format: `"name|type"`, can be repeated)
    * `--subject-type` - Subject type: `company|person|deal|asset` (default: `company`)
    * `--json` - Output as JSON
    * `--verbose` - Show full pipeline output including reasoning trace

  ## Examples

      $ mix dd.runtime_pipeline --example
      $ mix dd.runtime_pipeline --example --json
      $ mix dd.runtime_pipeline --input "Company XYZ grew 20%" --actor "CEO Novak|executive"
  """

  use Mix.Task

  @example_inputs [
    "Company XYZ reported revenue of 50M EUR with strong growth trajectory.",
    "XYZ faces potential regulatory investigation for environmental violations.",
    "CEO Jan Novak praised for transparency and corporate governance.",
    "Sources confirm XYZ is definitely hiding critical debt obligations.",
    "Fine of 2M EUR imposed by Czech EPA for environmental violations.",
    "Court case pending over contract disputes with former suppliers."
  ]

  @example_actors [
    %{id: "a1", name: "Jan Novak", type: "executive"},
    %{id: "a2", name: "XYZ Holdings", type: "company"}
  ]

  @switches [
    example: :boolean,
    file: :string,
    actors: :string,
    input: :keep,
    actor: :keep,
    subject_type: :string,
    json: :boolean,
    verbose: :boolean
  ]

  @doc """
  Entry point for the Mix task.

  Parses CLI args, builds a pipeline input map, starts the application, runs
  `PrismaticDd.DecisionEngine.run_runtime_pipeline/1`, and prints the result
  (pretty text by default, JSON with `--json`).
  """
  @spec run([String.t()]) :: :ok
  def run(args) do
    {opts, _rest, _invalid} = OptionParser.parse(args, strict: @switches)

    Mix.Task.run("app.start")

    input = build_input(opts)

    case PrismaticDd.DecisionEngine.run_runtime_pipeline(input) do
      {:ok, output} ->
        if Keyword.get(opts, :json, false) do
          print_json(output)
        else
          print_pretty(output, Keyword.get(opts, :verbose, false))
        end

      {:error, {stage, reason}} ->
        Mix.shell().error("Pipeline failed at stage #{stage}: #{inspect(reason)}")
        exit({:shutdown, 1})

      {:error, reason} ->
        Mix.shell().error("Pipeline failed: #{inspect(reason)}")
        exit({:shutdown, 1})
    end

    :ok
  end

  # --- Input construction --------------------------------------------------

  @spec build_input(keyword()) :: map()
  defp build_input(opts) do
    cond do
      Keyword.get(opts, :example, false) ->
        build_example_input(opts)

      opts[:file] != nil ->
        build_file_input(opts)

      true ->
        build_inline_input(opts)
    end
  end

  defp build_example_input(opts) do
    subject_type = Keyword.get(opts, :subject_type, "company")

    %{
      raw_inputs: Enum.map(@example_inputs, fn text -> %{type: :text, content: text} end),
      actors: @example_actors,
      case_metadata: %{subject_type: subject_type, subject_id: "example_001"},
      options: []
    }
  end

  defp build_file_input(opts) do
    input_file = opts[:file]
    actor_file = opts[:actors]
    subject_type = Keyword.get(opts, :subject_type, "company")

    raw_inputs =
      input_file
      |> File.read!()
      |> String.split("\n", trim: true)
      |> Enum.map(fn line -> %{type: :text, content: line} end)

    actors =
      case actor_file do
        nil ->
          []

        path ->
          path
          |> File.read!()
          |> String.split("\n", trim: true)
          |> Enum.with_index()
          |> Enum.map(fn {line, idx} -> parse_actor_line(line, idx) end)
      end

    %{
      raw_inputs: raw_inputs,
      actors: actors,
      case_metadata: %{subject_type: subject_type, subject_id: "cli_file"},
      options: []
    }
  end

  defp build_inline_input(opts) do
    subject_type = Keyword.get(opts, :subject_type, "company")

    raw_inputs =
      opts
      |> Keyword.get_values(:input)
      |> Enum.map(fn text -> %{type: :text, content: text} end)

    actors =
      opts
      |> Keyword.get_values(:actor)
      |> Enum.with_index()
      |> Enum.map(fn {line, idx} -> parse_actor_line(line, idx) end)

    %{
      raw_inputs: raw_inputs,
      actors: actors,
      case_metadata: %{subject_type: subject_type, subject_id: "cli_inline"},
      options: []
    }
  end

  @spec parse_actor_line(String.t(), non_neg_integer()) :: map()
  defp parse_actor_line(line, idx) do
    case String.split(line, "|", parts: 2) do
      [name, type] -> %{id: "a#{idx + 1}", name: String.trim(name), type: String.trim(type)}
      [name] -> %{id: "a#{idx + 1}", name: String.trim(name), type: "unknown"}
    end
  end

  # --- Output --------------------------------------------------------------

  @spec print_json(map()) :: :ok
  defp print_json(output) do
    payload = %{
      decision: %{
        verdict: output.recommendation.verdict,
        risk_level: output.recommendation.risk_level,
        confidence: output.decision_confidence,
        overall_score: output.scorecard.overall_score
      },
      signal_analysis: sanitize(output.signal_analysis),
      source_assessment: sanitize(output.source_assessment),
      anomaly_result: sanitize(output.anomaly_result),
      actor_profiles: Enum.map(output.actor_profiles, &sanitize/1),
      scorecard: sanitize(output.scorecard),
      uncertainty: sanitize(output.uncertainty),
      uncertainty_classification: sanitize(output.uncertainty_classification),
      recommendation: sanitize(output.recommendation),
      risk_factors: Enum.map(output.risk_factors, &sanitize/1),
      reasoning_trace: Enum.map(output.reasoning_trace, &sanitize/1),
      telemetry: %{
        total_duration_us: output.telemetry.total_duration_us,
        stage_durations: output.telemetry.stage_durations
      }
    }

    IO.puts(Jason.encode!(payload, pretty: true))
    :ok
  end

  @spec print_pretty(map(), boolean()) :: :ok
  defp print_pretty(output, verbose) do
    rec = output.recommendation
    sc = output.scorecard
    sig = output.signal_analysis
    src = output.source_assessment

    IO.puts("")
    IO.puts("=== DECISION ENGINE RUNTIME PIPELINE ===")
    IO.puts("")
    IO.puts("VERDICT:             #{rec.verdict}")
    IO.puts("RISK LEVEL:          #{rec.risk_level}")

    IO.puts(
      "DECISION CONFIDENCE: #{format_float(output.decision_confidence, 4)} (#{format_percent(output.decision_confidence)})"
    )

    IO.puts("OVERALL SCORE:       #{sc.overall_score}/100")
    IO.puts("")
    IO.puts("--- Signal Analysis ---")
    IO.puts("  Signal Strength:      #{format_percent(get_field(sig, :signal_strength))}")
    IO.puts("  Noise Contamination:  #{format_percent(get_field(sig, :noise_contamination))}")
    IO.puts("  Narrative Coherence:  #{format_percent(get_field(sig, :narrative_coherence))}")
    IO.puts("  Manipulation Prob:    #{format_percent(get_field(sig, :manipulation_probability))}")
    IO.puts("")
    IO.puts("--- Source Assessment ---")
    IO.puts("  Overall Reliability:  #{format_percent(get_field(src, :overall_reliability))}")

    source_count =
      case get_field(src, :source_scores) do
        map when is_map(map) -> map_size(map)
        list when is_list(list) -> length(list)
        _ -> 0
      end

    IO.puts("  Sources:              #{source_count}")
    IO.puts("  Missing Regions:      #{format_list(get_field(src, :missing_regions) || [])}")
    IO.puts("  Anomaly Flags:        #{length(get_field(src, :anomaly_flags) || [])}")
    IO.puts("")
    IO.puts("--- Actor Profiles ---")
    Enum.each(output.actor_profiles, &print_actor_profile/1)
    IO.puts("")
    IO.puts("--- Risk Factors ---")
    Enum.each(output.risk_factors, &print_risk_factor/1)

    if verbose do
      IO.puts("")
      IO.puts("--- Reasoning Trace ---")

      output.reasoning_trace
      |> Enum.with_index(1)
      |> Enum.each(&print_trace_step/1)
    end

    IO.puts("")
    IO.puts("Total: #{output.telemetry.total_duration_us}µs")
    IO.puts("")
    :ok
  end

  @spec print_actor_profile(map()) :: :ok
  defp print_actor_profile(profile) do
    name = get_field(profile, :actor_name) || get_field(profile, :name) || "unknown"
    driver = get_field(profile, :dominant_driver) || get_field(profile, :driver) || "?"
    fear = get_field(profile, :fear_vector) || get_field(profile, :fear) || "?"
    compliance = get_field(profile, :compliance_probability) || 0.0
    volatility = get_field(profile, :volatility) || 0.0

    IO.puts(
      "  #{name}: driver=#{driver}, fear=#{fear}, compliance=#{format_percent(compliance)}, volatility=#{format_percent(volatility)}"
    )

    :ok
  end

  @spec print_risk_factor(map()) :: :ok
  defp print_risk_factor(rf) do
    weight = get_field(rf, :severity) || get_field(rf, :weight) || get_field(rf, :score) || 0.0
    kind = get_field(rf, :factor) || get_field(rf, :type) || get_field(rf, :name) || "risk"
    desc = get_field(rf, :description) || get_field(rf, :detail) || ""
    IO.puts("  [#{format_float(weight, 2)}] #{kind}: #{desc}")
    :ok
  end

  @spec print_trace_step({map(), pos_integer()}) :: :ok
  defp print_trace_step({step, idx}) do
    stage = get_field(step, :stage) || "stage_#{idx}"
    summary = get_field(step, :summary) || get_field(step, :description) || ""
    duration = get_field(step, :duration_us) || 0
    IO.puts("  #{idx}. #{stage}: #{summary} (#{duration}µs)")
    :ok
  end

  # --- Helpers -------------------------------------------------------------

  @spec get_field(map() | nil, atom()) :: term()
  defp get_field(nil, _key), do: nil

  defp get_field(map, key) when is_map(map) do
    Map.get(map, key) || Map.get(map, Atom.to_string(key))
  end

  defp get_field(_, _), do: nil

  @spec format_float(number() | nil, non_neg_integer()) :: String.t()
  defp format_float(nil, _precision), do: "n/a"

  defp format_float(value, precision) when is_number(value) do
    :erlang.float_to_binary(value / 1, decimals: precision)
  end

  defp format_float(_, _), do: "n/a"

  @spec format_percent(number() | nil) :: String.t()
  defp format_percent(nil), do: "n/a"

  defp format_percent(value) when is_number(value) do
    "#{:erlang.float_to_binary(value * 100 / 1, decimals: 1)}%"
  end

  defp format_percent(_), do: "n/a"

  @spec format_list(list()) :: String.t()
  defp format_list([]), do: "(none)"
  defp format_list(list), do: Enum.map_join(list, ", ", &to_string/1)

  @spec sanitize(term()) :: term()
  defp sanitize(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp sanitize(%Date{} = d), do: Date.to_iso8601(d)

  defp sanitize(%_{} = struct) do
    struct
    |> Map.from_struct()
    |> Map.new(fn {k, v} -> {k, sanitize(v)} end)
  end

  defp sanitize(value) when is_map(value) do
    Enum.map(value, fn {k, v} -> {k, sanitize(v)} end) |> Map.new()
  end

  defp sanitize(value) when is_list(value), do: Enum.map(value, &sanitize/1)
  defp sanitize(tuple) when is_tuple(tuple), do: tuple |> Tuple.to_list() |> Enum.map(&sanitize/1)

  defp sanitize(value) when is_atom(value) and value not in [nil, true, false], do: Atom.to_string(value)

  defp sanitize(value), do: value
end
