defmodule Mix.Tasks.Prismatic.Docs.VerifyTest do
  @moduledoc """
  Regression coverage for `Prismatic.Docs.PortalOutput`'s required-artifact
  validation, which backs both `mix prismatic.docs.verify` and the
  post-generation validation step inside `mix prismatic.docs.build`
  (`Prismatic.Docs.PortalBuild`).

  `Mix.Tasks.Prismatic.Docs.Verify.run/1` itself calls `System.halt/1` on
  every path (0 on success, 1 on missing artifacts, 2 on unexpected error),
  so the task cannot be exercised directly inside ExUnit without killing the
  test VM. Instead, this pins the pure `Prismatic.Docs.PortalOutput.validate/1`
  contract the task depends on, against on-disk fixture directories shaped
  like real ExDoc 0.40.x HTML output (`index.html`, module `.html` pages,
  hashed `dist/search_data-*.js` / `dist/sidebar_items-*.js`, and
  `dist/*.css` / `dist/*.js` assets).
  """
  use ExUnit.Case, async: true

  alias Prismatic.Docs.PortalOutput

  setup do
    dir =
      Path.join(
        System.tmp_dir!(),
        "prismatic_docs_verify_test_#{System.unique_integer([:positive, :monotonic])}"
      )

    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)

    {:ok, dir: dir}
  end

  describe "module loaded" do
    test "Mix.Tasks.Prismatic.Docs.Verify is loaded" do
      assert Code.ensure_loaded?(Mix.Tasks.Prismatic.Docs.Verify)
    end

    test "Prismatic.Docs.PortalOutput is loaded" do
      assert Code.ensure_loaded?(Prismatic.Docs.PortalOutput)
    end
  end

  describe "doc_dir/0" do
    test "resolves to <cwd>/doc" do
      assert PortalOutput.doc_dir() == Path.join(File.cwd!(), "doc")
    end
  end

  describe "validate/1 with a complete ExDoc-shaped fixture" do
    test "returns {:ok, _} when every required artifact is present", %{dir: dir} do
      build_complete_fixture(dir)

      assert {:ok, %{dir: ^dir}} = PortalOutput.validate(dir)
    end
  end

  describe "validate/1 against incomplete output" do
    test "reports a missing index.html", %{dir: dir} do
      build_complete_fixture(dir)
      File.rm!(Path.join(dir, "index.html"))

      assert {:error, missing} = PortalOutput.validate(dir)
      assert Enum.any?(missing, &String.contains?(&1, "index.html"))
    end

    test "reports a missing module page when only index/404/search html remain", %{dir: dir} do
      build_complete_fixture(dir)
      File.rm!(Path.join(dir, "MyApp.Example.html"))

      assert {:error, missing} = PortalOutput.validate(dir)
      assert Enum.any?(missing, &String.contains?(&1, "module page"))
    end

    test "reports missing search data", %{dir: dir} do
      build_complete_fixture(dir)
      remove_dist_files_matching(dir, "search_data-")

      assert {:error, missing} = PortalOutput.validate(dir)
      assert Enum.any?(missing, &String.contains?(&1, "search_data"))
    end

    test "reports missing sidebar data", %{dir: dir} do
      build_complete_fixture(dir)
      remove_dist_files_matching(dir, "sidebar_items-")

      assert {:error, missing} = PortalOutput.validate(dir)
      assert Enum.any?(missing, &String.contains?(&1, "sidebar_items"))
    end

    test "reports missing CSS assets", %{dir: dir} do
      build_complete_fixture(dir)
      File.rm!(Path.join([dir, "dist", "html-ABC12345.css"]))

      assert {:error, missing} = PortalOutput.validate(dir)
      assert Enum.any?(missing, &String.contains?(&1, "stylesheet"))
    end

    test "returns one missing entry per required artifact on a completely empty directory", %{
      dir: dir
    } do
      assert {:error, missing} = PortalOutput.validate(dir)

      # index.html + module page + search_data + sidebar_items + css + js
      assert length(missing) == 6
    end
  end

  defp remove_dist_files_matching(dir, prefix) do
    dist_dir = Path.join(dir, "dist")

    dist_dir
    |> File.ls!()
    |> Enum.filter(&String.starts_with?(&1, prefix))
    |> Enum.each(&File.rm!(Path.join(dist_dir, &1)))
  end

  defp build_complete_fixture(dir) do
    File.write!(Path.join(dir, "index.html"), "<html><body>index</body></html>")
    File.write!(Path.join(dir, "404.html"), "<html><body>404</body></html>")
    File.write!(Path.join(dir, "search.html"), "<html><body>search</body></html>")
    File.write!(Path.join(dir, "MyApp.Example.html"), "<html><body>module page</body></html>")

    dist_dir = Path.join(dir, "dist")
    File.mkdir_p!(dist_dir)

    File.write!(Path.join(dist_dir, "search_data-ABCD1234.js"), "export default [];")
    File.write!(Path.join(dist_dir, "sidebar_items-ABCD1234.js"), "export default [];")
    File.write!(Path.join(dist_dir, "html-ABC12345.css"), "body { margin: 0; }")
    File.write!(Path.join(dist_dir, "html-ABC12345.js"), "console.log('exdoc');")
  end
end
