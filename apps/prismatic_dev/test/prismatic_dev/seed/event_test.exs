defmodule Prismatic.Dev.Seed.EventTest do
  use ExUnit.Case, async: false

  alias Prismatic.Dev.Seed.Event

  # A raw :logger handler: the root config installs a formatter that is not
  # compiled in this child app, so ExUnit.CaptureLog cannot be used here.
  @handler :prismatic_dev_seed_event_test

  setup do
    :ok = :logger.add_handler(@handler, __MODULE__, %{config: self()})
    on_exit(fn -> :logger.remove_handler(@handler) end)
    :ok
  end

  @doc false
  def log(%{level: level, msg: msg, meta: meta}, %{config: pid}),
    do: send(pid, {:log, level, msg, meta})

  test "emits a Logger.info event with flat metadata and returns the metadata" do
    meta = Event.emit("cache.hit", %{key: "abc", reason: :exact, nested: %{a: 1}})
    assert meta.event == "cache.hit"
    assert meta.key == "abc"
    assert meta.reason == :exact
    assert meta.nested == "%{a: 1}"

    assert_receive {:log, :info, {:string, "cache.hit"}, logged}
    assert logged.event == "cache.hit"
    assert logged.key == "abc"
    assert logged.nested == "%{a: 1}"
  end

  test "accepts keyword fields" do
    assert %{event: "cache.miss", candidates: 0} = Event.emit("cache.miss", candidates: 0)
    assert_receive {:log, :info, _, %{event: "cache.miss", candidates: 0}}
  end

  test "unknown event names raise" do
    assert_raise ArgumentError, ~r/unknown seed event/, fn -> Event.emit("cache.typo", %{}) end
    refute_receive {:log, _, _, _}
  end

  test "names/0 lists the five E38 events" do
    assert Event.names() == ~w(cache.publish cache.restore cache.hit cache.miss build.relocate)
  end
end
