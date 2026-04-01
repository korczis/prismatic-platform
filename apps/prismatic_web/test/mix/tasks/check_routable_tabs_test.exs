defmodule Mix.Tasks.Check.RoutableTabsTest do
  @moduledoc """
  Tests for the routable tabs enforcement mix task.
  """

  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.RoutableTabs

  @tag :mix_task
  test "task module is defined" do
    assert Code.ensure_loaded?(RoutableTabs)
  end

  @tag :mix_task
  test "task has @shortdoc" do
    assert :attributes
           |> RoutableTabs.__info__()
           |> Keyword.get(:shortdoc)
  end
end
