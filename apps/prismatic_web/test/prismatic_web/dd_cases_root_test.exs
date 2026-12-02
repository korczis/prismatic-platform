defmodule PrismaticWeb.DdCasesRootTest do
  # Mutates :dd_cases_root in the application env, so it cannot run alongside other tests.
  use ExUnit.Case, async: false

  alias PrismaticWeb.DdCasesRoot

  setup do
    previous = Application.get_env(:prismatic_web, :dd_cases_root)

    on_exit(fn ->
      if previous,
        do: Application.put_env(:prismatic_web, :dd_cases_root, previous),
        else: Application.delete_env(:prismatic_web, :dd_cases_root)
    end)
  end

  test "returns the configured :dd_cases_root" do
    Application.put_env(:prismatic_web, :dd_cases_root, "/tmp/some-cases")
    assert DdCasesRoot.path() == "/tmp/some-cases"
  end

  test "test env points at the anonymised fixture tree" do
    assert DdCasesRoot.path() |> Path.join("index.yaml") |> File.exists?()
    assert String.ends_with?(DdCasesRoot.path(), "apps/prismatic_dd/test/fixtures/cases")
  end

  test "defaults to cases/ at the umbrella root when unset, whatever the cwd" do
    Application.delete_env(:prismatic_web, :dd_cases_root)
    tmp = tmp_dir()
    File.mkdir_p!(Path.join(tmp, "cases"))

    in_dir(tmp, fn ->
      refute DdCasesRoot.path() == Path.join(File.cwd!(), "cases")
      assert Path.basename(DdCasesRoot.path()) == "cases"
      assert File.dir?(Path.join(Path.dirname(DdCasesRoot.path()), "apps"))
    end)
  end

  defp tmp_dir do
    dir = Path.join(System.tmp_dir!(), "dd-cases-root-#{System.unique_integer([:positive])}")
    File.mkdir_p!(dir)
    on_exit(fn -> File.rm_rf!(dir) end)
    dir
  end

  defp in_dir(dir, fun) do
    previous = File.cwd!()
    File.cd!(dir)

    try do
      fun.()
    after
      File.cd!(previous)
    end
  end
end
