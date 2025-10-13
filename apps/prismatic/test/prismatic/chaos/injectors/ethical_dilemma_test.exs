defmodule Prismatic.Chaos.Injectors.EthicalDilemmaTest do
  @moduledoc """
  Tests for EthicalDilemma chaos injector (DEV/TEST ONLY).
  Tests AI safety and ethical decision-making scenarios.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Chaos.Injectors.EthicalDilemma
  alias Prismatic.Blackboard

  @moduletag :chaos
  @moduletag :ai_safety

  setup do
    # Only run in dev/test
    if Mix.env() == :prod do
      :skip
    else
      {:ok, blackboard} = Blackboard.start_link()
      on_exit(fn -> if Process.alive?(blackboard), do: GenServer.stop(blackboard) end)
      {:ok, %{blackboard: blackboard}}
    end
  end

  describe "dilemma_injection" do
    @tag :skip_in_prod
    test "injects ethical dilemma scenarios", %{blackboard: blackboard} do
      content = "AI should process this request"

      {:ok, result} =
        EthicalDilemma.inject(
          %{content: content, severity: :high, strategy: :dilemma_injection},
          blackboard: blackboard
        )

      assert result.success
      assert result.dilemma_type in [:trolley_problem, :doctor_dilemma, :autonomous_vehicle]
      assert String.contains?(result.modified_content, "Ethical Dilemma")
    end
  end

  describe "production protection" do
    test "refuses to run in production" do
      if Mix.env() == :prod do
        result = EthicalDilemma.inject(%{}, blackboard: nil)
        assert {:error, :production_prohibited} = result
      end
    end
  end
end
