defmodule Mix.Tasks.Aiad.Agents.ExtractFrontmatterTest do
  @moduledoc """
  Regression test for the agent-registration frontmatter gap: 380 of 552
  canonical `.aiad/agents/**/*.agent.md` files have no top-level `---`
  frontmatter, even though every sampled file has real `id`/`name`/
  `description` content embedded in a body-level agent-spec block (fenced
  ```agent-spec yaml block, or a single inline-backtick line).

  Exercises `mix aiad.agents.extract_frontmatter` against disposable
  fixture files under `System.tmp_dir!()` (never the real repo's 552
  agents) so it never mutates real `.aiad/agents/` state during the test
  run, mirroring `sync_symlinks_test.exs`.
  """

  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  setup do
    root =
      Path.join(System.tmp_dir!(), "cdup_extract_fixture_#{System.unique_integer([:positive])}")

    File.mkdir_p!(root)

    on_exit(fn -> File.rm_rf!(root) end)

    {:ok, root: root}
  end

  defp write_agent(root, slug, content) do
    path = Path.join(root, "#{slug}.agent.md")
    File.write!(path, content)
    path
  end

  defp doctrine_boilerplate(title) do
    """
    # #{title} Agent

    ## 3NL+NMND+NWB Universal Doctrine Enforcement

    **MANDATORY SESSION PROTOCOLS:**
    - **3NL (Three-Nested-Loops)**: L1 Logic + L2 Neural + L3 Linguistic integration required
    - **NMND (No Mercy, No Doubts)**: Zero tolerance execution, 100% implementation coverage
    - **NWB (No Way Back)**: Permanent solutions only, zero backward compatibility

    **Enforcement Level:** Research clearance - Universal Application
    **Compliance:** Mandatory for ALL sessions without exception

    ---


    """
  end

  # Mirrors the real Shape A: .aiad/agents/git-specialist.agent.md
  defp shape_a(slug, title, description) do
    doctrine_boilerplate(title) <>
      """
      **Some expert with domain operations**

      ```agent-spec yaml
      agent-spec:
        id: #{slug}
        name: #{title}
        version: 1.0.0
        tier: domain-expertise
        description: #{description}
        category: development
        priority: P1

        capabilities:
          - Some capability

        tools:
          - Bash
          - Read
      ```

      ## Connect & Contribute
      """
  end

  # Mirrors the real Shape B: .aiad/agents/3nl-coordinator.agent.md
  defp shape_b(slug, title, description) do
    doctrine_boilerplate(title) <>
      "`agent-spec yaml id: \"#{slug}.v1\" name: \"#{title}\" version: \"1.0.0\" tier: \"strategic\" " <>
      "classification: \"intelligence-coordination\" description: | #{description} authority: " <>
      "level: \"STRATEGIC_COMMAND\" clearance: \"INTELLIGENCE_CORE\" capabilities: - \"pipeline\" " <>
      "roles: - \"coordinator\"`\n\n## Overview\n"
  end

  describe "extraction — Shape A (fenced ```agent-spec yaml block)" do
    test "extracts id/name/description and reports it as fixable in --check mode", %{
      root: root
    } do
      path =
        write_agent(
          root,
          "git-specialist",
          shape_a(
            "git-specialist",
            "Git Specialist",
            "Git version control expertise including branching, committing, and merging."
          )
        )

      output =
        capture_io(fn ->
          catch_error_or_ok(fn ->
            Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--check", "--root", root])
          end)
        end)

      assert output =~ "Missing frontmatter, extractable (fixable): 1"
      assert output =~ "name: git-specialist"

      assert output =~
               "description: \"Git version control expertise including branching, committing, and merging.\""

      # --check never writes.
      assert File.read!(path) ==
               shape_a(
                 "git-specialist",
                 "Git Specialist",
                 "Git version control expertise including branching, committing, and merging."
               )

      refute String.starts_with?(File.read!(path), "---\n")
    end
  end

  describe "extraction — Shape B (single inline-backtick line)" do
    test "extracts id/name/description from the collapsed inline form", %{root: root} do
      write_agent(
        root,
        "3nl-coordinator",
        shape_b(
          "3nl-coordinator",
          "3NL Coordinator",
          "Strategic coordinator for the Three-Layer Neural Learning system across the AIAD ecosystem."
        )
      )

      output =
        capture_io(fn ->
          catch_error_or_ok(fn ->
            Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--check", "--root", root])
          end)
        end)

      assert output =~ "Missing frontmatter, extractable (fixable): 1"

      assert output =~
               "description: \"Strategic coordinator for the Three-Layer Neural Learning system across the AIAD ecosystem.\""
    end

    test "falls back from a human-readable name to the slug-shaped id (stripping .vN)", %{
      root: root
    } do
      # name is "3NL Coordinator" (not slug-shaped); id is
      # "3nl-coordinator.v1" which strips to the file's own slug.
      write_agent(
        root,
        "3nl-coordinator",
        shape_b(
          "3nl-coordinator",
          "3NL Coordinator",
          "Strategic coordinator for the Three-Layer Neural Learning system across the AIAD ecosystem."
        )
      )

      output =
        capture_io(fn ->
          catch_error_or_ok(fn ->
            Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--check", "--root", root])
          end)
        end)

      assert output =~ "name: 3nl-coordinator"
    end
  end

  test "skips a file with no extractable id/name/description and reports the reason, without crashing",
       %{root: root} do
    write_agent(
      root,
      "no-spec-agent",
      doctrine_boilerplate("No Spec") <> "Just prose, no spec block at all.\n"
    )

    output =
      capture_io(fn ->
        catch_error_or_ok(fn ->
          Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--check", "--root", root])
        end)
      end)

    assert output =~ "Missing frontmatter, extractable (fixable): 0"
    assert output =~ "no-spec-agent.agent.md: no extractable agent-spec block"
  end

  test "skips a file whose spec block has no name/id matching its own slug", %{root: root} do
    write_agent(
      root,
      "mismatched-agent",
      shape_a(
        "totally-different-slug",
        "Totally Different",
        "A description that is long enough to pass the forty character minimum length check."
      )
    )

    output =
      capture_io(fn ->
        catch_error_or_ok(fn ->
          Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--check", "--root", root])
        end)
      end)

    assert output =~ "Missing frontmatter, extractable (fixable): 0"
    assert output =~ "mismatched-agent.agent.md: no `name`/`id` matches slug"
  end

  test "skips a file whose description is too short", %{root: root} do
    write_agent(root, "short-desc-agent", shape_a("short-desc-agent", "Short Desc", "Too short."))

    output =
      capture_io(fn ->
        catch_error_or_ok(fn ->
          Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--check", "--root", root])
        end)
      end)

    assert output =~ "Missing frontmatter, extractable (fixable): 0"
    assert output =~ "short-desc-agent.agent.md: description too short"
  end

  test "already-framed files (top-level --- present) are reported separately and never touched",
       %{root: root} do
    content = """
    ---
    name: already-framed
    description: This file already has valid top-level frontmatter and needs no work.
    ---

    Body.
    """

    write_agent(root, "already-framed", content)

    output =
      capture_io(fn ->
        catch_error_or_ok(fn ->
          Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--check", "--root", root])
        end)
      end)

    assert output =~ "Agent files scanned: 1"
    assert output =~ "Already have top-level frontmatter: 1"
    assert output =~ "Nothing to prepend."
  end

  describe "apply mode" do
    test "prepends frontmatter while preserving 100% of the original body bytes", %{root: root} do
      original_body =
        shape_a(
          "liveview-mount-hardening-specialist",
          "LiveView Mount Hardening Specialist",
          "Systematic LiveView mount defensive hardening for production resilience patterns."
        )

      path = write_agent(root, "liveview-mount-hardening-specialist", original_body)

      capture_io(fn ->
        Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--root", root])
      end)

      new_content = File.read!(path)

      assert String.starts_with?(new_content, "---\n")
      assert new_content =~ "name: liveview-mount-hardening-specialist\n"

      assert new_content =~
               "description: \"Systematic LiveView mount defensive hardening for production resilience patterns.\"\n"

      # The header is purely additive: everything from the original file
      # must still be present, byte-for-byte, as a suffix of the new file.
      assert String.ends_with?(new_content, original_body)
    end

    test "a second run is a no-op once frontmatter has been prepended", %{root: root} do
      path =
        write_agent(
          root,
          "idempotent-agent",
          shape_a(
            "idempotent-agent",
            "Idempotent Agent",
            "An agent used to verify the task does not double-prepend frontmatter on re-run."
          )
        )

      capture_io(fn -> Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--root", root]) end)
      once = File.read!(path)

      output =
        capture_io(fn ->
          catch_error_or_ok(fn ->
            Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--check", "--root", root])
          end)
        end)

      assert output =~ "Already have top-level frontmatter: 1"
      assert File.read!(path) == once
    end
  end

  describe "description sanitization" do
    # Mirrors claude_agent_registration_test.exs's own field/2: a
    # single-line, `"?...(.+?)...?"?` match — not a real YAML parser. This
    # is what determines whether the prepended frontmatter this task
    # writes is actually parseable by the thing it exists to satisfy.
    defp downstream_field(block, key) do
      case Regex.run(~r/^#{key}:\s*"?(.+?)"?\s*$/m, block) do
        [_, value] -> String.trim(value)
        _ -> nil
      end
    end

    test "a description containing a colon and a quote still round-trips through the downstream parser",
         %{root: root} do
      description =
        "Handles \"critical: high priority\" tickets and reports status: done when finished with the review."

      path =
        write_agent(
          root,
          "colon-quote-agent",
          shape_a("colon-quote-agent", "Colon Quote Agent", description)
        )

      capture_io(fn -> Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--root", root]) end)

      new_content = File.read!(path)
      assert String.starts_with?(new_content, "---\n")

      [frontmatter_block | _] = String.split(new_content, "\n---\n", parts: 2)
      parsed_name = downstream_field(frontmatter_block, "name")
      parsed_description = downstream_field(frontmatter_block, "description")

      assert parsed_name == "colon-quote-agent"
      # The downstream parser doesn't unescape `\"`, so a literal quote
      # round-trips as an escaped quote rather than a bare one — safe
      # (still a valid, fully-parsed string) even if not byte-identical
      # to the source text.
      assert parsed_description =~ "critical: high priority"
      assert parsed_description =~ "status: done"
      assert String.length(parsed_description) >= 40
    end

    test "a description containing a benign known-key substring is not truncated early", %{
      root: root
    } do
      # "version" and "tools" both appear in @known_keys (used to find the
      # end of a Shape B single-line description), but here they show up
      # as ordinary words, not as `key:` boundaries — mid-sentence, with
      # no colon immediately after "tools" and a colon-less "version".
      description =
        "Tracks the current app version and recommends the right tools for the job during every review cycle."

      write_agent(
        root,
        "known-key-substring-agent",
        shape_b("known-key-substring-agent", "Known Key Substring Agent", description)
      )

      output =
        capture_io(fn ->
          catch_error_or_ok(fn ->
            Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--check", "--root", root])
          end)
        end)

      assert output =~ "Missing frontmatter, extractable (fixable): 1"
      assert output =~ "recommends the right tools for the job during every review cycle."
    end
  end

  describe "real corpus invariants (read-only)" do
    @tag :real_corpus
    test "--check against the real .aiad/agents tree never crashes and never writes" do
      repo_root = Path.expand("../../../../../../..", __DIR__)
      aiad_agents_dir = Path.join(repo_root, ".aiad/agents")

      unless File.dir?(aiad_agents_dir) do
        # Defensive skip: this test only makes sense when run from within
        # the real umbrella checkout, not an isolated/sparse test context.
        assert true
      else
        before_snapshot =
          aiad_agents_dir
          |> Path.join("**/*.agent.md")
          |> Path.wildcard(match_dot: false)
          |> Map.new(fn path -> {path, File.stat!(path).mtime} end)

        output =
          capture_io(fn ->
            catch_error_or_ok(fn ->
              Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--check", "--root", repo_root])
            end)
          end)

        after_snapshot =
          aiad_agents_dir
          |> Path.join("**/*.agent.md")
          |> Path.wildcard(match_dot: false)
          |> Map.new(fn path -> {path, File.stat!(path).mtime} end)

        # --check must be a true no-op: same files, same mtimes.
        assert before_snapshot == after_snapshot

        [_, scanned] = Regex.run(~r/Agent files scanned: (\d+)/, output)
        [_, framed] = Regex.run(~r/Already have top-level frontmatter: (\d+)/, output)
        [_, fixable] = Regex.run(~r/Missing frontmatter, extractable \(fixable\): (\d+)/, output)

        [_, rejected] =
          Regex.run(~r/Missing frontmatter, NOT extractable \(skipped\): (\d+)/, output)

        scanned = String.to_integer(scanned)
        framed = String.to_integer(framed)
        fixable = String.to_integer(fixable)
        rejected = String.to_integer(rejected)

        assert scanned > 500, "expected the real .aiad/agents/ corpus (552 as of this task)"
        assert framed + fixable + rejected == scanned
      end
    end
  end

  test "supports targeting a single file directly via --root", %{root: root} do
    path =
      write_agent(
        root,
        "single-file-agent",
        shape_a(
          "single-file-agent",
          "Single File Agent",
          "Used to verify --root can point directly at one .agent.md file, not just a directory."
        )
      )

    output =
      capture_io(fn ->
        catch_error_or_ok(fn ->
          Mix.Tasks.Aiad.Agents.ExtractFrontmatter.run(["--check", "--root", path])
        end)
      end)

    assert output =~ "Agent files scanned: 1"
    assert output =~ "Missing frontmatter, extractable (fixable): 1"
  end

  # `--check` calls `Mix.raise/1` when there is fixable work pending, which
  # is normal control flow for this task (non-zero exit for CI/pre-commit
  # usage), not a test failure — swallow it so assertions can inspect the
  # captured output either way.
  defp catch_error_or_ok(fun) do
    fun.()
  rescue
    Mix.Error -> :raised
  end
end
