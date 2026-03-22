defmodule PrismaticBrowser.AdapterTest do
  use ExUnit.Case, async: false

  alias PrismaticBrowser.Adapter
  alias PrismaticBrowser.Adapters.Test, as: TestAdapter
  alias PrismaticBrowser.Types.{Action, Snapshot, Target}

  setup do
    TestAdapter.reset()
    :ok
  end

  describe "execute_action/3" do
    test "dispatches :goto action" do
      {:ok, ref} = TestAdapter.new_session([])
      {:ok, action} = Action.new(%{type: :goto, reason: "navigate", value: "https://example.com"})

      assert {:ok, %Snapshot{}} = Adapter.execute_action(TestAdapter, ref, action)
      assert [{:new_session, _}, {:goto, [_, "https://example.com"]}] = TestAdapter.calls()
    end

    test "dispatches :click action" do
      {:ok, ref} = TestAdapter.new_session([])
      {:ok, target} = Target.new(%{strategy: :css, value: "#btn"})
      {:ok, action} = Action.new(%{type: :click, reason: "click button", target: target})

      assert {:ok, %Snapshot{}} = Adapter.execute_action(TestAdapter, ref, action)
      assert [{:new_session, _}, {:click, [_, %Target{}]}] = TestAdapter.calls()
    end

    test "dispatches :type action" do
      {:ok, ref} = TestAdapter.new_session([])
      {:ok, target} = Target.new(%{strategy: :css, value: "#input"})
      {:ok, action} = Action.new(%{type: :type, reason: "enter text", target: target, value: "hello"})

      assert {:ok, %Snapshot{}} = Adapter.execute_action(TestAdapter, ref, action)
      assert [{:new_session, _}, {:type_text, [_, %Target{}, "hello"]}] = TestAdapter.calls()
    end

    test "dispatches :press action" do
      {:ok, ref} = TestAdapter.new_session([])
      {:ok, action} = Action.new(%{type: :press, reason: "press enter", value: "Enter"})

      assert {:ok, %Snapshot{}} = Adapter.execute_action(TestAdapter, ref, action)
      assert [{:new_session, _}, {:press, [_, "Enter"]}] = TestAdapter.calls()
    end

    test "dispatches :screenshot action" do
      {:ok, ref} = TestAdapter.new_session([])
      {:ok, action} = Action.new(%{type: :screenshot, reason: "capture"})

      assert {:ok, _} = Adapter.execute_action(TestAdapter, ref, action)
      assert [{:new_session, _}, {:screenshot, _}] = TestAdapter.calls()
    end

    test "dispatches :extract action" do
      {:ok, ref} = TestAdapter.new_session([])
      {:ok, target} = Target.new(%{strategy: :css, value: "table"})
      {:ok, action} = Action.new(%{type: :extract, reason: "get data", target: target})

      assert {:ok, _} = Adapter.execute_action(TestAdapter, ref, action)
      assert [{:new_session, _}, {:extract, _}] = TestAdapter.calls()
    end

    test "dispatches :done action (returns snapshot)" do
      {:ok, ref} = TestAdapter.new_session([])
      {:ok, action} = Action.new(%{type: :done, reason: "task complete"})

      assert {:ok, %Snapshot{}} = Adapter.execute_action(TestAdapter, ref, action)
      assert [{:new_session, _}, {:snapshot, _}] = TestAdapter.calls()
    end

    test "dispatches :blocked action (returns snapshot)" do
      {:ok, ref} = TestAdapter.new_session([])
      {:ok, action} = Action.new(%{type: :blocked, reason: "stuck"})

      assert {:ok, %Snapshot{}} = Adapter.execute_action(TestAdapter, ref, action)
      assert [{:new_session, _}, {:snapshot, _}] = TestAdapter.calls()
    end

    test "dispatches :scroll action" do
      {:ok, ref} = TestAdapter.new_session([])
      {:ok, action} = Action.new(%{type: :scroll, reason: "scroll down", value: "down"})

      assert {:ok, %Snapshot{}} = Adapter.execute_action(TestAdapter, ref, action)
      assert [{:new_session, _}, {:scroll, [_, :down, 300]}] = TestAdapter.calls()
    end

    test "dispatches :wait_for action" do
      {:ok, ref} = TestAdapter.new_session([])
      {:ok, target} = Target.new(%{strategy: :css, value: "#loaded"})
      {:ok, action} = Action.new(%{type: :wait_for, reason: "wait for element", target: target})

      assert {:ok, %Snapshot{}} = Adapter.execute_action(TestAdapter, ref, action)
      assert [{:new_session, _}, {:wait_for, [_, %Target{}, 10_000]}] = TestAdapter.calls()
    end

    test "dispatches :select action" do
      {:ok, ref} = TestAdapter.new_session([])
      {:ok, target} = Target.new(%{strategy: :css, value: "select#country"})
      {:ok, action} = Action.new(%{type: :select, reason: "pick country", target: target, value: "CZ"})

      assert {:ok, %Snapshot{}} = Adapter.execute_action(TestAdapter, ref, action)
      assert [{:new_session, _}, {:select, [_, %Target{}, "CZ"]}] = TestAdapter.calls()
    end
  end
end
