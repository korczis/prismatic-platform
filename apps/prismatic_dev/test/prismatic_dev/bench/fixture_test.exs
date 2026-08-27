defmodule Prismatic.Dev.Bench.FixtureTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Bench.Fixture

  doctest Fixture

  describe "apply_edit/2 and revert/1" do
    @tag :tmp_dir
    test "appends the marker line and restores the exact bytes", %{tmp_dir: tmp} do
      path = Path.join(tmp, "leaf.ex")
      original = "defmodule Leaf do\nend\n"
      File.write!(path, original)

      assert {:ok, handle} = Fixture.apply_edit(path, "bench-C-0001")
      assert File.read!(path) == original <> "# bench-C-0001\n"
      assert Fixture.applied?(handle)

      assert :ok = Fixture.revert(handle)
      assert File.read!(path) == original
      refute Fixture.applied?(handle)
    end

    @tag :tmp_dir
    test "works on a dirty tree: unrelated local edits survive", %{tmp_dir: tmp} do
      path = Path.join(tmp, "dirty.ex")
      dirty = "# local uncommitted change\ndefmodule Dirty do\nend\n"
      File.write!(path, dirty)

      {:ok, handle} = Fixture.apply_edit(path, "bench-D-0002")
      :ok = Fixture.revert(handle)
      assert File.read!(path) == dirty
    end

    @tag :tmp_dir
    test "adds a newline guard when the file lacks a trailing newline", %{tmp_dir: tmp} do
      path = Path.join(tmp, "noeol.exs")
      File.write!(path, "x = 1")

      {:ok, handle} = Fixture.apply_edit(path, "bench-E-0003")
      assert File.read!(path) == "x = 1\n# bench-E-0003\n"
      :ok = Fixture.revert(handle)
      assert File.read!(path) == "x = 1"
    end

    @tag :tmp_dir
    test "uses an HTML comment for heex", %{tmp_dir: tmp} do
      path = Path.join(tmp, "app.html.heex")
      File.write!(path, "<main></main>\n")

      {:ok, handle} = Fixture.apply_edit(path, "bench-F-0004")
      assert File.read!(path) == "<main></main>\n<!-- bench-F-0004 -->\n"
      :ok = Fixture.revert(handle)
    end

    test "fails cleanly for a missing file" do
      assert {:error, message} = Fixture.apply_edit("/nonexistent/bench/file.ex", "m")
      assert message =~ "cannot read fixture"
    end
  end

  describe "with_fixture/3" do
    @tag :tmp_dir
    test "reverts after the function returns", %{tmp_dir: tmp} do
      path = Path.join(tmp, "w.ex")
      File.write!(path, "a\n")

      assert {:ok, :done} =
               Fixture.with_fixture(path, "bench-C-0005", fn handle ->
                 assert Fixture.applied?(handle)
                 :done
               end)

      assert File.read!(path) == "a\n"
    end

    @tag :tmp_dir
    test "reverts even when the function raises", %{tmp_dir: tmp} do
      path = Path.join(tmp, "r.ex")
      File.write!(path, "b\n")

      assert_raise RuntimeError, "boom", fn ->
        Fixture.with_fixture(path, "bench-C-0006", fn _ -> raise "boom" end)
      end

      assert File.read!(path) == "b\n"
    end

    test "propagates the apply error" do
      assert {:error, _} = Fixture.with_fixture("/nonexistent/x.ex", "m", fn _ -> :never end)
    end
  end

  test "marker/1 is unique per call and carries the label" do
    a = Fixture.marker("C")
    b = Fixture.marker("C")
    assert a != b
    assert String.starts_with?(a, "bench-C-")
  end
end
