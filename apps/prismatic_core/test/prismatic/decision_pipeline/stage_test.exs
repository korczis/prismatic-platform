defmodule Prismatic.DecisionPipeline.StageTest do
  use ExUnit.Case, async: true

  alias Prismatic.DecisionPipeline.Stage

  defmodule SampleStage do
    @behaviour Stage

    @impl true
    def name, do: :sample

    @impl true
    def run(decision, _opts), do: {:ok, decision}
  end

  test "behaviour is defined and implementable" do
    assert SampleStage.name() == :sample
    decision = Prismatic.Decision.new(%{})
    assert {:ok, ^decision} = SampleStage.run(decision, [])
  end

  test "behaviour module exposes the expected callbacks" do
    callbacks = Stage.behaviour_info(:callbacks)
    assert {:name, 0} in callbacks
    assert {:run, 2} in callbacks
  end
end
