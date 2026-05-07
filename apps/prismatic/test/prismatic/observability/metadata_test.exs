defmodule Prismatic.Observability.MetadataTest do
  use ExUnit.Case, async: false

  alias Prismatic.Observability.Metadata

  setup do
    Logger.reset_metadata([])
    on_exit(fn -> Logger.reset_metadata([]) end)
    :ok
  end

  describe "with_metadata/2" do
    test "applies metadata for the duration of fun" do
      Metadata.with_metadata([request_id: "abc"], fn ->
        assert Logger.metadata()[:request_id] == "abc"
      end)

      assert Logger.metadata()[:request_id] == nil
    end

    test "restores prior metadata on raise" do
      Logger.metadata(request_id: "outer")

      assert_raise ArgumentError, fn ->
        Metadata.with_metadata([request_id: "inner"], fn ->
          raise ArgumentError, "boom"
        end)
      end

      assert Logger.metadata()[:request_id] == "outer"
    end

    test "previously set keys not in extra are restored" do
      Logger.metadata(request_id: "abc", trace_id: "trace-1")

      Metadata.with_metadata([user_id: 42], fn ->
        assert Logger.metadata()[:user_id] == 42
      end)

      assert Logger.metadata()[:request_id] == "abc"
      assert Logger.metadata()[:trace_id] == "trace-1"
      assert Logger.metadata()[:user_id] == nil
    end
  end

  describe "task_async/1" do
    test "propagates parent metadata into spawned task" do
      Logger.metadata(request_id: "Fs1W")

      task =
        Metadata.task_async(fn ->
          Logger.metadata()[:request_id]
        end)

      assert Task.await(task) == "Fs1W"
    end
  end

  describe "capture / restore" do
    test "round-trips" do
      Logger.metadata(request_id: "x", user_id: 1)
      captured = Metadata.capture()

      Logger.reset_metadata([])
      assert Logger.metadata() == []

      Metadata.restore(captured)
      assert Keyword.get(Logger.metadata(), :request_id) == "x"
      assert Keyword.get(Logger.metadata(), :user_id) == 1
    end
  end
end
