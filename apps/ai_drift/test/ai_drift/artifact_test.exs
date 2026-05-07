defmodule AiDrift.ArtifactTest do
  use ExUnit.Case, async: true

  alias AiDrift.Test.GoldenData
  alias AiDrift.{Artifact, Policy}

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

    test "accepts dataset_hash option" do
      policy = make_policy()
      hash = "a1b2c3d4e5f6g7h8"
      assert {:ok, artifact} = Artifact.stamp(policy, dataset_hash: hash)
      assert artifact.dataset_hash == hash
    end

    test "dataset_hash defaults to nil" do
      policy = make_policy()
      assert {:ok, artifact} = Artifact.stamp(policy)
      assert is_nil(artifact.dataset_hash)
    end
  end

  describe "hash_observations/1" do
    test "produces deterministic 16-char hex string" do
      observations = [1.0, 2.0, 3.0, 4.0, 5.0]
      hash = Artifact.hash_observations(observations)
      assert is_binary(hash)
      assert String.length(hash) == 16
      assert String.match?(hash, ~r/^[0-9a-f]{16}$/)
    end

    test "same input produces same hash" do
      obs = [1.0, 2.5, 3.7]
      assert Artifact.hash_observations(obs) == Artifact.hash_observations(obs)
    end

    test "different input produces different hash" do
      obs_a = [1.0, 2.0, 3.0]
      obs_b = [1.0, 2.0, 3.1]
      refute Artifact.hash_observations(obs_a) == Artifact.hash_observations(obs_b)
    end

    test "handles empty list" do
      hash = Artifact.hash_observations([])
      assert is_binary(hash)
      assert String.length(hash) == 16
    end

    test "handles integer values" do
      hash = Artifact.hash_observations([1, 2, 3])
      assert is_binary(hash)
      assert String.length(hash) == 16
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

    test "includes dataset_hash in serialized map" do
      policy = make_policy()
      {:ok, artifact} = Artifact.stamp(policy, dataset_hash: "abcdef1234567890")
      map = Artifact.to_map(artifact)
      assert map.dataset_hash == "abcdef1234567890"
    end

    test "dataset_hash is nil when not provided" do
      policy = make_policy()
      {:ok, artifact} = Artifact.stamp(policy)
      map = Artifact.to_map(artifact)
      assert is_nil(map.dataset_hash)
    end
  end
end
