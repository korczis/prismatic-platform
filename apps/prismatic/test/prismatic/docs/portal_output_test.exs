defmodule Prismatic.Docs.PortalOutputTest do
  @moduledoc """
  Direct unit coverage for `Prismatic.Docs.PortalOutput`, the pure
  required-artifact validator shared by `mix prismatic.docs.build` and
  `mix prismatic.docs.verify`.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Docs.PortalOutput

  setup do
    dir =
      Path.join(
        System.tmp_dir!(),
        "prismatic_portal_output_test_#{System.unique_integer([:positive, :monotonic])}"
      )

    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)

    {:ok, dir: dir}
  end

  describe "doc_dir/0" do
    test "resolves to <cwd>/doc" do
      assert PortalOutput.doc_dir() == Path.join(File.cwd!(), "doc")
    end
  end

  describe "validate/1" do
    test "returns {:error, missing} for a nonexistent directory", %{dir: dir} do
      missing_dir = Path.join(dir, "does_not_exist")

      assert {:error, missing} = PortalOutput.validate(missing_dir)
      assert length(missing) > 0
    end

    test "returns {:ok, _} once index.html, a module page, and dist assets exist", %{dir: dir} do
      write_minimal_fixture(dir)

      assert {:ok, %{dir: ^dir}} = PortalOutput.validate(dir)
    end

    test "excludes index/404/search from counting as a module page", %{dir: dir} do
      File.write!(Path.join(dir, "index.html"), "<html></html>")
      File.write!(Path.join(dir, "404.html"), "<html></html>")
      File.write!(Path.join(dir, "search.html"), "<html></html>")
      write_dist_assets(dir)

      assert {:error, missing} = PortalOutput.validate(dir)
      assert Enum.any?(missing, &String.contains?(&1, "module page"))
    end
  end

  defp write_minimal_fixture(dir) do
    File.write!(Path.join(dir, "index.html"), "<html></html>")
    File.write!(Path.join(dir, "Prismatic.Example.html"), "<html></html>")
    write_dist_assets(dir)
  end

  defp write_dist_assets(dir) do
    dist_dir = Path.join(dir, "dist")
    File.mkdir_p!(dist_dir)
    File.write!(Path.join(dist_dir, "search_data-DEADBEEF.js"), "export default [];")
    File.write!(Path.join(dist_dir, "sidebar_items-DEADBEEF.js"), "export default [];")
    File.write!(Path.join(dist_dir, "app-DEADBEEF.css"), "body {}")
    File.write!(Path.join(dist_dir, "app-DEADBEEF.js"), "console.log(1);")
  end
end
