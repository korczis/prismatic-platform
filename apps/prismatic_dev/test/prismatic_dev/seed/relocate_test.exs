defmodule Prismatic.Dev.Seed.RelocateTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Seed.Relocate

  doctest Relocate

  @moduletag :tmp_dir

  @old_root "/x/repo"
  @new_root "/y/wt"

  # Shape verified against a real `_build/lib/prismatic_dev/.mix/compile.elixir`
  # (Elixir 1.19.0): 10-tuple, vsn 28, element 5 = {opts, srcs, cwd, no_optional_deps?}.
  #
  # `app_module` is a fresh name per call (`write_build!/2` below), not a
  # literal `App` shared across every test — this suite runs `async: true`,
  # and a shared atom would race on Erlang's global code table independent
  # of anything `Relocate` does (redefine warnings, `load_abs` returning
  # `not_purged`; see `write_build!/2`'s own comment). NOTE this is NOT a
  # proof that `[:safe]` decoding works for an atom truly unknown to the
  # process: `Module.concat/2` interns `app_module` as a side effect the
  # moment it runs, before the manifest embedding it is ever written — same
  # atom-table mechanics that motivate the fresh-name-per-test design above.
  # A from-a-cold-atom-table proof would need a genuinely separate OS
  # process or a distributed `:peer` node; `preload_sibling_ebin/1`'s own
  # correctness rests on the manual verification recorded in its moduledoc
  # comment plus matching Mix's own upstream `read_manifest/1` behavior.
  defp manifest_term(root, app_module) do
    app_dir = Path.join([root, "apps", "app"])

    sources = %{
      "lib/app.ex" =>
        {:source, 100, 1_787_000_000, <<1, 2, 3>>, [], [], [], [],
         [{Path.join(root, "CHANGELOG.md"), {0, 0}, nil}], [app_module], []}
    }

    {28, %{app_module => {:module, ["lib/app.ex"], nil, false, 1}}, sources, %{}, [],
     {[], ["lib"], app_dir, false}, %{local: [], config: [], lock: [], compile_env: []},
     1_787_000_001, 1_787_000_002, {%{}, %{}}}
  end

  defp write_build!(base, root) do
    build = Path.join(base, "_build")
    mix_dir = Path.join([build, "lib", "app", ".mix"])
    ebin_dir = Path.join([build, "lib", "app", "ebin"])
    File.mkdir_p!(mix_dir)
    File.mkdir_p!(ebin_dir)

    # A fresh module name per call: this suite runs `async: true`, and a
    # name reused across concurrent tests would race on Erlang's global code
    # table (redefine/purge warnings, `:code.load_abs/1` returning
    # `{:error, :not_purged}`) independent of anything `Relocate` does.
    app_module = Module.concat(App, "M#{System.unique_integer([:positive])}")

    File.write!(
      Path.join(mix_dir, "compile.elixir"),
      :erlang.term_to_binary(manifest_term(root, app_module), [:compressed])
    )

    erlang = {1, [{Path.join([root, "_build", "dev", "lib", "app", "ebin", "x.beam"]), []}]}
    File.write!(Path.join(mix_dir, "compile.erlang"), :erlang.term_to_binary(erlang))
    File.write!(Path.join(mix_dir, "compile.lock"), "")

    File.write!(
      Path.join(mix_dir, "compile.elixir_scm"),
      :erlang.term_to_binary({1, {"1.19.0", ~c"28"}, Mix.SCM.Path})
    )

    # A genuine compiled beam, not a placeholder: `preload_sibling_ebin/1`
    # calls `:code.load_abs/1` on every file here, and a corrupt-header
    # binary logs noisy (if harmless) beam-loader errors to the VM console.
    {:module, ^app_module, beam, _} =
      Module.create(app_module, quote(do: nil), Macro.Env.location(__ENV__))

    File.write!(Path.join(ebin_dir, "Elixir.#{app_module_suffix(app_module)}.beam"), beam)
    build
  end

  defp app_module_suffix(app_module) do
    app_module |> Atom.to_string() |> String.trim_leading("Elixir.")
  end

  defp decode!(path), do: path |> File.read!() |> :erlang.binary_to_term()

  describe "relocate/4 on manifests" do
    test "rewrites cache_key cwd and external resources, preserving compression", %{tmp_dir: tmp} do
      build = write_build!(tmp, @old_root)
      manifest = Path.join([build, "lib", "app", ".mix", "compile.elixir"])

      assert {:ok, report} = Relocate.relocate(build, @old_root, @new_root)
      assert report.manifests_scanned == 4
      assert report.manifests_rewritten == 2
      assert report.bytes_touched > 0

      assert <<131, 80, _::binary>> = File.read!(manifest)
      term = decode!(manifest)
      assert tuple_size(term) == 10
      assert elem(term, 5) == {[], ["lib"], "/y/wt/apps/app", false}

      {:source, _, _, _, _, _, _, _, external, _, _} = term |> elem(2) |> Map.fetch!("lib/app.ex")
      assert external == [{"/y/wt/CHANGELOG.md", {0, 0}, nil}]

      erlang = decode!(Path.join([build, "lib", "app", ".mix", "compile.erlang"]))
      assert erlang == {1, [{"/y/wt/_build/dev/lib/app/ebin/x.beam", []}]}

      assert <<131, 104, _::binary>> =
               File.read!(Path.join([build, "lib", "app", ".mix", "compile.erlang"]))
    end

    test "is idempotent: a second run changes nothing", %{tmp_dir: tmp} do
      build = write_build!(tmp, @old_root)
      assert {:ok, %{manifests_rewritten: 2}} = Relocate.relocate(build, @old_root, @new_root)
      before = File.read!(Path.join([build, "lib", "app", ".mix", "compile.elixir"]))

      assert {:ok, report} = Relocate.relocate(build, @old_root, @new_root)
      assert report.manifests_rewritten == 0
      assert report.symlinks_repointed == 0
      assert report.bytes_touched == 0
      assert File.read!(Path.join([build, "lib", "app", ".mix", "compile.elixir"])) == before
    end

    test "a path that merely shares a string prefix is never rewritten", %{tmp_dir: tmp} do
      build = write_build!(tmp, "/x/repo-evil")
      assert {:ok, report} = Relocate.relocate(build, @old_root, @new_root)
      assert report.manifests_rewritten == 0
      term = decode!(Path.join([build, "lib", "app", ".mix", "compile.elixir"]))
      assert elem(term, 5) == {[], ["lib"], "/x/repo-evil/apps/app", false}
    end

    test "non-ETF and non-.mix files are left alone; beams are never touched", %{tmp_dir: tmp} do
      build = write_build!(tmp, @old_root)
      ebin_dir = Path.join([build, "lib", "app", "ebin"])
      [beam_name] = File.ls!(ebin_dir)
      beam = Path.join(ebin_dir, beam_name)
      File.write!(beam, @old_root)
      assert {:ok, _} = Relocate.relocate(build, @old_root, @new_root)
      assert File.read!(beam) == @old_root
      assert File.read!(Path.join([build, "lib", "app", ".mix", "compile.lock"])) == ""
    end

    test "rewrites charlists inside terms too" do
      term = {~c"/x/repo/deps/a", "/x/repo/deps/b", [1, 2, 3], %{"/x/repo" => :v}}
      assert {rewritten, 3} = Relocate.rewrite_term(term, @old_root, @new_root)
      assert rewritten == {~c"/y/wt/deps/a", "/y/wt/deps/b", [1, 2, 3], %{"/y/wt" => :v}}
    end

    test "missing build dir and root-level old_root are refused", %{tmp_dir: tmp} do
      assert {:error, {:build_dir_missing, _}} =
               Relocate.relocate(Path.join(tmp, "nope"), @old_root, @new_root)

      build = write_build!(tmp, @old_root)
      assert {:error, {:invalid_root, "/"}} = Relocate.relocate(build, "/", @new_root)
    end
  end

  describe "relocate/4 on symlinks" do
    test "re-points relative links that resolve into old_root, keeping them relative", %{
      tmp_dir: tmp
    } do
      # Old geometry: build at /x/repo/_build/dev, link lib/app/priv -> ../../../../apps/app/priv
      old_build = Path.join([@old_root, "_build", "dev"])
      build = write_build!(tmp, @old_root)
      link = Path.join([build, "lib", "app", "priv"])
      File.ln_s!("../../../../apps/app/priv", link)
      unrelated = Path.join([build, "lib", "app", "other"])
      File.ln_s!("../../../../../elsewhere/priv", unrelated)

      assert {:ok, report} =
               Relocate.relocate(build, @old_root, @new_root, old_build_dir: old_build)

      assert report.symlinks_scanned == 2
      assert report.symlinks_repointed == 1

      {:ok, target} = :file.read_link_all(String.to_charlist(link))
      new_target = List.to_string(target)
      refute String.starts_with?(new_target, "/")
      assert Path.expand(new_target, Path.dirname(link)) == "/y/wt/apps/app/priv"

      {:ok, kept} = :file.read_link_all(String.to_charlist(unrelated))
      assert List.to_string(kept) == "../../../../../elsewhere/priv"
    end

    test "absolute links stay absolute", %{tmp_dir: tmp} do
      build = write_build!(tmp, @old_root)
      link = Path.join([build, "lib", "app", "node_modules"])
      File.ln_s!("/x/repo/apps/app/assets/node_modules", link)

      assert {:ok, %{symlinks_repointed: 1}} = Relocate.relocate(build, @old_root, @new_root)
      {:ok, target} = :file.read_link_all(String.to_charlist(link))
      assert List.to_string(target) == "/y/wt/apps/app/assets/node_modules"
    end

    test "never follows symlinks into directories outside build_dir", %{tmp_dir: tmp} do
      outside = Path.join(tmp, "outside")
      File.mkdir_p!(Path.join(outside, ".mix"))
      victim = Path.join([outside, ".mix", "compile.elixir"])
      File.write!(victim, :erlang.term_to_binary({"/x/repo/apps/app"}, [:compressed]))
      build = write_build!(tmp, @old_root)
      File.ln_s!(outside, Path.join(build, "escape"))

      assert {:ok, _} = Relocate.relocate(build, @old_root, @new_root)
      assert :erlang.binary_to_term(File.read!(victim)) == {"/x/repo/apps/app"}
    end
  end

  describe "scan/3" do
    test "lists what relocate would change without writing", %{tmp_dir: tmp} do
      build = write_build!(tmp, @old_root)
      File.ln_s!("/x/repo/apps/app/priv", Path.join([build, "lib", "app", "priv"]))
      before = File.read!(Path.join([build, "lib", "app", ".mix", "compile.elixir"]))

      assert {:ok, report} = Relocate.scan(build, @old_root)
      assert report.manifests_rewritten == 2
      assert report.symlinks_repointed == 1
      assert report.bytes_touched == 0
      assert Enum.map(report.changes, & &1.kind) == [:manifest, :manifest, :symlink]
      assert File.read!(Path.join([build, "lib", "app", ".mix", "compile.elixir"])) == before
    end
  end

  describe "relative_path/2" do
    test "walks up and down correctly" do
      assert Relocate.relative_path("/a/b/c", "/a/b/c") == "."
      assert Relocate.relative_path("/a/b/c", "/a/d") == "../../d"

      assert Relocate.relative_path("/m/tmp/wt/_build/lib/app", "/w/wt/apps/app/priv") ==
               "../../../../../../w/wt/apps/app/priv"
    end
  end
end
