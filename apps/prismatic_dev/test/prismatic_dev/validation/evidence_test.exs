defmodule Prismatic.Dev.Validation.EvidenceTest do
  use ExUnit.Case, async: false

  alias Prismatic.Dev.Validation.{Evidence, Node}

  defp run_result do
    %{
      profile: :fast,
      context: "developer",
      scope: %{mode: ":staged", changed_files: 1},
      results: [
        %{
          id: :format_check,
          status: :passed,
          class: :blocking,
          reason: nil,
          duration_ms: 12,
          exit_code: 0,
          output_tail: "",
          impl_version: "1",
          fingerprint_inputs: [:tree],
          absorbed_from: []
        },
        %{
          id: :probe,
          status: :skipped,
          class: :advisory,
          reason: "why not",
          duration_ms: 0,
          exit_code: nil,
          output_tail: nil,
          impl_version: "1",
          fingerprint_inputs: [:tree],
          absorbed_from: []
        }
      ],
      wall_ms: 12,
      exit_status: 0
    }
  end

  defp plan_entries do
    node = %Node{
      id: :format_check,
      description: "d",
      profile: :fast,
      command: {:mix, ["format"]},
      class: :blocking,
      applicability: {:changed_paths, ~r/x/}
    }

    [{node, :selected, "always"}]
  end

  describe "render/3" do
    test "produces a schema-versioned record with totals and toolchain" do
      evidence = Evidence.render(run_result(), plan_entries(), source: "test")
      assert evidence.schema =~ "validation-evidence/1"

      assert evidence.totals == %{
               passed: 1,
               failed: 0,
               advisory_failed: 0,
               timeout: 0,
               skipped: 1,
               reused: 0
             }

      assert evidence.toolchain.elixir == System.version()
      assert evidence.meta == %{source: "test"}
    end
  end

  describe "encode/1" do
    test "round-trips through the native JSON module despite regexes and tuples" do
      encoded = run_result() |> Evidence.render(plan_entries()) |> Evidence.encode()
      decoded = JSON.decode!(encoded)
      assert decoded["profile"] == "fast"
      assert [%{"id" => "format_check"} | _] = decoded["results"]
      assert decoded["totals"]["passed"] == 1
    end
  end

  describe "write/2" do
    @tag :tmp_dir
    test "writes into an untracked dev-validate dir and returns the path", %{tmp_dir: tmp} do
      # Pin the log dir for the duration of this test so the assertion is
      # deterministic under both plain and WOS (`PRISMATIC_LOG_DIR`) shells.
      previous = System.get_env("PRISMATIC_LOG_DIR")
      System.put_env("PRISMATIC_LOG_DIR", tmp)

      try do
        evidence = Evidence.render(run_result(), plan_entries())
        assert {:ok, path} = Evidence.write(evidence, tmp)
        assert String.starts_with?(path, Path.join(tmp, "dev-validate"))
        assert {:ok, content} = File.read(path)
        assert JSON.decode!(content)["exit_status"] == 0
      after
        case previous do
          nil -> System.delete_env("PRISMATIC_LOG_DIR")
          value -> System.put_env("PRISMATIC_LOG_DIR", value)
        end
      end
    end

    @tag :tmp_dir
    test "falls back to <repo>/tmp/dev-validate without PRISMATIC_LOG_DIR", %{tmp_dir: tmp} do
      previous = System.get_env("PRISMATIC_LOG_DIR")
      System.delete_env("PRISMATIC_LOG_DIR")

      try do
        evidence = Evidence.render(run_result(), plan_entries())
        assert {:ok, path} = Evidence.write(evidence, tmp)
        assert String.starts_with?(path, Path.join([tmp, "tmp", "dev-validate"]))
      after
        if previous, do: System.put_env("PRISMATIC_LOG_DIR", previous)
      end
    end
  end
end
