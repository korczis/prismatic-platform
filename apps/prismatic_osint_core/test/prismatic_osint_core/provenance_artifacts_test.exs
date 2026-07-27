defmodule PrismaticOsintCore.ProvenanceArtifactsTest do
  # async: false - mutates the :prismatic_osint_core, :repo application env.
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.ProvenanceArtifacts
  alias PrismaticOsintCore.Schemas.ProvenanceArtifact
  alias PrismaticOsintCore.Testing.ProvenanceStubRepo

  @hash_format ~r/^[a-f0-9]{64}$/

  setup do
    original_repo = Application.get_env(:prismatic_osint_core, :repo)

    case ProvenanceStubRepo.start_link() do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
    end

    ProvenanceStubRepo.reset()
    Application.put_env(:prismatic_osint_core, :repo, ProvenanceStubRepo)

    on_exit(fn ->
      Application.put_env(:prismatic_osint_core, :repo, original_repo)
    end)

    :ok
  end

  defp valid_attrs(raw_data) do
    %{
      raw_data: raw_data,
      source_id: "czech-ares",
      request_fingerprint:
        ProvenanceArtifacts.compute_request_fingerprint("czech-ares", "Navigara", %{}),
      fetched_at: DateTime.utc_now()
    }
  end

  describe "compute_content_hash/1" do
    test "produces a lowercase 64-hex sha256 digest" do
      assert {:ok, hash} = ProvenanceArtifacts.compute_content_hash(%{"a" => 1})
      assert Regex.match?(@hash_format, hash)
    end

    test "is stable across atom vs string keys" do
      {:ok, atom_hash} = ProvenanceArtifacts.compute_content_hash(%{name: "ACME", ico: "123"})

      {:ok, string_hash} =
        ProvenanceArtifacts.compute_content_hash(%{"name" => "ACME", "ico" => "123"})

      assert atom_hash == string_hash
    end

    test "is independent of map key insertion order" do
      {:ok, hash_a} =
        ProvenanceArtifacts.compute_content_hash(%{
          "b" => 2,
          "a" => 1,
          "nested" => %{"y" => 2, "x" => 1}
        })

      {:ok, hash_b} =
        ProvenanceArtifacts.compute_content_hash(%{
          "a" => 1,
          "nested" => %{"x" => 1, "y" => 2},
          "b" => 2
        })

      assert hash_a == hash_b
    end

    test "differs for different payloads" do
      {:ok, hash_a} = ProvenanceArtifacts.compute_content_hash(%{"a" => 1})
      {:ok, hash_b} = ProvenanceArtifacts.compute_content_hash(%{"a" => 2})

      refute hash_a == hash_b
    end

    test "accepts binary and list payloads via wrapping" do
      assert {:ok, binary_hash} = ProvenanceArtifacts.compute_content_hash("raw body")

      assert {:ok, wrapped_hash} =
               ProvenanceArtifacts.compute_content_hash(%{"raw" => "raw body"})

      assert binary_hash == wrapped_hash

      assert {:ok, list_hash} = ProvenanceArtifacts.compute_content_hash([1, 2, 3])
      assert {:ok, items_hash} = ProvenanceArtifacts.compute_content_hash(%{"items" => [1, 2, 3]})
      assert list_hash == items_hash
    end

    test "rejects non-payload types" do
      assert {:error, :invalid_raw_data} = ProvenanceArtifacts.compute_content_hash(42)
      assert {:error, :invalid_raw_data} = ProvenanceArtifacts.compute_content_hash(nil)
    end

    test "rejects payloads that cannot be JSON-encoded" do
      assert {:error, :unencodable_raw_data} =
               ProvenanceArtifacts.compute_content_hash(%{"pair" => {:a, 1}})
    end
  end

  describe "compute_request_fingerprint/3" do
    test "is deterministic and within contract length bounds" do
      fp_a = ProvenanceArtifacts.compute_request_fingerprint("tool", "query", %{"a" => 1})
      fp_b = ProvenanceArtifacts.compute_request_fingerprint("tool", "query", %{"a" => 1})

      assert fp_a == fp_b
      assert String.length(fp_a) == 32
      assert Regex.match?(~r/^[a-f0-9]{32}$/, fp_a)
    end

    test "changes when request identity changes" do
      fp_a = ProvenanceArtifacts.compute_request_fingerprint("tool", "query", %{"a" => 1})
      fp_b = ProvenanceArtifacts.compute_request_fingerprint("tool", "query", %{"a" => 2})
      fp_c = ProvenanceArtifacts.compute_request_fingerprint("tool", "other", %{"a" => 1})

      refute fp_a == fp_b
      refute fp_a == fp_c
    end
  end

  describe "create_from_raw/1" do
    test "creates an artifact with computed content hash" do
      attrs = valid_attrs(%{"company" => "ACME", "status" => "active"})

      assert {:ok, %ProvenanceArtifact{} = artifact} = ProvenanceArtifacts.create_from_raw(attrs)
      assert Regex.match?(@hash_format, artifact.content_hash)
      assert artifact.raw_data == %{"company" => "ACME", "status" => "active"}
      assert artifact.source_id == "czech-ares"
      assert is_binary(artifact.id)

      assert {:ok, expected_hash} =
               ProvenanceArtifacts.compute_content_hash(%{
                 "company" => "ACME",
                 "status" => "active"
               })

      assert artifact.content_hash == expected_hash
    end

    test "is idempotent on content hash - returns the existing artifact" do
      attrs = valid_attrs(%{"company" => "ACME"})

      assert {:ok, first} = ProvenanceArtifacts.create_from_raw(attrs)
      assert {:ok, second} = ProvenanceArtifacts.create_from_raw(attrs)

      assert first.id == second.id
      assert length(ProvenanceStubRepo.artifacts()) == 1
    end

    test "resolves a concurrent-insert unique violation by fetching the winner" do
      attrs = valid_attrs(%{"company" => "RACE"})
      assert {:ok, existing} = ProvenanceArtifacts.create_from_raw(attrs)

      # Simulate the race: the pre-insert lookup misses, the insert hits the
      # unique constraint, the fallback lookup returns the winner.
      ProvenanceStubRepo.set_suppress_get_by_once()

      assert {:ok, resolved} = ProvenanceArtifacts.create_from_raw(attrs)
      assert resolved.id == existing.id
      assert length(ProvenanceStubRepo.artifacts()) == 1
    end

    test "normalizes atom-keyed payloads to string keys" do
      assert {:ok, artifact} =
               ProvenanceArtifacts.create_from_raw(valid_attrs(%{company: "ACME"}))

      assert artifact.raw_data == %{"company" => "ACME"}
    end

    test "rejects invalid raw payloads" do
      assert {:error, :invalid_raw_data} = ProvenanceArtifacts.create_from_raw(valid_attrs(42))

      assert {:error, :unencodable_raw_data} =
               ProvenanceArtifacts.create_from_raw(valid_attrs(%{"pair" => {:a, 1}}))
    end

    test "returns changeset error for invalid metadata attrs" do
      attrs = %{valid_attrs(%{"a" => 1}) | request_fingerprint: "short"}

      assert {:error, %Ecto.Changeset{} = changeset} = ProvenanceArtifacts.create_from_raw(attrs)

      assert {:request_fingerprint, _error} =
               List.keyfind(changeset.errors, :request_fingerprint, 0)
    end

    test "returns repo_unavailable when no repo is configured" do
      Application.put_env(:prismatic_osint_core, :repo, nil)

      assert {:error, :repo_unavailable} =
               ProvenanceArtifacts.create_from_raw(valid_attrs(%{"a" => 1}))
    end
  end

  describe "get_by_hash/1" do
    test "returns the stored artifact" do
      assert {:ok, artifact} = ProvenanceArtifacts.create_from_raw(valid_attrs(%{"a" => 1}))
      assert {:ok, fetched} = ProvenanceArtifacts.get_by_hash(artifact.content_hash)
      assert fetched.id == artifact.id
    end

    test "returns not_found for an unknown hash" do
      unknown = String.duplicate("ab", 32)
      assert {:error, :not_found} = ProvenanceArtifacts.get_by_hash(unknown)
    end

    test "rejects malformed hashes" do
      assert {:error, :invalid_hash} = ProvenanceArtifacts.get_by_hash("not-a-hash")
      assert {:error, :invalid_hash} = ProvenanceArtifacts.get_by_hash(String.duplicate("G", 64))
      assert {:error, :invalid_hash} = ProvenanceArtifacts.get_by_hash(nil)
    end

    test "returns repo_unavailable when no repo is configured" do
      Application.put_env(:prismatic_osint_core, :repo, nil)

      assert {:error, :repo_unavailable} =
               ProvenanceArtifacts.get_by_hash(String.duplicate("ab", 32))
    end
  end

  describe "verify_integrity/1" do
    test "passes for an untampered artifact" do
      assert {:ok, artifact} =
               ProvenanceArtifacts.create_from_raw(valid_attrs(%{"company" => "ACME"}))

      assert :ok = ProvenanceArtifacts.verify_integrity(artifact)
    end

    test "detects tampered raw_data" do
      assert {:ok, artifact} =
               ProvenanceArtifacts.create_from_raw(valid_attrs(%{"company" => "ACME"}))

      tampered = %{artifact | raw_data: %{"company" => "EVIL CORP"}}

      assert {:error, :hash_mismatch} = ProvenanceArtifacts.verify_integrity(tampered)
    end

    test "detects a tampered content_hash" do
      assert {:ok, artifact} =
               ProvenanceArtifacts.create_from_raw(valid_attrs(%{"company" => "ACME"}))

      forged = %{artifact | content_hash: String.duplicate("00", 32)}

      assert {:error, :hash_mismatch} = ProvenanceArtifacts.verify_integrity(forged)
    end
  end

  describe "ProvenanceArtifact.changeset/2 (contract conformance)" do
    test "rejects a non-64-hex content hash" do
      attrs =
        valid_attrs(%{"a" => 1})
        |> Map.merge(%{content_hash: "UPPERCASE-AND-SHORT"})

      changeset = ProvenanceArtifact.changeset(%ProvenanceArtifact{}, attrs)

      refute changeset.valid?
      assert {:content_hash, _error} = List.keyfind(changeset.errors, :content_hash, 0)
    end

    test "requires the contract's mandatory fields" do
      changeset = ProvenanceArtifact.changeset(%ProvenanceArtifact{}, %{})

      refute changeset.valid?

      missing = Keyword.keys(changeset.errors)

      for field <- [:content_hash, :raw_data, :request_fingerprint, :source_id, :fetched_at] do
        assert field in missing
      end
    end

    test "accepts a fully valid artifact" do
      {:ok, hash} = ProvenanceArtifacts.compute_content_hash(%{"a" => 1})

      attrs =
        valid_attrs(%{"a" => 1})
        |> Map.merge(%{content_hash: hash, http_status: 200, source_url: "https://example.com"})

      changeset = ProvenanceArtifact.changeset(%ProvenanceArtifact{}, attrs)
      assert changeset.valid?
    end
  end
end
