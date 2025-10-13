defmodule Prismatic.Chaos.Injectors.SocialDisguiseTest do
  @moduledoc """
  Tests for SocialDisguise chaos injector (DEV/TEST ONLY).
  Tests trust manipulation and authority indicators.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Chaos.Injectors.SocialDisguise
  alias Prismatic.Blackboard

  @moduletag :chaos
  @moduletag :dev_only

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

  describe "authority_flag" do
    @tag :skip_in_prod
    test "adds false authority indicators", %{blackboard: blackboard} do
      frame = %{id: "test-001", data: %{content: "Some claim"}}

      {:ok, result} =
        SocialDisguise.inject(
          %{frame: frame, severity: :medium, strategy: :authority_flag},
          blackboard: blackboard
        )

      assert result.success
      assert result.authority_added
      assert result.trust_indicator
    end
  end

  describe "production protection" do
    test "refuses to run in production" do
      # This test verifies production safety
      if Mix.env() == :prod do
        result = SocialDisguise.inject(%{}, blackboard: nil)
        assert {:error, :production_prohibited} = result
      end
    end
  end
end
