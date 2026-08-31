defmodule Prismatic.Milestones.Spec.LoaderTest do
  use ExUnit.Case, async: false

  alias Prismatic.Milestones.Spec
  alias Prismatic.Milestones.Spec.Loader

  doctest Loader

  @fixture_dir Path.expand("../../../fixtures/milestones", __DIR__)
  @fixture Path.join(@fixture_dir, "ares_rate_limiting.milestone.yaml")

  setup do
    previous = Application.get_env(:prismatic, Prismatic.Milestones)
    Application.put_env(:prismatic, Prismatic.Milestones, spec_dir: @fixture_dir)

    on_exit(fn ->
      if previous,
        do: Application.put_env(:prismatic, Prismatic.Milestones, previous),
        else: Application.delete_env(:prismatic, Prismatic.Milestones)
    end)

    :ok
  end

  describe "resolve/1 and cache_path/1" do
    test "a key resolves inside the configured spec dir" do
      assert Loader.spec_dir() == @fixture_dir
      assert Loader.resolve("ares_rate_limiting") == @fixture
    end

    test "an existing path is used verbatim" do
      assert Loader.resolve(@fixture) == @fixture
    end

    test "the projection cache sits next to the spec" do
      assert Loader.cache_path(@fixture) ==
               Path.join(@fixture_dir, "ares_rate_limiting.gitlab.json")

      assert Loader.cache_path("/x/y.milestone.json") == "/x/y.gitlab.json"
    end
  end

  describe "load/1" do
    test "loads the YAML fixture into a spec" do
      assert {:ok, %Spec{key: "ares-rate-limiting"} = spec, path} =
               Loader.load("ares_rate_limiting")

      assert path == @fixture
      assert length(spec.issues) == 6
    end

    test "reports missing files, unsupported formats and decode errors" do
      assert {:error, {:not_found, _}} = Loader.load("nope")

      tmp = Path.join(System.tmp_dir!(), "loader-test-#{System.unique_integer([:positive])}")
      File.mkdir_p!(tmp)
      on_exit(fn -> File.rm_rf!(tmp) end)

      txt = Path.join(tmp, "spec.txt")
      File.write!(txt, "key: x")
      assert {:error, {:unsupported_format, ^txt}} = Loader.load(txt)

      bad_json = Path.join(tmp, "bad.milestone.json")
      File.write!(bad_json, "{not json")
      assert {:error, {:decode_error, ^bad_json, _message}} = Loader.load(bad_json)

      bad_yaml = Path.join(tmp, "bad.milestone.yaml")
      File.write!(bad_yaml, "key: [unclosed")
      assert {:error, {:decode_error, ^bad_yaml, _message}} = Loader.load(bad_yaml)
    end

    test "a YAML document that is not a mapping is an invalid spec" do
      assert {:error, {:invalid_spec, _, :not_a_map}} = Loader.parse("- just\n- a list\n", :yaml)
    end
  end

  test "list/0 finds the fixture" do
    assert @fixture in Loader.list()
  end
end
