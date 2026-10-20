defmodule Mix.Tasks.Prismatic.DecisionPipeline.AuditTest do
  use ExUnit.Case, async: false

  alias Mix.Tasks.Prismatic.DecisionPipeline.Audit

  @tmp_root Path.join(System.tmp_dir!(), "audit_test_fixtures")

  setup do
    File.rm_rf!(@tmp_root)
    File.mkdir_p!(@tmp_root)
    on_exit(fn -> File.rm_rf!(@tmp_root) end)
    :ok
  end

  describe "scan_path/1 — pattern detection" do
    test "flags defp verdict outside approved namespaces" do
      file =
        write_file("offender_verdict.ex", """
        defmodule MyApp.SomeService do
          defp verdict(_), do: :proceed
        end
        """)

      findings = Audit.scan_path(file)
      assert Enum.any?(findings, &(&1.kind == :defp_verdict))
    end

    test "flags defp risk_level" do
      file =
        write_file("offender_risk.ex", """
        defmodule MyApp.RiskService do
          defp risk_level(c) when c >= 0.5, do: "low"
          defp risk_level(_), do: "high"
        end
        """)

      findings = Audit.scan_path(file)
      assert Enum.any?(findings, &(&1.kind == :defp_risk_level))
    end

    test "flags defp confidence" do
      file =
        write_file("offender_confidence.ex", """
        defmodule MyApp.AnalysisService do
          defp calculate_confidence(_), do: 0.5
        end
        """)

      findings = Audit.scan_path(file)
      assert Enum.any?(findings, &(&1.kind == :defp_confidence))
    end

    test "does NOT flag approved namespace Prismatic.DecisionPipeline.*" do
      file =
        write_file("approved_pipeline.ex", """
        defmodule Prismatic.DecisionPipeline.SomeReasoner do
          defp verdict(_), do: :proceed
          defp risk_level(_), do: "low"
          defp confidence(_), do: 0.5
        end
        """)

      findings = Audit.scan_path(file)
      assert findings == []
    end

    test "does NOT flag approved namespace Prismatic.Decision" do
      file =
        write_file("approved_decision.ex", """
        defmodule Prismatic.Decision do
          defp some_helper, do: :ok
        end
        """)

      findings = Audit.scan_path(file)
      assert findings == []
    end

    test "respects @moduledoc false as exemption" do
      file =
        write_file("internal_module.ex", """
        defmodule MyApp.Internal.Helper do
          @moduledoc false
          defp risk_level(_), do: "low"
        end
        """)

      findings = Audit.scan_path(file)
      assert findings == []
    end

    test "a marker on the line above a def records it as bypassed, not as a violation" do
      file =
        write_file("marked_offender.ex", """
        defmodule MyApp.LegitLocal do
          # DECISION:LOCAL_OK pure UI projection — #123 — 2026-05-03
          defp risk_level(:proceed), do: "low"
        end
        """)

      findings = Audit.scan_path(file)
      assert [%{kind: :bypassed, line: 2}] = findings
    end

    test "a marker on the def line itself still covers that line" do
      file =
        write_file("marked_inline.ex", """
        defmodule MyApp.LegitInline do
          defp risk_level(:proceed), do: "low" # DECISION:LOCAL_OK projection — #123 — 2026-05-03
        end
        """)

      assert [%{kind: :bypassed, line: 2}] = Audit.scan_path(file)
    end

    test "a marker covers only the line directly below it" do
      file =
        write_file("marked_one_clause.ex", """
        defmodule MyApp.TwoClauses do
          # DECISION:LOCAL_OK first clause only — #123 — 2026-05-03
          defp risk_level(:proceed), do: "low"
          defp risk_level(_), do: "high"

          # DECISION:LOCAL_OK separated by another line — #123 — 2026-05-03
          # an intervening comment breaks the association
          defp verdict(_), do: :proceed
        end
        """)

      findings = Audit.scan_path(file)

      assert [%{line: 4}] = Enum.filter(findings, &(&1.kind == :defp_risk_level))
      assert [%{line: 8}] = Enum.filter(findings, &(&1.kind == :defp_verdict))
      assert [2, 6] = for(%{kind: :bypassed, line: line} <- findings, do: line)
    end

    test "consecutive markers are each recorded and the last one covers the def" do
      file =
        write_file("stacked_markers.ex", """
        defmodule MyApp.Stacked do
          # DECISION:LOCAL_OK first — #123 — 2026-05-03
          # DECISION:LOCAL_OK second — #123 — 2026-05-03
          defp risk_level(:proceed), do: "low"
        end
        """)

      assert [2, 3] = for(%{kind: :bypassed, line: line} <- Audit.scan_path(file), do: line)
      assert [_, _] = Audit.scan_path(file)
    end

    test "a marker survives mix format, which moves a trailing comment above the def" do
      formatted =
        Code.format_string!("""
        defmodule MyApp.Formatted do
          defp risk_level(:proceed), do: "low" # DECISION:LOCAL_OK projection — #123 — 2026-05-03
        end
        """)
        |> IO.iodata_to_binary()

      # The formatter moved the marker off the def line.
      refute formatted =~ ~r/defp risk_level.*DECISION/

      file = write_file("formatted_marker.ex", formatted <> "\n")
      findings = Audit.scan_path(file)

      assert Enum.any?(findings, &(&1.kind == :bypassed))
      refute Enum.any?(findings, &(&1.kind == :defp_risk_level))
    end

    test "respects file-level marker # DECISION:EXEMPT_FILE" do
      file =
        write_file("exempt_file.ex", """
        # DECISION:EXEMPT_FILE legacy module pending removal — ticket #123
        defmodule MyApp.Legacy.Scorer do
          defp verdict(_), do: :ok
          defp confidence(_), do: 0.5
        end
        """)

      findings = Audit.scan_path(file)
      assert findings == []
    end

    test "auto-exempts paths under /test/" do
      File.mkdir_p!(Path.join(@tmp_root, "some_app/test"))
      file = Path.join(@tmp_root, "some_app/test/fixture.ex")

      File.write!(file, """
      defmodule MyApp.Fixture do
        defp verdict(_), do: :proceed
      end
      """)

      findings = Audit.scan_path(file)
      assert findings == []
    end

    test "scan_path/1 walks a directory recursively" do
      File.mkdir_p!(Path.join(@tmp_root, "scan_dir"))

      Enum.each(1..3, fn i ->
        File.write!(Path.join([@tmp_root, "scan_dir", "file_#{i}.ex"]), """
        defmodule MyApp.Service#{i} do
          defp verdict(_), do: :proceed
        end
        """)
      end)

      findings = Audit.scan_path(Path.join(@tmp_root, "scan_dir"))
      verdicts = Enum.filter(findings, &(&1.kind == :defp_verdict))
      assert length(verdicts) == 3
    end
  end

  describe "finding map shape" do
    test "every finding has the canonical fields" do
      file =
        write_file("shape_check.ex", """
        defmodule MyApp.Bad do
          defp risk_level(_), do: "low"
        end
        """)

      [finding] = Enum.filter(Audit.scan_path(file), &(&1.kind == :defp_risk_level))

      for key <- [:kind, :severity, :app, :file, :line, :snippet, :marker] do
        assert Map.has_key?(finding, key), "missing key: #{key}"
      end

      assert finding.severity == "HIGH"
      assert is_integer(finding.line)
      assert finding.line > 0
    end
  end

  defp write_file(name, contents) do
    path = Path.join(@tmp_root, name)
    File.write!(path, contents)
    path
  end
end
