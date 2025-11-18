defmodule Prismatic.Healing.Planner do
  @moduledoc "Minimal healing ingest + plan generation"

  @store_dir Path.join(["tmp", "healing"])

  @spec ingest_compile({:ok, map()}) :: {:ok, map()}
  def ingest_compile({:ok, %{out: out, warnings: warnings, errors: errors, exit_status: status}}) do
    ts = :os.system_time(:second)
    File.mkdir_p!(@store_dir)
    id = "compile-#{ts}"

    incident = %{
      id: id,
      type: :compile,
      ts: ts,
      status: status,
      warnings: warnings,
      errors: errors,
      out: out
    }

    File.write!(Path.join(@store_dir, "#{id}.json"), Jason.encode!(incident))
    generate_plan(incident)
    incident
  end

  @spec ingest_credo({:ok, term()}) :: {:ok, map()}
  def ingest_credo({:ok, parsed}), do: do_ingest(:credo, parsed)
  def ingest_tests({:ok, parsed}), do: do_ingest(:tests, parsed)

  defp do_ingest(kind, parsed) do
    ts = :os.system_time(:second)
    id = "#{kind}-#{ts}"
    File.mkdir_p!(@store_dir)

    File.write!(
      Path.join(@store_dir, "#{id}.json"),
      Jason.encode!(%{id: id, kind: kind, parsed: parsed})
    )

    generate_plan(%{id: id, kind: kind, parsed: parsed})
    {:ok, id}
  end

  defp generate_plan(incident) do
    plan = %{
      id: "plan-#{incident.id}",
      incident_id: incident.id,
      short_fix: suggest_fix(incident),
      steps: suggest_steps(incident),
      confidence: 0.5
    }

    File.write!(Path.join(@store_dir, "#{plan.id}.json"), Jason.encode!(plan))
    :ok
  end

  defp suggest_fix(%{warnings: warnings}) when is_list(warnings) do
    case warnings do
      [h | _] -> "Investigate warning: #{String.slice(h, 0, 120)}"
      _ -> "Investigate compile output"
    end
  end

  defp suggest_fix(_), do: "Review system output"

  defp suggest_steps(_),
    do: ["Open file from incident", "Create minimal fix", "Add regression test"]
end
