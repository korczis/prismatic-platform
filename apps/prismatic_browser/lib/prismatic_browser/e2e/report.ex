# TACH:EXEMPT - covered end-to-end by runner_test.exs
# "report writing/writes report.json and report.md to the artifact dir".
defmodule PrismaticBrowser.E2E.Report do
  @moduledoc """
  Writes E2E run summaries to disk in machine-readable (JSON) and
  human-readable (Markdown) form.

  Both files live at the root of the run's artifact directory:

      tmp/e2e/browser/<run_id>/report.json
      tmp/e2e/browser/<run_id>/report.md
  """

  @spec write!(map()) :: :ok
  def write!(%{artifact_dir: dir} = summary) do
    File.mkdir_p!(dir)

    json_path = Path.join(dir, "report.json")
    md_path = Path.join(dir, "report.md")

    File.write!(json_path, encode_json(summary))
    File.write!(md_path, render_md(summary))

    :ok
  end

  defp encode_json(summary) do
    summary
    |> normalize_for_json()
    |> Jason.encode!(pretty: true)
  end

  defp normalize_for_json(value) when is_struct(value, DateTime),
    do: DateTime.to_iso8601(value)

  defp normalize_for_json(value) when is_map(value) do
    Enum.into(value, %{}, fn {k, v} -> {to_string(k), normalize_for_json(v)} end)
  end

  defp normalize_for_json(value) when is_list(value),
    do: Enum.map(value, &normalize_for_json/1)

  defp normalize_for_json(value)
       when is_binary(value) or is_number(value) or is_boolean(value) or is_nil(value),
       do: value

  defp normalize_for_json(value) when is_atom(value), do: to_string(value)
  defp normalize_for_json(value), do: inspect(value)

  defp render_md(summary) do
    badge =
      case summary.status do
        :passed -> "PASSED"
        :failed -> "FAILED"
      end

    [
      "# Prismatic E2E Browser Run\n\n",
      "- **Run ID**: `#{summary.run_id}`\n",
      "- **Status**: **#{badge}**\n",
      "- **Base URL**: `#{summary.base_url}`\n",
      "- **Duration**: #{summary.duration_ms} ms\n",
      "- **Artifacts**: `#{summary.artifact_dir}`\n",
      "- **Scenarios**: #{length(summary.scenarios)} (#{Enum.count(summary.scenarios, &(&1.status == :passed))} passed, ",
      "#{Enum.count(summary.scenarios, &(&1.status == :failed))} failed)\n\n",
      "## Scenarios\n\n",
      Enum.map(summary.scenarios, &render_scenario_md/1)
    ]
    |> IO.iodata_to_binary()
  end

  defp render_scenario_md(s) do
    icon = if s.status == :passed, do: "[PASS]", else: "[FAIL]"
    evidence = s.evidence

    [
      "### #{icon} `#{s.name}`\n\n",
      "_#{s.description}_ — #{s.duration_ms} ms\n\n",
      if(s.error, do: "**Error**: #{s.error}\n\n", else: ""),
      render_evidence_md(evidence),
      "\n---\n\n"
    ]
  end

  defp render_evidence_md(%{} = evidence) do
    rows =
      [
        {"URL", Map.get(evidence, :url)},
        {"HTTP Status", Map.get(evidence, :status)},
        {"Title", Map.get(evidence, :title)},
        {"Screenshot", Map.get(evidence, :screenshot_path)},
        {"DOM", Map.get(evidence, :dom_path)},
        {"Console Log", Map.get(evidence, :console_log_path)},
        {"Network Log", Map.get(evidence, :network_log_path)}
      ]
      |> Enum.reject(fn {_k, v} -> is_nil(v) end)
      |> Enum.map(fn {k, v} -> "- **#{k}**: `#{v}`\n" end)

    assertions =
      case Map.get(evidence, :assertions, []) do
        [] ->
          ""

        list ->
          [
            "\n**Assertions**:\n\n",
            Enum.map(list, fn a ->
              icon = if a.ok, do: "[ok]", else: "[FAIL]"
              detail = if a.detail in [nil, ""], do: "", else: " — #{a.detail}"
              "- #{icon} #{a.label}#{detail}\n"
            end)
          ]
      end

    [rows, assertions]
  end
end
