defmodule PrismaticBrowser.Adapters.TestAdapterTest do
  use ExUnit.Case, async: false

  alias PrismaticBrowser.Adapters.Test, as: TestAdapter
  alias PrismaticBrowser.Types.{Snapshot, Target}

  setup do
    TestAdapter.reset()
    :ok
  end

  test "new_session returns a reference" do
    assert {:ok, ref} = TestAdapter.new_session([])
    assert is_reference(ref)
  end

  test "close_session succeeds" do
    {:ok, ref} = TestAdapter.new_session([])
    assert :ok = TestAdapter.close_session(ref)
  end

  test "goto returns snapshot with URL" do
    {:ok, ref} = TestAdapter.new_session([])
    assert {:ok, %Snapshot{url: "https://example.com"}} = TestAdapter.goto(ref, "https://example.com")
  end

  test "setup_responses queues custom responses" do
    {:ok, snapshot} = Snapshot.new(%{url: "https://custom.com", title: "Custom"})

    TestAdapter.setup_responses([
      {:goto, {:ok, snapshot}},
      {:click, {:ok, snapshot}}
    ])

    {:ok, ref} = TestAdapter.new_session([])
    assert {:ok, %Snapshot{url: "https://custom.com"}} = TestAdapter.goto(ref, "https://any.com")
    assert {:ok, %Snapshot{url: "https://custom.com"}} = TestAdapter.click(ref, %Target{strategy: :css, value: "#btn"})
  end

  test "calls records all adapter interactions" do
    {:ok, ref} = TestAdapter.new_session([])
    TestAdapter.goto(ref, "https://example.com")
    TestAdapter.screenshot(ref)

    calls = TestAdapter.calls()
    assert [{:new_session, _}, {:goto, [_, "https://example.com"]}, {:screenshot, _}] = calls
  end

  test "screenshot returns PNG header bytes by default" do
    {:ok, ref} = TestAdapter.new_session([])
    assert {:ok, <<137, 80, 78, 71, _::binary>>} = TestAdapter.screenshot(ref)
  end

  test "extract returns default text" do
    {:ok, ref} = TestAdapter.new_session([])
    assert {:ok, %{text: "extracted content"}} = TestAdapter.extract(ref, %{})
  end
end
