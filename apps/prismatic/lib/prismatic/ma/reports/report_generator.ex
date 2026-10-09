defmodule Prismatic.MA.Reports.ReportGenerator do
  @moduledoc """
  Generates Markdown reports from M&A due diligence data.

  Uses EEx templating for flexible report generation.
  """

  alias Prismatic.Registries.JsonSafe

  require Logger
  require EEx

  # Compile EEx template at compile time
  template_path = Path.join(__DIR__, "markdown_template.eex")
  EEx.function_from_file(:def, :render_template, template_path, [:assigns])

  @doc """
  Generate Markdown report from due diligence data.

  ## Example

      data = %{
        subject: %{name: "ORLEN", ico: "12345678", ...},
        legal: %{insolvencies: [], cases: [], ...},
        risk: %{composite: 35, ...},
        red_flags: [],
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
        sources: %{isir: %{status: :unavailable, records: [], error: "timeout"}, ...}
      }

      {:ok, markdown} = ReportGenerator.generate(data)
  """
  @spec generate(Prismatic.MA.Types.report()) :: {:ok, String.t()}
  def generate(report_data) do
    Logger.info("Generating Markdown report for: #{report_data.subject.name}")

    # A template failure is a programming error; it raises with its own
    # stacktrace instead of being flattened into `:generation_failed`.
    {:ok, render_template(report_data)}
  end

  @doc """
  Save report to file.

  Creates directory structure: reports/YYYY-MM-DD-company-name/
  """
  @spec save(term(), term()) :: term()
  def save(report_data, output_dir \\ "reports") do
    date_str = Calendar.strftime(report_data.generated_at, "%Y-%m-%d-%H-%M-%S")
    company_slug = slugify(report_data.subject.name)
    report_dir = Path.join([output_dir, "#{date_str}-#{company_slug}"])

    # Create directories
    File.mkdir_p!(report_dir)
    File.mkdir_p!(Path.join(report_dir, "sources"))

    # Generate markdown
    {:ok, markdown} = generate(report_data)

    # Save markdown
    md_path = Path.join(report_dir, "report.md")
    File.write!(md_path, markdown)

    # Save JSON data
    json_path = Path.join(report_dir, "report.json")
    File.write!(json_path, Jason.encode!(JsonSafe.convert(report_data), pretty: true))

    # Save source data
    for {source, data} <- report_data.sources do
      source_path = Path.join([report_dir, "sources", "#{source}.json"])
      File.write!(source_path, Jason.encode!(JsonSafe.convert(data), pretty: true))
    end

    # Save run log
    log_path = Path.join(report_dir, "run.log")

    log_content = """
    Prismatic Due Diligence Report Generation Log
    =============================================

    Subject: #{report_data.subject.name}
    IČO: #{report_data.subject.ico}
    Generated: #{DateTime.to_string(report_data.generated_at)}

    Risk Assessment:
    - Legal Risk Score: #{legal_score_text(report_data.risk)}
    - Risk Level: #{report_data.risk.risk_level}

    Red Flags: #{length(report_data.red_flags)}
    #{Enum.map_join(report_data.red_flags, "\n", fn flag -> "  - #{flag}" end)}

    Data Sources:
    #{Enum.map_join(report_data.sources, "\n", fn {source, result} -> "  - #{source}: #{source_status(result)}" end)}

    Output Files:
    - #{md_path}
    - #{json_path}
    - #{Path.join(report_dir, "sources/*.json")}
    """

    File.write!(log_path, log_content)

    Logger.info("Report saved to: #{report_dir}")

    {:ok, %{markdown_path: md_path, report_dir: report_dir}}
  end

  # Helper functions for template (must be public for EEx)

  @spec risk_level_text(term()) :: term()
  def risk_level_text(score) when score < 20, do: "LOW"
  @spec risk_level_text(term()) :: term()
  def risk_level_text(score) when score < 50, do: "MEDIUM"
  def risk_level_text(_score), do: "HIGH"

  @doc """
  One-line status of a source result. An unavailable source is spelled out as
  not checked, so it cannot be read as a clean result.
  """
  @spec source_status(Prismatic.MA.Types.source_result() | term()) :: String.t()
  def source_status(%{status: :ok, records: records}), do: "✅ Read (#{length(records)} record(s))"

  def source_status(%{status: :partial, records: records, error: error}) do
    "⚠️ Partly read (#{length(records)} record(s); #{error})"
  end

  def source_status(%{status: :unavailable, error: error}) do
    "❌ NOT CHECKED — source unavailable (#{error})"
  end

  def source_status(_), do: "❌ NOT CHECKED — no result recorded for this source"

  @doc """
  The legal score as text: `NOT ASSESSED` when no legal source was read, a
  lower bound when only some were.
  """
  @spec legal_score_text(Prismatic.MA.Types.risk()) :: String.t()
  # The score is decided upstream; this renders the label the report prints for it.
  def legal_score_text(risk), do: legal_label(risk)

  defp legal_label(%{legal: nil}), do: "NOT ASSESSED"

  defp legal_label(%{legal: score, legal_sources_read: read}) when length(read) < 3 do
    "at least #{score}/100 (lower bound, #{length(read)} of 3 legal sources read)"
  end

  defp legal_label(%{legal: score, partial_sources: [_ | _] = partial}) do
    if Enum.any?(partial, &(&1 != :commercial_register)) do
      "at least #{score}/100 (lower bound, a legal source returned a cut-off list)"
    else
      "#{score}/100"
    end
  end

  defp legal_label(%{legal: score}), do: "#{score}/100"

  @doc """
  The level of the legal category alone. `NOT ASSESSED` when no legal source
  was read; flagged as a lower bound when only some were.
  """
  @spec legal_level_text(Prismatic.MA.Types.risk()) :: String.t()
  def legal_level_text(%{legal: nil}), do: "NOT ASSESSED"

  def legal_level_text(%{legal: score, legal_sources_read: read}) when length(read) < 3 do
    "at least #{risk_level_text(score)}"
  end

  def legal_level_text(%{legal: score}), do: risk_level_text(score)

  @doc "Whether the Commercial Register was read: `READ`, `PARTLY READ` or `NOT READ`."
  @spec register_status_text(Prismatic.MA.Types.source_result() | term()) :: String.t()
  def register_status_text(%{status: :ok}), do: "READ"
  def register_status_text(%{status: :partial}), do: "PARTLY READ"
  def register_status_text(_), do: "NOT READ"

  @doc """
  The corporate category carries no score; it is `NOT ASSESSED` unless the
  register was read in full, and then it only says facts were collected.
  """
  @spec register_level_text(Prismatic.MA.Types.source_result() | term()) :: String.t()
  def register_level_text(%{status: :ok}), do: "facts collected, no score"
  def register_level_text(_), do: "NOT ASSESSED"

  @doc """
  Sentence for a legal section whose source was not read, or `nil` when the
  source answered.

  Fails closed: only a result with `status: :ok` yields `nil`. A missing
  entry or any other shape is reported as not checked, so a report built
  without a `sources` entry cannot render "No ... found".
  """
  @spec unavailable_notice(Prismatic.MA.Types.source_result() | term()) :: String.t() | nil
  def unavailable_notice(%{status: :ok}), do: nil
  # Partly read: the records are shown, with `partial_notice/1` above them.
  def unavailable_notice(%{status: :partial, records: records}) when is_list(records), do: nil

  def unavailable_notice(%{status: :unavailable, error: error}) do
    "**NOT CHECKED.** The source could not be read (#{error}). " <>
      "This is an unknown, not a clean result — verify by hand."
  end

  def unavailable_notice(_no_result) do
    "**NOT CHECKED.** The report data holds no result for this source. " <>
      "This is an unknown, not a clean result — verify by hand."
  end

  @doc """
  Sentence for a section whose source returned only part of its records, or
  `nil` otherwise.
  """
  @spec partial_notice(Prismatic.MA.Types.source_result() | term()) :: String.t() | nil
  def partial_notice(%{status: :partial, error: error}) do
    "**PARTLY READ.** #{error}. The records below are not all of them — verify by hand."
  end

  def partial_notice(_), do: nil

  defp slugify(string) do
    string
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9\s-]/, "")
    |> String.replace(~r/\s+/, "-")
    |> String.slice(0, 50)
  end
end
