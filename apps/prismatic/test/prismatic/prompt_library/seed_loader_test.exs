defmodule Prismatic.PromptLibrary.SeedLoaderTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.SeedLoader

  @expected_seed_count 20

  # The 15 valid variable-schema types, mirrored literally from
  # Prismatic.PromptLibrary.Version.variable_types/0 so this test is an
  # independent check on the authored seed content, not a self-referential one.
  @valid_types ~w(
    string text integer float decimal boolean enum list map json
    date datetime uuid url email
  )

  @template_fields ~w(system_template developer_template user_template assistant_prefill_template)
  @var_regex ~r/\{\{\s*([a-zA-Z_][a-zA-Z0-9_]*)\s*\}\}/

  describe "list_seed_files/0" do
    test "finds exactly #{@expected_seed_count} seed files" do
      files = SeedLoader.list_seed_files()
      assert length(files) == @expected_seed_count
      assert Enum.all?(files, &String.ends_with?(&1, ".json"))
      # Sorted + unique.
      assert files == Enum.sort(files)
      assert files == Enum.uniq(files)
    end
  end

  describe "load_seed_file/1 over the real corpus" do
    test "every seed file parses and satisfies the content invariants" do
      files = SeedLoader.list_seed_files()
      assert length(files) == @expected_seed_count

      for path <- files do
        slug = path |> Path.basename(".json")

        assert {:ok, %{definition: definition, version: version}} =
                 SeedLoader.load_seed_file(path),
               "expected #{slug} to parse"

        # definition.slug matches the filename
        assert definition["slug"] == slug,
               "slug mismatch in #{slug}: got #{inspect(definition["slug"])}"

        # variable_schema has >= 2 keys, each with a valid "type"
        schema = version["variable_schema"] || %{}
        assert map_size(schema) >= 2, "#{slug} must declare >= 2 variables"

        for {name, spec} <- schema do
          assert is_map(spec), "#{slug} var #{name} spec must be a map"

          assert spec["type"] in @valid_types,
                 "#{slug} var #{name} has invalid type #{inspect(spec["type"])}"
        end

        declared = schema |> Map.keys() |> MapSet.new()

        # Every {{var}} referenced in any template field must be declared.
        for field <- @template_fields, is_binary(version[field]) do
          @var_regex
          |> Regex.scan(version[field], capture: :all_but_first)
          |> List.flatten()
          |> Enum.each(fn used ->
            assert MapSet.member?(declared, used),
                   "#{slug}.#{field} references undeclared variable #{inspect(used)}"
          end)
        end

        # examples non-empty
        assert is_list(version["examples"]) and version["examples"] != [],
               "#{slug} must have at least one example"

        # output_contract key present (may legitimately be a plain_text/json/etc. map)
        assert Map.has_key?(version, "output_contract"),
               "#{slug} must carry an output_contract key"
      end
    end

    test "folds intended_use / non_goals into changelog and drops the sibling keys" do
      path = seed_path("ir-generate-workflow")
      assert {:ok, %{version: version}} = SeedLoader.load_seed_file(path)

      assert version["changelog"] =~ "Intended use:"
      assert version["changelog"] =~ "Non-goals:"
      refute Map.has_key?(version, "intended_use")
      refute Map.has_key?(version, "non_goals")
    end

    test "returns {:error, _} on malformed JSON without raising" do
      path = write_tmp("bad-seed.json", "{ this is : not valid json ]")
      assert {:error, {:invalid_json, _msg}} = SeedLoader.load_seed_file(path)
    after
      cleanup_tmp()
    end

    test "returns {:error, _} when the top-level shape is wrong" do
      path = write_tmp("shapeless.json", ~s({"definition": {"slug": "x"}}))
      assert {:error, {:invalid_shape, _msg}} = SeedLoader.load_seed_file(path)
    after
      cleanup_tmp()
    end
  end

  describe "load_all/1" do
    test "with an all-succeeding create_fn: created == 20, skipped == 0, errors == []" do
      create_fn = fn definition, version ->
        assert is_map(definition) and is_map(version)
        {:ok, {definition["slug"], version["version"]}}
      end

      assert {:ok, result} = SeedLoader.load_all(create_fn: create_fn)
      assert result.created == @expected_seed_count
      assert result.skipped == 0
      assert result.parsed == @expected_seed_count
      assert result.errors == []
      refute result.dry_run?
    end

    test "conflict-shaped returns count as skipped, not errors" do
      # Skip the first two files (by slug) with different conflict shapes.
      slugs = seed_slugs()
      [skip_a, skip_b | _] = slugs

      create_fn = fn definition, _version ->
        case definition["slug"] do
          ^skip_a -> {:error, %{code: :conflict}}
          ^skip_b -> {:error, "slug has already been taken"}
          _ -> {:ok, :created}
        end
      end

      assert {:ok, result} = SeedLoader.load_all(create_fn: create_fn)
      assert result.skipped == 2
      assert result.created == @expected_seed_count - 2
      assert result.errors == []
    end

    test "a genuine error lands in errors with file context; other files still process" do
      slugs = seed_slugs()
      [boom | _] = slugs

      create_fn = fn definition, _version ->
        if definition["slug"] == boom do
          {:error, :database_unavailable}
        else
          {:ok, :created}
        end
      end

      assert {:ok, result} = SeedLoader.load_all(create_fn: create_fn)
      assert result.created == @expected_seed_count - 1
      assert result.skipped == 0
      assert [%{file: file, reason: :database_unavailable}] = result.errors
      assert Path.basename(file) == "#{boom}.json"
    end

    test "default no-op sink: dry-run reports parsed counts and does not require create_fn" do
      assert {:ok, result} = SeedLoader.load_all()
      assert result.dry_run?
      assert result.created == 0
      assert result.skipped == 0
      assert result.parsed == @expected_seed_count
      assert result.errors == []
    end
  end

  describe "conflict?/1" do
    test "recognizes documented and permissive conflict shapes" do
      assert SeedLoader.conflict?({:error, %{code: :conflict}})
      assert SeedLoader.conflict?({:error, :conflict})
      assert SeedLoader.conflict?({:error, :already_exists})
      assert SeedLoader.conflict?({:error, "slug has already been taken"})
      assert SeedLoader.conflict?({:error, %{message: "Duplicate key value"}})
      refute SeedLoader.conflict?({:error, :database_unavailable})
      refute SeedLoader.conflict?({:error, %{code: :timeout}})
      refute SeedLoader.conflict?(:whatever)
    end
  end

  # --- helpers ---

  defp seed_path(slug), do: Path.join(SeedLoader.seeds_dir(), "#{slug}.json")

  defp seed_slugs do
    SeedLoader.list_seed_files()
    |> Enum.map(&Path.basename(&1, ".json"))
  end

  defp tmp_dir, do: Path.join(System.tmp_dir!(), "prompt_library_seed_loader_test")

  defp write_tmp(name, contents) do
    dir = tmp_dir()
    File.mkdir_p!(dir)
    path = Path.join(dir, name)
    File.write!(path, contents)
    path
  end

  defp cleanup_tmp, do: File.rm_rf!(tmp_dir())
end
