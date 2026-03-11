defmodule Prismatic.Todo.Reporter do
  @moduledoc """
  Generates TODO audit reports in JSON or text format.

  Also exposes `to_analyzer_format/1` for Evolution Analyzer integration.
  """

  @spec report([map()], keyword()) :: String.t()
  def report(todos, opts \\ []) do
    case Keyword.get(opts, :format, :text) do
      f when f in [:json, "json"] -> to_json(todos)
      _ -> to_text(todos)
    end
  end

  @spec to_json([map()]) :: String.t()
  def to_json(todos) do
    Jason.encode!(build_json_payload(todos), pretty: true)
  end

  @spec to_text([map()]) :: String.t()
  def to_text(todos) do
    total = length(todos)
    with_ticket = Enum.count(todos, & &1.has_ticket)
    without_ticket = total - with_ticket
    compliance_rate = if total > 0, do: with_ticket / total * 100, else: 100.0
    by_type = group_count(todos, :type)
    by_priority = group_count(todos, :priority)

    lines = [
      "TODO Audit Report",
      String.duplicate("━", 60),
      "",
      "Summary",
      "  Total TODOs:         #{total}",
      "  With ticket:         #{with_ticket}",
      "  Without ticket:      #{without_ticket}",
      "  Compliance rate:     #{Float.round(compliance_rate, 1)}%",
      "",
      "By Type",
      "  stub:                #{Map.get(by_type, :stub, 0)}",
      "  implementation:      #{Map.get(by_type, :implementation, 0)}",
      "  meta:                #{Map.get(by_type, :meta, 0)}",
      "  third_party:         #{Map.get(by_type, :third_party, 0)}",
      "",
      "By Priority",
      "  critical:            #{Map.get(by_priority, :critical, 0)}",
      "  high:                #{Map.get(by_priority, :high, 0)}",
      "  medium:              #{Map.get(by_priority, :medium, 0)}",
      "  low:                 #{Map.get(by_priority, :low, 0)}"
    ]

    critical_todos = Enum.filter(todos, &(&1[:priority] == :critical))

    lines =
      if Enum.any?(critical_todos) do
        lines ++
          ["", "Critical TODOs"] ++
          Enum.map(Enum.take(critical_todos, 10), fn t ->
            "  #{t.file}:#{t.line}  #{t.content}"
          end)
      else
        lines
      end

    Enum.join(lines, "\n")
  end

  @spec to_analyzer_format([map()]) :: map()
  def to_analyzer_format(todos) do
    total = length(todos)
    with_ticket = Enum.count(todos, & &1.has_ticket)
    without_ticket = total - with_ticket

    by_file =
      todos
      |> Enum.group_by(& &1.file)
      |> Enum.map(fn {f, t} -> {f, length(t)} end)
      |> Enum.sort_by(fn {_, c} -> -c end)
      |> Enum.take(10)
      |> Enum.into(%{})

    %{
      status: determine_status(total, without_ticket),
      total: total,
      with_ticket: with_ticket,
      without_ticket: without_ticket,
      compliance_rate: if(total > 0, do: with_ticket / total, else: 1.0),
      by_file: by_file,
      samples: Enum.take(todos, 5)
    }
  end

  defp build_json_payload(todos) do
    total = length(todos)
    with_ticket = Enum.count(todos, & &1.has_ticket)

    %{
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      summary: %{
        total: total,
        with_ticket: with_ticket,
        without_ticket: total - with_ticket,
        compliance_rate: if(total > 0, do: Float.round(with_ticket / total, 4), else: 1.0)
      },
      by_type: group_count(todos, :type),
      by_priority: group_count(todos, :priority),
      by_file:
        todos
        |> Enum.group_by(& &1.file)
        |> Enum.map(fn {f, t} -> {f, length(t)} end)
        |> Enum.sort_by(fn {_, c} -> -c end)
        |> Enum.into(%{}),
      todos:
        Enum.map(todos, fn t ->
          %{
            file: t.file,
            line: t.line,
            content: t.content,
            has_ticket: t.has_ticket,
            type: Map.get(t, :type, :implementation),
            priority: Map.get(t, :priority, :low)
          }
        end)
    }
  end

  defp group_count(todos, key) do
    todos
    |> Enum.group_by(&Map.get(&1, key, :unknown))
    |> Enum.map(fn {k, v} -> {k, length(v)} end)
    |> Enum.into(%{})
  end

  defp determine_status(total, without_ticket) do
    cond do
      total == 0 -> :perfect
      without_ticket == 0 -> :compliant
      without_ticket <= 5 -> :mostly_compliant
      true -> :needs_attention
    end
  end
end
