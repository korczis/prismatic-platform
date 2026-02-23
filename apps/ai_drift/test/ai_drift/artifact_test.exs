defmodule AiDrift.ArtifactTest do
  use ExUnit.Case, async: true

  alias AiDrift.{Artifact, Policy}
  alias AiDrift.Test.GoldenData

  defp make_policy do
    {:ok, policy} = Policy.new(GoldenData.default_policy_attrs())
    policy
  end

  describe "stamp/2" do
    test "creates artifact with all fields" do
      policy = make_policy()
      assert {:ok, artifact} = Artifact.stamp(policy)
      assert artifact.policy_version == policy.version
      assert %DateTime{} = artifact.timestamp
      assert is_binary(artifact.config_hash)
      assert String.length(artifact.config_hash) == 12
    end

    test "accepts custom commit_sha" do
      policy = make_policy()
      assert {:ok, artifact} = Artifact.stamp(policy, commit_sha: "abc1234")
      assert artifact.commit_sha == "abc1234"
    end

    test "accepts custom config_hash" do
      policy = make_policy()
      assert {:ok, artifact} = Artifact.stamp(policy, config_hash: "custom_hash")
      assert artifact.config_hash == "custom_hash"
    end
  end

  describe "to_map/1" do
    test "serializes to JSON-compatible map" do
      policy = make_policy()
      {:ok, artifact} = Artifact.stamp(policy, commit_sha: "abc1234")
      map = Artifact.to_map(artifact)

      assert is_map(map)
      assert map.commit_sha == "abc1234"
      assert is_binary(map.timestamp)
      assert is_binary(map.config_hash)
      assert map.policy_version == policy.version
    end
  end
end
