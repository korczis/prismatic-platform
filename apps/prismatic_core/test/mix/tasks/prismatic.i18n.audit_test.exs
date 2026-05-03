defmodule Mix.Tasks.Prismatic.I18n.AuditTest do
  use ExUnit.Case, async: false

  alias Mix.Tasks.Prismatic.I18n.Audit

  @tmp_root Path.join(System.tmp_dir!(), "i18n_audit_fixtures")

  setup do
    File.rm_rf!(@tmp_root)
    File.mkdir_p!(@tmp_root)
    on_exit(fn -> File.rm_rf!(@tmp_root) end)
    :ok
  end

  describe "scan_path/1 — locale dispatch detection" do
    test "flags defp foo(_, \"cs\") string-locale dispatch" do
      file = write_file("offender_string.ex", """
      defmodule MyApp.LabelService do
        defp risk_label(:high, "cs"), do: "Vysoké"
        defp risk_label(:high, _), do: "High"
      end
      """)

      findings = Audit.scan_path(file)
      assert Enum.any?(findings, &(&1.kind == :locale_dispatch_string))
    end

    test "flags defp foo(_, :cs) atom-locale dispatch" do
      file = write_file("offender_atom.ex", """
      defmodule MyApp.LabelService do
        defp risk_label(:high, :cs), do: "Vysoké"
        defp risk_label(:high, :en), do: "High"
      end
      """)

      findings = Audit.scan_path(file)
      assert Enum.any?(findings, &(&1.kind == :locale_dispatch_atom))
    end

    test "flags inline @locale ternary" do
      file = write_file("inline_ternary.ex", """
      defmodule MyApp.Component do
        def render(%{locale: locale}) do
          if locale == "cs", do: "Zavřít", else: "Close"
        end
      end
      """)

      findings = Audit.scan_path(file)
      assert Enum.any?(findings, &(&1.kind == :inline_locale_ternary))
    end

    test "does NOT flag defp foo(_, locale) when locale is a parameter, not literal" do
      file = write_file("dynamic_locale.ex", """
      defmodule MyApp.Service do
        defp translate(key, locale) when is_binary(locale) do
          Gettext.gettext(MyApp.Gettext, key)
        end
      end
      """)

      findings = Audit.scan_path(file)
      assert Enum.filter(findings, &(&1.kind == :locale_dispatch_string)) == []
      assert Enum.filter(findings, &(&1.kind == :locale_dispatch_atom)) == []
    end
  end

  describe "scan_path/1 — markers" do
    test "respects # I18N:HARDCODED_OK line marker as bypassed" do
      file = write_file("marked.ex", """
      defmodule MyApp.Logger do
        # I18N:HARDCODED_OK ops-only Czech log message — owner @korczis — 2026-05-03
        defp internal_log_message, do: "Něco se pokazilo"
      end
      """)

      findings = Audit.scan_path(file)
      assert Enum.any?(findings, &(&1.kind == :bypassed))
    end

    test "respects # I18N:EXEMPT_FILE on lines 1-3" do
      file = write_file("exempt.ex", """
      # I18N:EXEMPT_FILE source-code only translations table — ticket #123
      defmodule MyApp.Translations do
        defp t(:foo, "cs"), do: "Foo"
      end
      """)

      findings = Audit.scan_path(file)
      assert findings == []
    end

    test "respects @moduledoc false" do
      file = write_file("internal.ex", """
      defmodule MyApp.Internal do
        @moduledoc false
        defp t(:foo, "cs"), do: "Foo"
      end
      """)

      findings = Audit.scan_path(file)
      assert findings == []
    end
  end

  describe "scan_path/1 — auto-exempted paths" do
    test "does NOT flag files in /test/" do
      File.mkdir_p!(Path.join(@tmp_root, "some_app/test"))
      file = Path.join(@tmp_root, "some_app/test/fixture.ex")
      File.write!(file, """
      defmodule MyApp.Fixture do
        defp t(:foo, "cs"), do: "Foo"
      end
      """)

      findings = Audit.scan_path(file)
      assert findings == []
    end

    test "does NOT flag files in priv/gettext/" do
      File.mkdir_p!(Path.join(@tmp_root, "some_app/priv/gettext/cs/LC_MESSAGES"))
      file = Path.join(@tmp_root, "some_app/priv/gettext/cs/LC_MESSAGES/default.ex")
      File.write!(file, """
      # arbitrary content with locale strings — should be skipped
      defp t(_, "cs"), do: "Foo"
      """)

      findings = Audit.scan_path(file)
      assert findings == []
    end

    test "does NOT flag files in /sites/promo/" do
      File.mkdir_p!(Path.join(@tmp_root, "sites/promo/some/dir"))
      file = Path.join(@tmp_root, "sites/promo/some/dir/x.ex")
      File.write!(file, """
      defp t(_, "cs"), do: "x"
      """)

      assert Audit.scan_path(file) == []
    end
  end

  describe "scan_path/1 — recursive directory walk" do
    test "walks a directory and finds violations across multiple files" do
      dir = Path.join(@tmp_root, "scan_dir")
      File.mkdir_p!(dir)

      Enum.each(1..3, fn i ->
        File.write!(Path.join(dir, "f#{i}.ex"), """
        defmodule MyApp.S#{i} do
          defp t(:x, "cs"), do: "x"
        end
        """)
      end)

      findings = Audit.scan_path(dir)
      string_dispatch = Enum.filter(findings, &(&1.kind == :locale_dispatch_string))
      assert length(string_dispatch) == 3
    end
  end

  describe "scan_path/1 — heex hardcoded Czech" do
    test "flags Czech diacritics in .heex files" do
      file = write_file("template.heex", """
      <div>
        <span>Vítáme vás v aplikaci</span>
      </div>
      """)

      findings = Audit.scan_path(file)
      assert Enum.any?(findings, &(&1.kind == :hardcoded_czech))
    end

    test "does NOT flag Czech in .ex files (Phase 1 scope: heex only)" do
      file = write_file("ex_with_czech.ex", """
      defmodule MyApp.Doc do
        @moduledoc "Tento modul obsluhuje něco česky"
        def hello, do: :ok
      end
      """)

      findings = Audit.scan_path(file)
      refute Enum.any?(findings, &(&1.kind == :hardcoded_czech))
    end
  end

  describe "finding map shape" do
    test "every finding has the canonical fields" do
      file = write_file("shape.ex", """
      defmodule MyApp.Bad do
        defp risk_label(:high, "cs"), do: "Vysoké"
      end
      """)

      [finding] = Enum.filter(Audit.scan_path(file), &(&1.kind == :locale_dispatch_string))

      for key <- [:kind, :severity, :app, :file, :line, :snippet, :marker] do
        assert Map.has_key?(finding, key), "missing key: #{key}"
      end

      assert finding.severity == "HIGH"
      assert is_integer(finding.line)
    end
  end

  defp write_file(name, contents) do
    path = Path.join(@tmp_root, name)
    File.write!(path, contents)
    path
  end
end
