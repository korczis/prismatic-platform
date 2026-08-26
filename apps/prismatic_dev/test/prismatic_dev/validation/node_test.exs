defmodule Prismatic.Dev.Validation.NodeTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Validation.Node

  doctest Node

  describe "profile_rank/1" do
    test "orders the cumulative hierarchy fast < standard < merge < full" do
      ranks = Enum.map(Node.profiles(), &Node.profile_rank/1)
      assert ranks == Enum.sort(ranks)
      assert length(Enum.uniq(ranks)) == 4
    end
  end

  describe "in_profile?/2" do
    test "a fast node belongs to every profile" do
      node = build(:fast)

      for profile <- Node.profiles() do
        assert Node.in_profile?(node, profile)
      end
    end

    test "a full node belongs only to full" do
      node = build(:full)
      assert Node.in_profile?(node, :full)
      refute Node.in_profile?(node, :fast)
      refute Node.in_profile?(node, :standard)
      refute Node.in_profile?(node, :merge)
    end
  end

  describe "profiles/0" do
    test "is the closed profile set" do
      assert Node.profiles() == [:fast, :standard, :merge, :full]
    end
  end

  defp build(profile) do
    %Node{
      id: :probe,
      description: "probe",
      profile: profile,
      command: {:mix, ["help"]},
      class: :blocking
    }
  end
end
