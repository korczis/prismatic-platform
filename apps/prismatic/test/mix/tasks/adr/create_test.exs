defmodule Mix.Tasks.Adr.CreateTest do
  @moduledoc """
  Guards the ADR file location and id width produced by `mix adr.create`.

  ADRs used to land in three directories at once (`docs/adr/`, `docs/adrs/`,
  `docs/architecture/adr/`), which is how 26 ids came to name more than one
  decision and ADR-028..034 came to exist in all three. The directories were
  consolidated into `docs/adrs/`; this task is the generator, so if it drifts
  back to `docs/adr/` or to 3-digit ids the split silently returns on the next
  ADR that anyone creates.

  `generate_file_path/2` is private, so these assertions read the source of
  truth rather than weakening encapsulation for a test.
  """
  use ExUnit.Case, async: true

  @task_source "lib/mix/tasks/adr/create.ex"

  defp source do
    Path.join(__DIR__, "../../../../#{@task_source}")
    |> Path.expand()
    |> File.read!()
  end

  describe "generated ADR path" do
    test "writes into the canonical docs/adrs/ directory" do
      assert source() =~ ~s("docs/adrs/ADR-)

      refute source() =~ ~s("docs/adr/ADR-),
             "generator points at docs/adr/ again — the three-directory split will return"
    end

    test "pads ADR ids to four digits" do
      # docs/adrs/ uses ADR-0001..ADR-0109; a 3-digit generator produces
      # ADR-110 next to ADR-0109, which sorts and greps inconsistently.
      assert source() =~ ~r/String\.pad_leading\("#\{number\}",\s*4,\s*"0"\)/,
             "ADR id is no longer padded to 4 digits"
    end
  end

  describe "next id allocation" do
    test "considers ids present on disk, not only the database" do
      adr_source =
        Path.join(__DIR__, "../../../../lib/prismatic/adr.ex")
        |> Path.expand()
        |> File.read!()

      # A database-only max/1 hands out an id that already names an ADR on
      # disk whenever the DB has not seen hand-committed files — the likely
      # origin of the original collisions.
      assert adr_source =~ "max_adr_number_on_disk",
             "next_adr_number/0 no longer consults the files on disk"

      assert adr_source =~ ~s(@adr_dir "docs/adrs"),
             "disk scan no longer points at the canonical ADR directory"
    end

    test "max_adr_number_on_disk/1 finds the highest id regardless of digit width or case" do
      dir =
        Path.join(System.tmp_dir!(), "adr_disk_scan_test_#{System.unique_integer([:positive])}")

      File.mkdir_p!(dir)
      on_exit(fn -> File.rm_rf!(dir) end)

      for name <- [
            "ADR-0001-first.md",
            "adr-0042-lowercase-prefix.md",
            "ADR-109-three-digits.md",
            "not-an-adr.md",
            "ADR-NNNN-template.md"
          ] do
        File.write!(Path.join(dir, name), "")
      end

      assert Prismatic.ADR.max_adr_number_on_disk(dir) == 109,
             "expected the highest numeric id (109, from the 3-digit file) regardless of the 4-digit files present, a non-ADR file, and an unfilled NNNN template"
    end

    test "max_adr_number_on_disk/1 returns 0 when the directory has no numbered ADRs" do
      dir =
        Path.join(
          System.tmp_dir!(),
          "adr_disk_scan_empty_test_#{System.unique_integer([:positive])}"
        )

      File.mkdir_p!(dir)
      on_exit(fn -> File.rm_rf!(dir) end)

      assert Prismatic.ADR.max_adr_number_on_disk(dir) == 0
    end
  end

  describe "number collision retry" do
    # next_adr_number/0 (DB max vs. disk max) and the eventual insert are not
    # atomic, so a concurrent `mix adr.create` can compute the same number.
    # The DB's unique_index(:adrs, [:number]) turns that into a changeset
    # error; these assertions guard that the retry loop actually exists,
    # is bounded, and discriminates on the right error — not a source-string
    # match on create_adr_record_and_file's private body, since a regex over
    # the same literals used in number_collision?/1 wouldn't prove anything
    # about which changeset shape actually triggers a retry.
    test "retries only on a :number unique-constraint error, not other errors" do
      unique_number_error = %Ecto.Changeset{
        errors: [number: {"has already been taken", [constraint: :unique, constraint_name: "x"]}]
      }

      unique_other_field_error = %Ecto.Changeset{
        errors: [
          file_path: {"has already been taken", [constraint: :unique, constraint_name: "y"]}
        ]
      }

      required_number_error = %Ecto.Changeset{
        errors: [number: {"can't be blank", [validation: :required]}]
      }

      assert Mix.Tasks.Adr.Create.number_collision?(unique_number_error)
      refute Mix.Tasks.Adr.Create.number_collision?(unique_other_field_error)
      refute Mix.Tasks.Adr.Create.number_collision?(required_number_error)
    end

    test "retry attempts are bounded" do
      source = source()

      assert source =~ ~r/@max_number_collision_retries\s+\d+/,
             "the retry loop must be bounded — an unbounded retry on a non-race collision (e.g. a corrupt sequence) would spin forever"

      assert source =~ "attempt < @max_number_collision_retries",
             "retry must stop once the bound is reached instead of retrying unconditionally"
    end

    test "preview and creation build attrs from the same closure, so the previewed number is the one requested" do
      # Regression: an earlier version called build_attrs.() once for
      # show_preview and again inside create_adr_record_and_file, so the
      # user could confirm a number that was never actually the one
      # persisted (or, under a race, silently different from what they saw).
      assert source() =~ ~r/attrs\s*=\s*build_attrs\.\(\)\s*\n\s*show_preview\(attrs\)/,
             "preview must render the same attrs passed into creation, not a second independent call to build_attrs"

      refute source() =~ "show_preview(build_attrs.())",
             "show_preview must not call build_attrs itself — that number can differ from the one actually created"
    end

    test "a file-generation failure rolls back the just-inserted DB record" do
      # generate_markdown_file/1 runs only after ADR.create_adr/1 already
      # committed the DB row. Without a compensating rollback, a file-write
      # failure here (e.g. the overwrite guard firing on an orphaned/
      # hand-placed file) would leave a phantom ADR record with no file and
      # no way for the :number unique-constraint retry loop to catch it —
      # that loop only fires on a different error shape entirely.
      #
      # This asserts the source-level contract (the {:error, reason} branch
      # calls ADR.delete_adr/1 on the just-created record) rather than
      # exercising it end-to-end, since this test file has no DB/Ecto
      # sandbox available (plain ExUnit.Case, async: true) and adding one is
      # out of scope for this fix.
      assert source() =~ ~r/case generate_markdown_file\(adr\) do/,
             "the file-write result must still be pattern-matched"

      assert source() =~ ~r/\{:error, reason\}\s*->[\s\S]*?ADR\.delete_adr\(adr\)/,
             "a file-generation failure must call ADR.delete_adr/1 on the record just inserted, to avoid a phantom DB row with no file"
    end
  end

  describe "generate_markdown_file/1 refuses to overwrite" do
    test "an existing file at the target path is left untouched, and an error is returned" do
      dir =
        Path.join(
          System.tmp_dir!(),
          "adr_overwrite_guard_test_#{System.unique_integer([:positive])}"
        )

      File.mkdir_p!(dir)
      on_exit(fn -> File.rm_rf!(dir) end)

      path = Path.join(dir, "ADR-9999-pre-existing.md")
      original_content = "this content must survive"
      File.write!(path, original_content)

      adr = %{
        number: 9999,
        title: "Pre Existing",
        status: :draft,
        category: :architecture,
        impact: :low,
        summary: nil,
        authors: [],
        reviewers: [],
        tags: [],
        file_path: path
      }

      assert {:error, reason} = Mix.Tasks.Adr.Create.generate_markdown_file(adr)
      assert reason =~ "already exists"
      assert File.read!(path) == original_content
    end

    test "a path with no pre-existing file is written normally" do
      dir =
        Path.join(
          System.tmp_dir!(),
          "adr_overwrite_guard_write_test_#{System.unique_integer([:positive])}"
        )

      on_exit(fn -> File.rm_rf!(dir) end)

      path = Path.join(dir, "ADR-9998-brand-new.md")

      adr = %{
        number: 9998,
        title: "Brand New",
        status: :draft,
        category: :architecture,
        impact: :low,
        summary: nil,
        authors: [],
        reviewers: [],
        tags: [],
        file_path: path
      }

      refute File.exists?(path)
      assert :ok = Mix.Tasks.Adr.Create.generate_markdown_file(adr)
      assert File.exists?(path)
    end
  end
end
