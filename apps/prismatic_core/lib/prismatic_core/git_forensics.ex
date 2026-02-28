defmodule PrismaticCore.GitForensics do
  @moduledoc """
  Git Forensics Engine - Cynical Codebase Intelligence.

  Transforms raw git history into brutal, honest reports about what actually
  happened in a repository. No PR marketing. No managerial newspeak.
  Just truth that makes authors either nod or get angry.

  ## Philosophy

  > "Člověk dlouho věří, že svět funguje na základě dobrých úmyslů.
  > Pak začne stavět systémy. A zjistí, že realita má jednu nepříjemnou
  > vlastnost: nereaguje na omluvy."

  This module embodies the NO MERCY, NO DOUBTS doctrine applied to
  git history analysis. It distinguishes:
  - Signal from noise
  - Progress from activity
  - Discipline from chaos
  - Reality-driven changes from mental exercises

  ## Pipeline

  ```
  Raw Git History
       ↓
  Commit Extraction (with diff context)
       ↓
  Thematic Clustering (infrastructure, domain, experiments, cleanup)
       ↓
  Motivation Inference (reality vs mental exercise)
       ↓
  Quality Signal Detection (discipline, fatigue, chaos)
       ↓
  Cynical Report Generation
  ```

  ## Usage

      # Full forensic report
      {:ok, report} = GitForensics.generate_report(days: 14)

      # Extract raw commits
      {:ok, commits} = GitForensics.extract_commits(days: 14)

      # Cluster commits thematically
      {:ok, clusters} = GitForensics.cluster_commits(commits)

      # Detect quality signals
      {:ok, signals} = GitForensics.detect_quality_signals(commits)

      # Generate final verdict
      verdict = GitForensics.generate_verdict(commits, clusters, signals)
  """

  require Logger

  # ===========================================================================
  # Types
  # ===========================================================================

  @type commit :: %{
          hash: String.t(),
          short_hash: String.t(),
          subject: String.t(),
          body: String.t(),
          author: String.t(),
          date: Date.t(),
          files_changed: integer(),
          insertions: integer(),
          deletions: integer(),
          scope: String.t() | nil,
          type: atom(),
          diff_summary: String.t()
        }

  @type cluster :: %{
          name: atom(),
          label: String.t(),
          commits: [commit()],
          weight: float(),
          description: String.t()
        }

  @type quality_signal :: %{
          type: atom(),
          level: :discipline | :fatigue | :chaos | :pressure,
          evidence: [String.t()],
          description: String.t()
        }

  @type report :: %{
          period_days: integer(),
          total_commits: integer(),
          date_range: {Date.t(), Date.t()},
          high_level_overview: String.t(),
          thematic_clusters: [cluster()],
          implicit_motivations: String.t(),
          quality_signals: [quality_signal()],
          final_verdict: String.t(),
          metadata: map()
        }

  # ===========================================================================
  # Cluster Definitions
  # ===========================================================================

  @cluster_patterns %{
    infrastructure: %{
      label: "Infrastruktura / Stabilita",
      patterns: ~w(ci cd deploy config docker fly.io ollama mcp webhook environment staging production),
      commit_types: [:chore, :ci, :build]
    },
    domain_logic: %{
      label: "Doménová logika",
      patterns: ~w(feat feature implement add new engine analysis decision jwt billing payment counterfactual stratified),
      commit_types: [:feat]
    },
    experiments: %{
      label: "Experimenty / Slepé uličky",
      patterns: ~w(temp try attempt experiment test wip draft),
      commit_types: [:test, :perf]
    },
    cleanup: %{
      label: "Úklid vs. Skutečný posun",
      patterns: ~w(fix refactor cleanup remove delete credo lint warning compilation),
      commit_types: [:fix, :refactor, :style]
    },
    documentation: %{
      label: "Dokumentace",
      patterns: ~w(doc docs readme session context report),
      commit_types: [:docs]
    },
    quality: %{
      label: "Kvalita / Bezpečnost",
      patterns: ~w(quality gate security validation safety dialyzer typespec test coverage),
      commit_types: [:test]
    },
    mycelial: %{
      label: "Myceliální síť / Meta-evoluce",
      patterns: ~w(mycelial mycelialize propagate evolve evolution genetic generation agent aiad),
      commit_types: [:feat]
    }
  }

  @quality_indicators %{
    discipline: [
      # Positive signals
      {:pattern, ~r/\bfix\(.+\):/, "Scoped fixes indicate targeted problem solving"},
      {:pattern, ~r/\bfeat\(.+\):/, "Scoped features indicate organized development"},
      {:pattern, ~r/\btest\(.+\):/, "Test commits show quality consciousness"},
      {:pattern, ~r/PRODUCTION|production-ready/, "Production readiness focus"},
      {:stat, :low_churn, "Low file churn indicates stability"}
    ],
    fatigue: [
      # Negative signals
      {:pattern, ~r/WIP|wip|TODO|FIXME/, "Work in progress left in commits"},
      {:pattern, ~r/temp|temporary|hack/, "Temporary solutions not cleaned up"},
      {:pattern, ~r/oops|forgot|missed/, "Forgotten items indicate rushing"},
      {:stat, :high_frequency, "Too many commits in short time"}
    ],
    chaos: [
      # Warning signals
      {:pattern, ~r/revert|Revert/, "Reverts indicate instability"},
      {:pattern, ~r/hotfix|HOTFIX|CRITICAL/, "Emergency fixes indicate poor planning"},
      {:pattern, ~r/merge conflict/, "Merge conflicts indicate coordination issues"},
      {:stat, :scope_jumping, "Jumping between unrelated scopes"}
    ],
    pressure: [
      # External pressure signals
      {:pattern, ~r/urgent|URGENT|asap|ASAP/, "Urgency markers"},
      {:pattern, ~r/deploy|release|ship/, "Deployment pressure"},
      {:pattern, ~r/bug|Bug|BUG/, "Bug density indicates quality issues"}
    ]
  }

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Generate complete forensic report for the specified time period.

  ## Options

    * `:days` - Number of days to analyze (default: 14)
    * `:style` - Report style: `:cynical` (default), `:neutral`, `:brutal`
    * `:include_diffs` - Include diff context in analysis (default: false)
    * `:output_format` - `:map`, `:markdown`, `:json` (default: `:map`)

  ## Examples

      iex> GitForensics.generate_report(days: 14, style: :cynical)
      {:ok, %{high_level_overview: "...", ...}}
  """
  @spec generate_report(keyword()) :: {:ok, report()} | {:error, term()}
  def generate_report(opts \\ []) do
    days = Keyword.get(opts, :days, 14)
    style = Keyword.get(opts, :style, :cynical)
    output_format = Keyword.get(opts, :output_format, :map)

    with {:ok, commits} <- extract_commits(days: days),
         {:ok, clusters} <- cluster_commits(commits),
         {:ok, signals} <- detect_quality_signals(commits),
         {:ok, motivations} <- infer_motivations(commits, clusters) do
      report = %{
        period_days: days,
        total_commits: length(commits),
        date_range: extract_date_range(commits),
        high_level_overview: generate_overview(commits, clusters, style),
        thematic_clusters: clusters,
        implicit_motivations: motivations,
        quality_signals: signals,
        final_verdict: generate_verdict(commits, clusters, signals, style),
        metadata: %{
          generated_at: DateTime.utc_now(),
          style: style,
          version: "1.0.0"
        }
      }

      case output_format do
        :markdown -> {:ok, to_markdown(report)}
        :json -> {:ok, to_json(report)}
        :map -> {:ok, report}
      end
    end
  end

  @doc """
  Extract commits with metadata for the specified time period.
  """
  @spec extract_commits(keyword()) :: {:ok, [commit()]} | {:error, term()}
  def extract_commits(opts \\ []) do
    days = Keyword.get(opts, :days, 14)

    # Git log format: hash|short_hash|subject|author|date|files_changed|insertions|deletions
    format = "%H|%h|%s|%an|%ad|"

    args = [
      "log",
      "--since=#{days} days ago",
      "--format=#{format}",
      "--date=short",
      "--numstat"
    ]

    case System.cmd("git", args, stderr_to_stdout: true) do
      {output, 0} ->
        commits = parse_git_log(output)
        {:ok, commits}

      {error, _code} ->
        {:error, {:git_error, error}}
    end
  end

  @doc """
  Cluster commits into thematic groups.
  """
  @spec cluster_commits([commit()]) :: {:ok, [cluster()]} | {:error, term()}
  def cluster_commits(commits) do
    clusters =
      @cluster_patterns
      |> Enum.map(fn {name, config} ->
        matching_commits = filter_commits_for_cluster(commits, config)
        weight = length(matching_commits) / max(length(commits), 1)

        %{
          name: name,
          label: config.label,
          commits: matching_commits,
          weight: weight,
          description: describe_cluster(matching_commits, name)
        }
      end)
      |> Enum.filter(fn cluster -> length(cluster.commits) > 0 end)
      |> Enum.sort_by(& &1.weight, :desc)

    {:ok, clusters}
  end

  @doc """
  Detect quality signals in commit history.
  """
  @spec detect_quality_signals([commit()]) :: {:ok, [quality_signal()]} | {:error, term()}
  def detect_quality_signals(commits) do
    signals =
      @quality_indicators
      |> Enum.flat_map(fn {level, indicators} ->
        evidence = detect_indicator_evidence(commits, indicators)

        if Enum.empty?(evidence) do
          []
        else
          [
            %{
              type: :commit_pattern,
              level: level,
              evidence: evidence,
              description: describe_quality_level(level, evidence)
            }
          ]
        end
      end)

    # Add statistical signals
    stat_signals = detect_statistical_signals(commits)

    {:ok, signals ++ stat_signals}
  end

  @doc """
  Infer implicit motivations from commit patterns.
  """
  @spec infer_motivations([commit()], [cluster()]) :: {:ok, String.t()} | {:error, term()}
  def infer_motivations(commits, clusters) do
    # Analyze patterns to infer motivations
    reality_driven = detect_reality_driven_changes(commits, clusters)
    mental_exercises = detect_mental_exercises(commits, clusters)

    motivation_text = """
    ## Reality-Driven Changes
    #{format_motivations(reality_driven)}

    ## Mental Exercises
    #{format_motivations(mental_exercises)}
    """

    {:ok, String.trim(motivation_text)}
  end

  @doc """
  Generate final verdict based on all analysis.
  """
  @spec generate_verdict([commit()], [cluster()], [quality_signal()], atom()) :: String.t()
  def generate_verdict(commits, clusters, signals, style \\ :cynical) do
    # Calculate overall health score
    discipline_count = count_signals(signals, :discipline)
    chaos_count = count_signals(signals, :chaos)
    fatigue_count = count_signals(signals, :fatigue)

    # Determine dominant theme
    dominant_cluster = List.first(clusters) || %{name: :unknown}

    # Generate verdict based on style
    case style do
      :cynical -> generate_cynical_verdict(commits, dominant_cluster, discipline_count, chaos_count, fatigue_count)
      :brutal -> generate_brutal_verdict(commits, dominant_cluster, discipline_count, chaos_count, fatigue_count)
      _ -> generate_neutral_verdict(commits, dominant_cluster, discipline_count, chaos_count, fatigue_count)
    end
  end

  # ===========================================================================
  # Private Functions - Parsing
  # ===========================================================================

  defp parse_git_log(output) do
    output
    |> String.split("\n")
    |> Enum.chunk_while(
      [],
      fn line, acc ->
        if String.contains?(line, "|") and String.length(line) > 40 do
          if Enum.empty?(acc) do
            {:cont, [line]}
          else
            {:cont, Enum.reverse(acc), [line]}
          end
        else
          {:cont, [line | acc]}
        end
      end,
      fn acc -> {:cont, Enum.reverse(acc), []} end
    )
    |> Enum.map(&parse_commit_chunk/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_commit_chunk([]) do
    nil
  end

  defp parse_commit_chunk([header_line | stat_lines]) do
    case String.split(header_line, "|") do
      [hash, short_hash, subject, author, date | _] ->
        {type, scope} = parse_conventional_commit(subject)
        {insertions, deletions, files_changed} = parse_numstat(stat_lines)

        %{
          hash: String.trim(hash),
          short_hash: String.trim(short_hash),
          subject: String.trim(subject),
          body: "",
          author: String.trim(author),
          date: parse_date(date),
          files_changed: files_changed,
          insertions: insertions,
          deletions: deletions,
          scope: scope,
          type: type,
          diff_summary: summarize_diff(stat_lines)
        }

      _ ->
        nil
    end
  end

  # Known conventional commit types (safe atom set)
  @known_commit_types ~w(feat fix docs style refactor test chore perf ci build revert)a

  defp parse_conventional_commit(subject) do
    case Regex.run(~r/^(\w+)(?:\(([^)]+)\))?:/, subject) do
      [_, type, scope] -> {safe_commit_type_atom(type), scope}
      [_, type] -> {safe_commit_type_atom(type), nil}
      _ -> {:other, nil}
    end
  end

  # Safe commit type atom conversion - uses known atoms when possible
  defp safe_commit_type_atom(type) when is_binary(type) do
    type_atom = String.to_existing_atom(type)
    if type_atom in @known_commit_types, do: type_atom, else: :other
  rescue
    ArgumentError -> :other
  end

  defp parse_numstat(lines) do
    lines
    |> Enum.reduce({0, 0, 0}, fn line, {ins, del, files} ->
      case Regex.run(~r/^(\d+|-)\s+(\d+|-)\s+/, String.trim(line)) do
        [_, insertions, deletions] ->
          ins_val = if insertions == "-", do: 0, else: String.to_integer(insertions)
          del_val = if deletions == "-", do: 0, else: String.to_integer(deletions)
          {ins + ins_val, del + del_val, files + 1}

        _ ->
          {ins, del, files}
      end
    end)
  end

  defp parse_date(date_str) do
    case Date.from_iso8601(String.trim(date_str)) do
      {:ok, date} -> date
      _ -> Date.utc_today()
    end
  end

  defp summarize_diff(stat_lines) do
    files =
      stat_lines
      |> Enum.map(fn line ->
        case Regex.run(~r/^\d+\s+\d+\s+(.+)$/, String.trim(line)) do
          [_, file] -> file
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.take(5)

    Enum.join(files, ", ")
  end

  # ===========================================================================
  # Private Functions - Clustering
  # ===========================================================================

  defp filter_commits_for_cluster(commits, config) do
    Enum.filter(commits, fn commit ->
      type_match = commit.type in config.commit_types

      pattern_match =
        Enum.any?(config.patterns, fn pattern ->
          String.contains?(String.downcase(commit.subject), pattern)
        end)

      type_match or pattern_match
    end)
  end

  defp describe_cluster(commits, cluster_name) do
    count = length(commits)
    scopes = commits |> Enum.map(& &1.scope) |> Enum.reject(&is_nil/1) |> Enum.uniq()

    case cluster_name do
      :infrastructure ->
        "#{count} změn v infrastruktuře. Scopy: #{Enum.join(scopes, ", ")}"

      :domain_logic ->
        "#{count} změn v doménové logice. Hlavní oblasti: #{Enum.join(scopes, ", ")}"

      :cleanup ->
        "#{count} úklidových operací. Většinou #{if count > 10, do: "reaktivní hasení", else: "průběžná údržba"}."

      :mycelial ->
        "#{count} meta-evolučních změn. Myceliální propagace aktivní."

      _ ->
        "#{count} commitů v kategorii #{cluster_name}."
    end
  end

  # ===========================================================================
  # Private Functions - Quality Detection
  # ===========================================================================

  defp detect_indicator_evidence(commits, indicators) do
    Enum.flat_map(indicators, fn
      {:pattern, regex, description} ->
        matching =
          Enum.filter(commits, fn commit ->
            Regex.match?(regex, commit.subject)
          end)

        if Enum.empty?(matching) do
          []
        else
          ["#{description} (#{length(matching)}x)"]
        end

      {:stat, stat_type, description} ->
        if check_statistical_indicator(commits, stat_type) do
          [description]
        else
          []
        end
    end)
  end

  defp check_statistical_indicator(commits, :low_churn) do
    avg_changes = commits |> Enum.map(& &1.files_changed) |> average()
    avg_changes < 10
  end

  defp check_statistical_indicator(commits, :high_frequency) do
    # More than 10 commits per day on average
    dates = commits |> Enum.map(& &1.date) |> Enum.uniq()
    length(commits) / max(length(dates), 1) > 10
  end

  defp check_statistical_indicator(commits, :scope_jumping) do
    scopes = commits |> Enum.map(& &1.scope) |> Enum.reject(&is_nil/1)
    unique_scopes = Enum.uniq(scopes)
    length(unique_scopes) > length(commits) * 0.7
  end

  defp detect_statistical_signals(commits) do
    signals = []

    # Commit frequency analysis
    dates = commits |> Enum.map(& &1.date) |> Enum.uniq() |> Enum.sort()
    commits_per_day = length(commits) / max(length(dates), 1)

    signals =
      if commits_per_day > 15 do
        [
          %{
            type: :frequency,
            level: :pressure,
            evidence: ["#{Float.round(commits_per_day, 1)} commits/day average"],
            description: "Vysoká frekvence commitů indikuje tlak nebo fragmentovanou práci."
          }
          | signals
        ]
      else
        signals
      end

    # Churn analysis
    total_changes = commits |> Enum.map(&(&1.insertions + &1.deletions)) |> Enum.sum()
    avg_change_size = total_changes / max(length(commits), 1)

    signals =
      if avg_change_size > 500 do
        [
          %{
            type: :churn,
            level: :chaos,
            evidence: ["Průměrná velikost změny: #{round(avg_change_size)} řádků"],
            description: "Velké změny naznačují buď refaktoring, nebo nedisciplinovaný vývoj."
          }
          | signals
        ]
      else
        signals
      end

    signals
  end

  defp describe_quality_level(:discipline, evidence) do
    "Signály disciplíny: #{Enum.join(evidence, "; ")}"
  end

  defp describe_quality_level(:fatigue, evidence) do
    "Signály únavy: #{Enum.join(evidence, "; ")}"
  end

  defp describe_quality_level(:chaos, evidence) do
    "Signály chaosu: #{Enum.join(evidence, "; ")}"
  end

  defp describe_quality_level(:pressure, evidence) do
    "Signály tlaku: #{Enum.join(evidence, "; ")}"
  end

  # ===========================================================================
  # Private Functions - Motivation Inference
  # ===========================================================================

  defp detect_reality_driven_changes(commits, _clusters) do
    # Reality-driven = fixes, hotfixes, production issues, billing, payments
    reality_keywords = ~w(fix hotfix production critical bug payment billing deploy)

    relevant_commits =
      Enum.filter(commits, fn commit ->
        Enum.any?(reality_keywords, &String.contains?(String.downcase(commit.subject), &1))
      end)

    Enum.map(relevant_commits, fn commit ->
      "#{commit.short_hash}: #{commit.subject}"
    end)
  end

  defp detect_mental_exercises(commits, _clusters) do
    # Mental exercises = refactors without clear benefit, documentation updates without code changes
    exercise_keywords = ~w(refactor cleanup reorganize restructure)

    relevant_commits =
      Enum.filter(commits, fn commit ->
        Enum.any?(exercise_keywords, &String.contains?(String.downcase(commit.subject), &1)) and
          commit.insertions < 50
      end)

    Enum.map(relevant_commits, fn commit ->
      "#{commit.short_hash}: #{commit.subject}"
    end)
  end

  defp format_motivations([]) do
    "Žádné výrazné vzorce neidentifikovány."
  end

  defp format_motivations(items) when length(items) > 10 do
    top_items = Enum.take(items, 10)
    "#{Enum.join(top_items, "\n")}\n... a #{length(items) - 10} dalších"
  end

  defp format_motivations(items) do
    Enum.join(items, "\n")
  end

  # ===========================================================================
  # Private Functions - Report Generation
  # ===========================================================================

  defp generate_overview(commits, clusters, :cynical) do
    total = length(commits)
    dominant = List.first(clusters)

    if dominant do
      """
      Za posledních #{calculate_days(commits)} dní: #{total} commitů.
      Dominantní aktivita: #{dominant.label} (#{round(dominant.weight * 100)}% změn).
      #{cynical_assessment(commits, clusters)}
      """
    else
      "#{total} commitů bez jasného směru. Brownův pohyb v kódu."
    end
    |> String.trim()
  end

  defp generate_overview(commits, clusters, _style) do
    total = length(commits)
    "#{total} commits across #{length(clusters)} thematic areas."
  end

  defp cynical_assessment(commits, _clusters) do
    fix_count = commits |> Enum.count(&(&1.type == :fix))
    feat_count = commits |> Enum.count(&(&1.type == :feat))

    cond do
      fix_count > feat_count * 2 ->
        "Projekt je v režimu hasení požárů. Víc se opravuje než vytváří."

      feat_count > fix_count * 3 ->
        "Agresivní feature development. Otázka je, jestli někdo testuje."

      true ->
        "Vyvážený poměr features/fixes. Buď zdravý vývoj, nebo umění skrývat problémy."
    end
  end

  defp generate_cynical_verdict(commits, dominant_cluster, discipline, chaos, fatigue) do
    total = length(commits)
    cluster_label = Map.get(dominant_cluster, :label, "neznámý")

    verdict =
      cond do
        chaos > discipline ->
          "Projekt je v chaosu. #{total} commitů, ale směr chybí. Někdo by měl zastavit a zamyslet se."

        fatigue > discipline ->
          "Únava je vidět. Commity jsou reaktivní, ne proaktivní. Čas na refokus, ne na další feature."

        discipline > chaos + fatigue ->
          "Disciplína drží. #{cluster_label} dominuje. Pokračovat, ale nezaspat na vavřínech."

        true ->
          "Průměrný stav. Ani katastrofa, ani triumf. Realita většiny projektů."
      end

    verdict
  end

  defp generate_brutal_verdict(commits, _dominant_cluster, discipline, chaos, fatigue) do
    total = length(commits)

    cond do
      chaos > discipline * 2 ->
        "#{total} commitů. Většina z nich je odpad. Přestaň commitovat a začni myslet."

      fatigue > discipline ->
        "Vyhoření na obzoru. Kód píše unavený člověk. Výsledek odpovídá."

      discipline > chaos + fatigue ->
        "Solidní práce. Nezničíš to, pokud nezačneš věřit vlastnímu PR."

      true ->
        "Mediocritas. Ani horké, ani studené. Přesně to, co nikdo nechce slyšet."
    end
  end

  defp generate_neutral_verdict(commits, dominant_cluster, _discipline, _chaos, _fatigue) do
    total = length(commits)
    cluster_name = Map.get(dominant_cluster, :name, :unknown)
    "#{total} commits analyzed. Primary focus: #{cluster_name}."
  end

  # ===========================================================================
  # Private Functions - Markdown Export
  # ===========================================================================

  @doc """
  Convert report to JSON format with proper serialization.
  """
  @spec to_json(report()) :: String.t()
  def to_json(report) do
    {min_date, max_date} = report.date_range

    json_safe_report = %{
      period_days: report.period_days,
      total_commits: report.total_commits,
      date_range: %{
        start: Date.to_iso8601(min_date),
        end: Date.to_iso8601(max_date)
      },
      high_level_overview: report.high_level_overview,
      thematic_clusters:
        Enum.map(report.thematic_clusters, fn cluster ->
          %{
            name: cluster.name,
            label: cluster.label,
            weight: cluster.weight,
            description: cluster.description,
            commit_count: length(cluster.commits),
            commits:
              Enum.map(cluster.commits, fn c ->
                %{
                  hash: c.hash,
                  short_hash: c.short_hash,
                  subject: c.subject,
                  author: c.author,
                  date: Date.to_iso8601(c.date),
                  type: c.type,
                  scope: c.scope,
                  files_changed: c.files_changed,
                  insertions: c.insertions,
                  deletions: c.deletions
                }
              end)
          }
        end),
      implicit_motivations: report.implicit_motivations,
      quality_signals:
        Enum.map(report.quality_signals, fn signal ->
          %{
            type: signal.type,
            level: signal.level,
            evidence: signal.evidence,
            description: signal.description
          }
        end),
      final_verdict: report.final_verdict,
      metadata: %{
        generated_at: DateTime.to_iso8601(report.metadata.generated_at),
        style: report.metadata.style,
        version: report.metadata.version
      }
    }

    Jason.encode!(json_safe_report, pretty: true)
  end

  @doc """
  Convert report to markdown format.
  """
  @spec to_markdown(report()) :: String.t()
  def to_markdown(report) do
    """
    # Git Forensics Report

    **Period**: #{report.period_days} days
    **Total Commits**: #{report.total_commits}
    **Generated**: #{DateTime.to_iso8601(report.metadata.generated_at)}
    **Style**: #{report.metadata.style}

    ---

    ## 1. High-Level Overview

    #{report.high_level_overview}

    ---

    ## 2. Thematic Clusters

    #{format_clusters_markdown(report.thematic_clusters)}

    ---

    ## 3. Implicit Motivations

    #{report.implicit_motivations}

    ---

    ## 4. Quality Signals

    #{format_signals_markdown(report.quality_signals)}

    ---

    ## 5. Final Verdict

    #{report.final_verdict}

    ---

    *Generated by PrismaticCore.GitForensics v#{report.metadata.version}*
    *NO MERCY. NO DOUBTS.*
    """
    |> String.trim()
  end

  defp format_clusters_markdown(clusters) do
    clusters
    |> Enum.map(fn cluster ->
      """
      ### #{cluster.label}

      **Weight**: #{round(cluster.weight * 100)}% of changes
      **Commits**: #{length(cluster.commits)}

      #{cluster.description}

      Top commits:
      #{format_top_commits(cluster.commits)}
      """
    end)
    |> Enum.join("\n")
  end

  defp format_top_commits(commits) do
    commits
    |> Enum.take(5)
    |> Enum.map(fn c -> "- `#{c.short_hash}` #{c.subject}" end)
    |> Enum.join("\n")
  end

  defp format_signals_markdown(signals) do
    signals
    |> Enum.map(fn signal ->
      emoji =
        case signal.level do
          :discipline -> "+"
          :fatigue -> "-"
          :chaos -> "!"
          :pressure -> "*"
        end

      """
      #{emoji} **#{signal.level |> Atom.to_string() |> String.capitalize()}**: #{signal.description}
      """
    end)
    |> Enum.join("\n")
  end

  # ===========================================================================
  # Private Functions - Utilities
  # ===========================================================================

  defp extract_date_range([]) do
    {Date.utc_today(), Date.utc_today()}
  end

  defp extract_date_range(commits) do
    dates = Enum.map(commits, & &1.date)
    {Enum.min(dates, Date), Enum.max(dates, Date)}
  end

  defp calculate_days(commits) do
    {min_date, max_date} = extract_date_range(commits)
    Date.diff(max_date, min_date) + 1
  end

  defp count_signals(signals, level) do
    Enum.count(signals, &(&1.level == level))
  end

  defp average([]) do
    0
  end

  defp average(list) do
    Enum.sum(list) / length(list)
  end
end
