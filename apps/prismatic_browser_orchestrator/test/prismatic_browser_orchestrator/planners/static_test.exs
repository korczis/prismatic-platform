defmodule PrismaticBrowserOrchestrator.Planners.StaticTest do
  use ExUnit.Case, async: false

  alias PrismaticBrowser.Types.Action
  alias PrismaticBrowserOrchestrator.Planners.Static

  setup do
    Static.reset()
    :ok
  end

  test "returns :done when no actions queued" do
    assert {:ok, %Action{type: :done}} = Static.plan(%{})
  end

  test "returns queued actions in order" do
    {:ok, click} = Action.new(%{type: :click, reason: "click button"})
    {:ok, extract} = Action.new(%{type: :extract, reason: "get data"})

    Static.set_actions([click, extract])

    assert {:ok, %Action{type: :click}} = Static.plan(%{})
    assert {:ok, %Action{type: :extract}} = Static.plan(%{})
    assert {:ok, %Action{type: :done}} = Static.plan(%{})
  end

  test "reset clears queued actions" do
    {:ok, click} = Action.new(%{type: :click, reason: "test"})
    Static.set_actions([click])
    Static.reset()

    assert {:ok, %Action{type: :done}} = Static.plan(%{})
  end

  test "set_actions replaces existing queue" do
    {:ok, click} = Action.new(%{type: :click, reason: "first"})
    {:ok, goto} = Action.new(%{type: :goto, reason: "second", value: "https://example.com"})

    Static.set_actions([click])
    Static.set_actions([goto])

    assert {:ok, %Action{type: :goto}} = Static.plan(%{})
  end
end
