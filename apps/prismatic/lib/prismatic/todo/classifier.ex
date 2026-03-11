defmodule Prismatic.Todo.Classifier do
  @moduledoc """
  Classifies TODO items by type and priority.

  Pure transformation module - no I/O.
  """

  @type todo_type :: :stub | :implementation | :meta | :third_party
  @type todo_priority :: :critical | :high | :medium | :low

  @stub_pattern ~r/(raise\s+"not implemented"|raise\s+"TODO|stub|placeholder)/i
  @third_party_pattern ~r/(vendor\/|deps\/|node_modules\/|_build\/)/
  @meta_pattern ~r/^#\s*TODO\s*$/i
  @critical_pattern ~r/(FIXME|hack|HACK|XXX|security|SECURITY|critical|CRITICAL)/i
  @high_pattern ~r/(urgent|URGENT|performance|PERFORMANCE|memory leak|race condition)/i
  @ticket_pattern ~r/(PLAT-\d+|TODO\([^)]+\)|TICKET:|ISSUE:|#\d+)/i

  @spec classify_all([map()]) :: [map()]
  def classify_all(todos) when is_list(todos) do
    Enum.map(todos, &classify/1)
  end

  @spec classify(map()) :: map()
  def classify(%{file: file, content: content} = todo) do
    Map.merge(todo, %{
      type: classify_type(file, content),
      priority: classify_priority(content, Map.get(todo, :has_ticket, false))
    })
  end

  defp classify_type(file, content) do
    cond do
      Regex.match?(@third_party_pattern, file) -> :third_party
      Regex.match?(@stub_pattern, content) -> :stub
      Regex.match?(@meta_pattern, String.trim(content)) -> :meta
      true -> :implementation
    end
  end

  defp classify_priority(content, has_ticket) do
    cond do
      Regex.match?(@critical_pattern, content) -> :critical
      Regex.match?(@high_pattern, content) -> :high
      has_ticket or Regex.match?(@ticket_pattern, content) -> :medium
      true -> :low
    end
  end
end
