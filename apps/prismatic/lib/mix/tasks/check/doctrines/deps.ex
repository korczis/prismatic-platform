# TACH:EXEMPT - Enforcement infrastructure
defmodule Mix.Tasks.Check.Doctrines.Deps do
  @moduledoc """
  DEPS (Dependency Engineering Protection Standard) doctrine enforcement.

  Validates: version constraints on deps, no unstable git branches,
  override justification, runtime/compile separation.
  """

  alias Mix.Tasks.Check.Doctrines.Helpers

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    mix_files =
      files
      |> Enum.filter(&String.ends_with?(&1, "mix.exs"))
      |> Enum.reject(&Helpers.excluded?/1)

    # The "nothing to do" shortcut is only valid in --changed mode, where `files` is the
    # staged set and an empty mix_files genuinely means no manifest changed.
    #
    # On a FULL scan `files` comes from Helpers.all_lib_files/0, which globs
    # `lib/**/*.ex` under apps/* and the umbrella root — it can never contain a mix.exs. The old
    # condition (`mix_files == [] and files != []`) was therefore always true on a full
    # run, so the whole DEPS pillar reported :ok without inspecting a single manifest.
    # Discovered by a mutation test: a deliberately injected bad dependency was not
    # caught. Full scans now always examine every apps/*/mix.exs.
    cond do
      Keyword.get(opts, :changed, false) and mix_files == [] ->
        :ok

      true ->
        targets = if mix_files == [], do: Path.wildcard("apps/*/mix.exs"), else: mix_files

        targets
        |> Enum.reject(&Helpers.excluded?/1)
        |> Enum.flat_map(&check_mix_file/1)
        |> Helpers.to_result()
    end
  end

  defp check_mix_file(file) do
    content = Helpers.read_file(file)

    if Helpers.exempt?(content, file, :deps) do
      []
    else
      List.flatten([
        check_git_deps(file, content),
        check_override_justification(file, content),
        check_version_constraints(file, content),
        check_web_framework_layering(file, content)
      ])
    end
  end

  # Web frameworks belong in web applications.
  #
  # A domain app that declares :phoenix or :phoenix_live_view has, in practice, put
  # LiveViews / Components / endpoint calls in the domain layer. This was invisible for
  # a long time because the retired :sparkline umbrella app supplied both packages
  # transitively to anything depending on it — so domain apps could `use Phoenix.LiveView`
  # and pattern-match `%Phoenix.Socket.Broadcast{}` without ever declaring the dependency.
  # Deleting sparkline made three domain apps fail to compile at once.
  #
  # The dependency declaration is the enforcement point: an app that cannot declare the
  # package cannot use it, because compilation fails. Checking declarations rather than
  # source text also avoids false positives — several domain modules legitimately contain
  # the strings "use Phoenix.LiveView" or ~H""" as *data* (the NMND heredoc scanner and
  # the impl_coverage grep both do).
  #
  @web_only_deps ~w(phoenix phoenix_live_view phoenix_html)

  defp check_web_framework_layering(file, content) do
    app_dir = Path.dirname(file)
    app = Path.basename(app_dir)

    # The umbrella ROOT is not an application and cannot violate app layering. It legitimately
    # declares :phoenix_live_view so `mix format` can read ~H/.heex sigils from the root.
    # Without this, a full scan (which globs apps/*/mix.exs and so never sees the root) and a
    # --changed run (handed whatever mix.exs is staged) disagree about the very same tree.
    if not application_manifest?(file) or web_app?(app_dir) do
      []
    else
      Enum.flat_map(@web_only_deps, fn dep ->
        content
        |> Helpers.scan_lines(~r/\{\s*:#{dep}\s*,/)
        # Only real declarations count. A commented-out dep, or prose that quotes a
        # dependency tuple while explaining why it was removed, is not a violation —
        # this check flagged its own explanatory comment before this filter existed.
        |> Enum.reject(fn {_line, text} ->
          text |> String.trim_leading() |> String.starts_with?("#")
        end)
        |> Enum.map(fn {line, _} ->
          Helpers.violation(
            file,
            "WEB_DEP_IN_DOMAIN_APP",
            "#{app} is not a web application but declares :#{dep}. Web code " <>
              "(LiveViews, Components, Endpoint calls) belongs in a *_web app — move it " <>
              "to apps/prismatic_web. Publish domain events as plain terms over " <>
              "Phoenix.PubSub instead of Phoenix.Endpoint.broadcast/3.",
            :deps,
            line
          )
        end)
      end)
    end
  end

  # An application's manifest lives at apps/<name>/mix.exs. Anything else -- notably the
  # umbrella root's own mix.exs -- is a build project, not an application, so the layering
  # rule does not apply to it. Decided structurally rather than by directory name, because
  # the checkout is often a worktree with an arbitrary name.
  defp application_manifest?(file) do
    file
    |> Path.dirname()
    |> Path.dirname()
    |> Path.basename()
    |> Kernel.==("apps")
  end

  # An app is a "web app" if it actually serves web content — i.e. it defines a
  # Phoenix.Endpoint. This is deliberately a CAPABILITY test rather than a name test:
  # several genuine web applications here do not use the *_web suffix (prismatic_api is
  # the REST gateway, app_ide is a standalone Phoenix app, prismatic_perimeter hosts its
  # own endpoint), while an app that merely wants one Phoenix utility — e.g.
  # prismatic_visitor_intelligence reaching for Phoenix.Token — is NOT a web app and
  # should not pull the whole framework into the domain layer.
  #
  # A name-based allowlist would have silently permitted exactly that case.
  defp web_app?(app_dir) do
    app_dir
    |> Path.join("lib/**/*.ex")
    |> Path.wildcard()
    |> Enum.any?(fn f ->
      case File.read(f) do
        {:ok, body} -> String.contains?(body, "use Phoenix.Endpoint")
        {:error, _} -> false
      end
    end)
  end

  defp check_git_deps(file, content) do
    # Detect git deps pointing to non-main branches
    Helpers.scan_lines(content, ~r/git:.*branch:\s*"(?!main|master)/)
    |> Enum.map(fn {line, _} ->
      Helpers.violation(
        file,
        "UNSTABLE_GIT_DEP",
        "Git dependency on non-main branch. Pin to tag or main.",
        :deps,
        line
      )
    end)
  end

  defp check_override_justification(file, content) do
    if Helpers.has_marker?(content, "# DEPS:OVERRIDE_OK") do
      []
    else
      Helpers.scan_lines(content, ~r/override:\s*true/)
      |> Enum.flat_map(fn {line_num, _} ->
        # Check for justification comment within 2 lines above
        lines = String.split(content, "\n")

        context =
          lines
          |> Enum.slice(max(line_num - 3, 0), 2)
          |> Enum.join("\n")

        if Regex.match?(~r/#.*override|#.*reason|#.*justif/i, context) do
          []
        else
          [
            Helpers.violation(
              file,
              "OVERRIDE_NO_JUSTIFICATION",
              "Dep override without justification comment. Add # reason.",
              :deps,
              line_num
            )
          ]
        end
      end)
    end
  end

  defp check_version_constraints(file, content) do
    # Look for deps without version constraint (bare atom deps)
    Helpers.scan_lines(content, ~r/\{:[a-z_]+\s*\}/)
    |> Enum.map(fn {line, _} ->
      Helpers.violation(
        file,
        "MISSING_VERSION",
        "Dependency without version constraint.",
        :deps,
        line
      )
    end)
  end
end
