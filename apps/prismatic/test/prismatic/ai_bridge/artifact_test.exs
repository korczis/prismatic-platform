defmodule Prismatic.AIBridge.ArtifactTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Artifact

  doctest Prismatic.AIBridge.Artifact

  test "hash verifies and detects tampering" do
    a = Artifact.new(:patch, "changes.diff", "content")
    assert Artifact.verify(a, "content")
    refute Artifact.verify(a, "content!")
    assert a.size_bytes == 7
  end

  describe "from_payload/2" do
    test "normalises a provider entry into atom-keyed struct fields" do
      # The provider reports an artifact it holds; storing its raw string-keyed
      # map made EvidencePackage's Map.take(&1, [:id, :kind, ...]) return %{}
      # for every artifact, so the evidence chain looked populated but was empty.
      a =
        Artifact.from_payload(%{
          "kind" => "patch",
          "name" => "changes.diff",
          "sha256" => "deadbeef"
        })

      assert a.kind == :patch
      assert a.name == "changes.diff"
      assert a.sha256 == "deadbeef"
      assert Map.take(a, [:id, :kind, :name, :sha256]) |> map_size() == 4
    end

    test "records the provider's hash as claimed rather than computing one" do
      a = Artifact.from_payload(%{"kind" => "patch", "name" => "p", "sha256" => "claimed"})

      assert a.sha256 == "claimed"
      assert a.size_bytes == 0
      assert a.storage_backend == :provider
      # The claim is still checkable the moment content arrives.
      refute Artifact.verify(a, "whatever the provider actually had")
    end

    test "an unrecognised kind becomes :unknown and does not mint an atom" do
      # Provider payloads are remote input; String.to_atom/1 on them is an
      # unbounded atom table.
      a = Artifact.from_payload(%{"kind" => "definitely_not_a_kind_#{System.unique_integer()}"})
      assert a.kind == :unknown
    end

    test "a missing name falls back rather than raising" do
      a = Artifact.from_payload(%{"kind" => "patch"})
      assert a.name == "unnamed"
    end

    test "mission_id is carried from the caller, not the payload" do
      a = Artifact.from_payload(%{"kind" => "patch", "name" => "p"}, mission_id: "m-1")
      assert a.mission_id == "m-1"
    end
  end

  test "identical content hashes identically, different content does not" do
    a = Artifact.new(:patch, "a.diff", "same")
    b = Artifact.new(:patch, "b.diff", "same")
    c = Artifact.new(:patch, "c.diff", "other")

    assert a.sha256 == b.sha256
    refute a.sha256 == c.sha256
  end
end
