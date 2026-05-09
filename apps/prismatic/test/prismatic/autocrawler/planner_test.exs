defmodule Prismatic.AutoCrawler.PlannerTest do
  @moduledoc """
  Unit tests for Prismatic.AutoCrawler.Planner config precedence.
  """

  use ExUnit.Case, async: false

  alias Prismatic.AutoCrawler.Planner

  test "module loads successfully" do
    assert Code.ensure_loaded?(Planner)
  end

  describe "init/1 config precedence" do
    setup do
      original = Application.get_env(:prismatic, Planner, [])
      on_exit(fn -> Application.put_env(:prismatic, Planner, original) end)
      :ok
    end

    test "Application env overrides hardcoded defaults" do
      Application.put_env(:prismatic, Planner, max_queue_size: 42)
      {:ok, pid} = Planner.start_link(name: :planner_precedence_app_env)
      assert :sys.get_state(pid).config.max_queue_size == 42
      GenServer.stop(pid)
    end

    test "per-call opts override Application env" do
      Application.put_env(:prismatic, Planner, max_queue_size: 42)

      {:ok, pid} =
        Planner.start_link(name: :planner_precedence_opts, config: %{max_queue_size: 99})

      assert :sys.get_state(pid).config.max_queue_size == 99
      GenServer.stop(pid)
    end

    test "unknown Application env keys are dropped (typo guard)" do
      Application.put_env(:prismatic, Planner, max_queue_szie: 42)
      {:ok, pid} = Planner.start_link(name: :planner_precedence_typo)
      state = :sys.get_state(pid)
      assert state.config.max_queue_size == 100_000
      refute Map.has_key?(state.config, :max_queue_szie)
      GenServer.stop(pid)
    end
  end
end
