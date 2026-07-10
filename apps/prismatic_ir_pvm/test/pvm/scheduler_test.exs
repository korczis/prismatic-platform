defmodule PVM.SchedulerTest do
  use ExUnit.Case, async: true

  @moduletag :unit

  test "module is loaded" do
    assert Code.ensure_loaded?(PVM.Scheduler)
  end
end
