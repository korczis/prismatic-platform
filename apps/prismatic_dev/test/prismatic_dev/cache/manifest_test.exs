defmodule Prismatic.Dev.Cache.ManifestTest do
  use Prismatic.Dev.CacheCase, async: false
  use ExUnitProperties

  alias Prismatic.Dev.Cache.{Checksum, Manifest, Trust}

  defp valid_fields(key) do
    fields()
    |> Map.merge(%{
      kind: "beam-build-seed",
      key: key,
      payload: %{checksum: key(:payload), logical_bytes: 10, file_count: 1}
    })
  end

  describe "new/1 + validate/1" do
    test "fills host, pid and created_at and validates" do
      m = Manifest.new(valid_fields(key(:m)))
      assert m.producer.host != ""
      assert m.producer.pid == System.pid()
      assert {:ok, _, _} = DateTime.from_iso8601(m.producer.created_at)
      assert {:ok, ^m} = Manifest.validate(m)
    end

    test "seed.fingerprint_version is optional, kept through JSON, and never empty (#2077)" do
      seed = %{build_dir: "/b/_build/dev", build_seed_key: key(:bsk), project_fingerprint: "p"}

      versioned =
        valid_fields(key(:v)) |> Map.put(:seed, Map.put(seed, :fingerprint_version, "2"))

      assert {:ok, m} = versioned |> Manifest.new() |> Manifest.validate()
      assert {:ok, decoded} = m |> Manifest.encode() |> Manifest.decode()
      assert decoded.seed.fingerprint_version == "2"

      assert {:ok, legacy} =
               valid_fields(key(:l))
               |> Map.put(:seed, seed)
               |> Manifest.new()
               |> Manifest.validate()

      refute Map.has_key?(legacy.seed, :fingerprint_version)

      assert {:error, {:invalid_string, :fingerprint_version, ""}} =
               valid_fields(key(:e))
               |> Map.put(:seed, Map.put(seed, :fingerprint_version, ""))
               |> Manifest.new()
               |> Manifest.validate()
    end

    test "rejects unknown schema, bad keys, missing fields, unknown levels" do
      base = valid_fields(key(:r))

      assert {:error, {:unknown_schema, 2}} =
               base |> Map.put(:schema, 2) |> Manifest.new() |> Manifest.validate()

      assert {:error, {:invalid_key, "ZZ"}} =
               base |> Map.put(:key, "ZZ") |> Manifest.new() |> Manifest.validate()

      assert {:error, {:missing, [:source, :tree]}} =
               base |> put_in([:source, :tree], "") |> Manifest.new() |> Manifest.validate()

      assert {:error, {:unknown_validation_level, "x"}} =
               base
               |> put_in([:producer, :validation_level], "x")
               |> Manifest.new()
               |> Manifest.validate()

      assert {:error, {:unknown_context, "laptop"}} =
               base
               |> put_in([:producer, :context], "laptop")
               |> Manifest.new()
               |> Manifest.validate()

      assert {:error, {:invalid_checksum, "abc"}} =
               base
               |> put_in([:payload, :checksum], "abc")
               |> Manifest.new()
               |> Manifest.validate()

      assert {:error, {:invalid_integer, [:payload, :file_count], -1}} =
               base
               |> put_in([:payload, :file_count], -1)
               |> Manifest.new()
               |> Manifest.validate()
    end

    test "rejects .. anywhere, absolute kind, and strings over 4 KiB" do
      base = valid_fields(key(:p))

      assert {:error, {:dotdot_forbidden, [:source, :repository]}} =
               base
               |> put_in([:source, :repository], "repo/../../etc")
               |> Manifest.new()
               |> Manifest.validate()

      assert {:error, {:invalid_kind, "/abs"}} =
               base |> Map.put(:kind, "/abs") |> Manifest.new() |> Manifest.validate()

      assert {:error, {:string_too_long, [:source, :repository], 4097}} =
               base
               |> put_in([:source, :repository], String.duplicate("a", 4097))
               |> Manifest.new()
               |> Manifest.validate()
    end

    test "decode rejects non-objects and invalid JSON" do
      assert {:error, {:not_an_object, [1]}} = Manifest.decode("[1]")
      assert {:error, {:json, _}} = Manifest.decode("{")
      assert {:error, {:invalid_kind, nil}} = Manifest.decode("{}")
    end
  end

  describe "properties" do
    property "encode/decode round-trips every valid manifest" do
      check all(
              key <- StreamData.string(?a..?f, length: 64) |> StreamData.map(&String.downcase/1),
              hex <- StreamData.string(Enum.concat(?a..?f, ?0..?9), length: 64),
              repo <- StreamData.string(:alphanumeric, min_length: 1, max_length: 64),
              level <- StreamData.member_of(Trust.levels()),
              context <- StreamData.member_of(~w(local ci)),
              bytes <- StreamData.non_negative_integer(),
              files <- StreamData.non_negative_integer()
            ) do
        m =
          Manifest.new(%{
            kind: "beam-build-seed",
            key: key,
            source: %{repository: repo, base_sha: hex, tree: hex},
            environment: %{
              mix_env: "test",
              toolchain_fingerprint: hex,
              dependency_fingerprint: hex,
              compile_config_fingerprint: hex
            },
            producer: %{context: context, validation_level: level},
            payload: %{checksum: hex, logical_bytes: bytes, file_count: files}
          })

        assert {:ok, ^m} = Manifest.validate(m)
        assert {:ok, decoded} = m |> Manifest.encode() |> Manifest.decode()
        assert decoded == m
      end
    end

    property "checksum is deterministic and sensitive to content, path, and mode",
             %{tmp_dir: tmp} do
      check all(
              files <-
                StreamData.map_of(
                  StreamData.string([?a..?z, ?0..?9], min_length: 1, max_length: 8),
                  StreamData.binary(max_length: 64),
                  min_length: 1,
                  max_length: 6
                ),
              max_runs: 25
            ) do
        name = :crypto.strong_rand_bytes(4) |> Base.encode16()
        dir = fixture_tree(tmp, "p-" <> name, files)
        [{first, content} | _] = Enum.sort(files)
        path = Path.join(dir, first)
        File.chmod!(path, 0o644)

        {:ok, %{checksum: c1, file_count: n}} = Checksum.compute(dir)
        {:ok, %{checksum: c2}} = Checksum.compute(dir)
        assert c1 == c2
        assert n == map_size(files)

        File.write!(path, content <> "!")
        {:ok, %{checksum: c3}} = Checksum.compute(dir)
        assert c3 != c1

        File.write!(path, content)
        File.chmod!(path, 0o755)
        {:ok, %{checksum: c4}} = Checksum.compute(dir)
        assert c4 != c1

        File.chmod!(path, 0o644)
        File.rename!(path, path <> "-moved")
        {:ok, %{checksum: c5}} = Checksum.compute(dir)
        assert c5 != c1
        File.rm_rf!(dir)
      end
    end
  end
end
