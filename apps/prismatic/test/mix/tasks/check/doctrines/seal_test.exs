# TACH:EXEMPT - Enforcement infrastructure test
# SEAL:EXEMPT - Test file contains intentional security anti-patterns for validation
defmodule Mix.Tasks.Check.Doctrines.SealTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Check.Doctrines.Seal

  @moduletag :unit

  @test_lib_dir "apps/prismatic/lib/_seal_test_tmp"

  setup do
    File.mkdir_p!(@test_lib_dir)

    on_exit(fn ->
      File.rm_rf!(@test_lib_dir)
    end)
  end

  defp write_lib_file(content) do
    # Seal.check/2 filters to lib/ files only via Helpers.lib_files_only/1
    # which matches paths containing "/lib/". Place temp files in a lib/ dir.
    path = Path.join(@test_lib_dir, "seal_test_#{:erlang.unique_integer([:positive])}.ex")
    File.write!(path, content)
    path
  end

  # ============================================================
  # Injection Checks (OWASP A03)
  # ============================================================

  describe "SQL_INJECTION" do
    test "honors line-scoped # SEAL:RAW_SQL_OK marker" do
      file =
        write_lib_file(~S"""
        defmodule Foo do
          def bar(value) do
            # SEAL:RAW_SQL_OK - whitelisted internal admin diagnostic query
            fragment("column = '#{value}'")
          end
        end
        """)

      result = Seal.check([file], [])

      sql =
        case result do
          :ok -> []
          {:violations, vs} -> Enum.filter(vs, &(&1.check == "SQL_INJECTION"))
        end

      assert sql == []
    end

    test "honors short-form alias # SEAL:SQL_INJECTION_OK" do
      file =
        write_lib_file(~S"""
        defmodule Foo do
          def bar(value) do
            # SEAL:SQL_INJECTION_OK - admin tool, raw SQL approved
            fragment("column = '#{value}'")
          end
        end
        """)

      result = Seal.check([file], [])

      sql =
        case result do
          :ok -> []
          {:violations, vs} -> Enum.filter(vs, &(&1.check == "SQL_INJECTION"))
        end

      assert sql == []
    end

    test "line-scoped marker only affects nearby violations (file-scope still exempts the whole file)" do
      # Two SQL injections in same file, one with a line-scoped marker.
      # File-scope marker would silence both; with no file-scope marker present,
      # only the line-scoped one is suppressed.
      file =
        write_lib_file(~S"""
        defmodule Foo do
          def bar(value) do
            # SEAL:SQL_INJECTION_OK - admin tool, raw SQL approved
            fragment("column = '#{value}'")
          end

          def baz(value) do
            fragment("other_column = '#{value}'")
          end
        end
        """)

      assert {:violations, vs} = Seal.check([file], [])
      sql = Enum.filter(vs, &(&1.check == "SQL_INJECTION"))
      assert length(sql) == 1
    end

    test "detects fragment with interpolation" do
      file =
        write_lib_file(~S"""
        defmodule Foo do
          def bar(value) do
            fragment("column = '#{value}'")
          end
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "SQL_INJECTION"))
    end

    test "detects Repo.query with interpolation" do
      file =
        write_lib_file(~S"""
        defmodule Foo do
          def bar(id) do
            Repo.query("SELECT * FROM users WHERE id = #{id}")
          end
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "SQL_INJECTION"))
    end

    test "allows parameterized fragment" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(value) do
            fragment("column = ?", ^value)
          end
        end
        """)

      assert Seal.check([file], []) == :ok
    end

    test "respects SEAL:RAW_SQL_OK marker" do
      file =
        write_lib_file(~S"""
        # SEAL:RAW_SQL_OK
        defmodule Foo do
          def bar(value), do: fragment("col = '#{value}'")
        end
        """)

      assert Seal.check([file], []) == :ok
    end
  end

  describe "CODE_INJECTION" do
    test "detects Code.eval_string" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(code), do: Code.eval_string(code)
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "CODE_INJECTION"))
    end

    test "detects Code.compile_string" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(code), do: Code.compile_string(code)
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "CODE_INJECTION"))
    end

    test "respects SEAL:CODE_EVAL_OK marker" do
      file =
        write_lib_file("""
        # SEAL:CODE_EVAL_OK
        defmodule Foo do
          def bar(code), do: Code.eval_string(code)
        end
        """)

      assert Seal.check([file], []) == :ok
    end
  end

  describe "COMMAND_INJECTION" do
    test "detects System.cmd with interpolation" do
      file =
        write_lib_file(~S"""
        defmodule Foo do
          def bar(dir), do: System.cmd("ls", ["-la", "#{dir}/files"])
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "COMMAND_INJECTION"))
    end

    test "allows System.cmd with explicit args" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(dir), do: System.cmd("ls", ["-la", dir])
        end
        """)

      assert Seal.check([file], []) == :ok
    end
  end

  # ============================================================
  # Access Control Checks (OWASP A01)
  # ============================================================

  describe "OPEN_REDIRECT" do
    test "detects redirect with conn.params" do
      file =
        write_lib_file(~S"""
        defmodule Foo do
          def bar(conn), do: redirect(conn, to: conn.params["next"])
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "OPEN_REDIRECT"))
    end
  end

  describe "MASS_ASSIGNMENT" do
    test "detects changeset with conn.params" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(conn), do: User.changeset(%User{}, conn.params)
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "MASS_ASSIGNMENT"))
    end

    test "allows filtered params" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(conn) do
            attrs = Map.take(conn.params, ["name", "email"])
            User.changeset(%User{}, attrs)
          end
        end
        """)

      assert Seal.check([file], []) == :ok
    end
  end

  # ============================================================
  # Sensitive Data Checks (OWASP A02)
  # ============================================================

  describe "HARDCODED_SECRET" do
    test "detects hardcoded api_key" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar, do: api_key = "***REMOVED***"
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "HARDCODED_SECRET"))
    end

    test "detects hardcoded password" do
      file =
        write_lib_file("""
        defmodule Foo do
          def connect, do: password = "SuperSecretPassword123!"
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "HARDCODED_SECRET"))
    end

    test "allows System.get_env" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar, do: api_key = System.get_env("API_KEY")
        end
        """)

      assert Seal.check([file], []) == :ok
    end
  end

  describe "LOG_SENSITIVE" do
    test "detects password in Logger output" do
      file =
        write_lib_file(~S"""
        defmodule Foo do
          def bar(password) do
            Logger.info("Login with password: #{password}")
          end
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "LOG_SENSITIVE"))
    end

    test "allows redacted logging" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(user_id) do
            Logger.info("Login attempt for user: \#{user_id}")
          end
        end
        """)

      assert Seal.check([file], []) == :ok
    end
  end

  # ============================================================
  # v3.0 STEROIDS Checks
  # ============================================================

  describe "TIMING_ATTACK" do
    test "detects == comparison with token variable" do
      file =
        write_lib_file("""
        defmodule Foo do
          def verify(provided, token) do
            provided == token
          end
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "TIMING_ATTACK"))
    end

    test "detects == with webhook_secret" do
      file =
        write_lib_file("""
        defmodule Foo do
          def check(input, webhook_secret) do
            input == webhook_secret
          end
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "TIMING_ATTACK"))
    end

    test "allows Plug.Crypto.secure_compare" do
      file =
        write_lib_file("""
        defmodule Foo do
          def verify(provided, token) do
            Plug.Crypto.secure_compare(provided, token)
          end
        end
        """)

      assert Seal.check([file], []) == :ok
    end

    test "respects SEAL:TIMING_OK marker" do
      file =
        write_lib_file("""
        # SEAL:TIMING_OK
        defmodule Foo do
          def verify(provided, token), do: provided == token
        end
        """)

      assert Seal.check([file], []) == :ok
    end
  end

  describe "IO_INSPECT_PROD" do
    test "detects IO.inspect" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(data), do: IO.inspect(data)
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "IO_INSPECT_PROD"))
    end

    test "detects dbg()" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(data), do: dbg(data)
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "IO_INSPECT_PROD"))
    end

    test "respects SEAL:IO_INSPECT_OK marker" do
      file =
        write_lib_file("""
        # SEAL:IO_INSPECT_OK
        defmodule Foo do
          def bar(data), do: IO.inspect(data)
        end
        """)

      assert Seal.check([file], []) == :ok
    end
  end

  describe "JSON_ATOM_KEYS" do
    test "detects Jason.decode with keys: :atoms" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(json), do: Jason.decode(json, keys: :atoms)
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "JSON_ATOM_KEYS"))
    end

    test "allows Jason.decode with keys: :strings" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(json), do: Jason.decode(json, keys: :strings)
        end
        """)

      assert Seal.check([file], []) == :ok
    end
  end

  describe "PERMISSIVE_CORS" do
    test "detects wildcard access-control-allow-origin" do
      file =
        write_lib_file(~S"""
        defmodule Foo do
          def bar(conn) do
            put_resp_header(conn, "access-control-allow-origin", "*")
          end
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "PERMISSIVE_CORS"))
    end

    test "allows specific origin" do
      file =
        write_lib_file(~S"""
        defmodule Foo do
          def bar(conn) do
            put_resp_header(conn, "access-control-allow-origin", "https://example.com")
          end
        end
        """)

      assert Seal.check([file], []) == :ok
    end
  end

  describe "INSECURE_RANDOM" do
    test "detects :rand.uniform" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar, do: :rand.uniform(1000)
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "INSECURE_RANDOM"))
    end

    test "allows :crypto.strong_rand_bytes" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar, do: :crypto.strong_rand_bytes(32)
        end
        """)

      assert Seal.check([file], []) == :ok
    end
  end

  # ============================================================
  # File-Level Exemptions
  # ============================================================

  describe "SEAL:EXEMPT" do
    test "exempts entire file from all checks" do
      file =
        write_lib_file(~S"""
        # SEAL:EXEMPT
        defmodule Foo do
          def bar(value), do: fragment("col = '#{value}'")
          def baz(code), do: Code.eval_string(code)
          def qux, do: api_key = "***REMOVED***"
        end
        """)

      assert Seal.check([file], []) == :ok
    end
  end

  # ============================================================
  # Deserialization Checks (OWASP A08)
  # ============================================================

  describe "UNSAFE_DESERIALIZATION" do
    test "detects binary_to_term without :safe" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(data), do: :erlang.binary_to_term(data)
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "UNSAFE_DESERIALIZATION"))
    end

    test "accepts binary_to_term with :safe in the argument list" do
      # Regression: the detector's lookahead used to scan past the closing
      # paren, so `:erlang.binary_to_term(data, [:safe])` — the exact form the
      # violation message prescribes — was itself flagged.
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(data), do: :erlang.binary_to_term(data, [:safe])
        end
        """)

      assert Seal.check([file], []) == :ok
    end

    test "still detects unsafe call on a line that mentions :safe later" do
      file =
        write_lib_file("""
        defmodule Foo do
          def bar(data), do: {:erlang.binary_to_term(data), [:safe]}
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "UNSAFE_DESERIALIZATION"))
    end
  end

  describe "SSRF" do
    test "detects HTTPoison.get with user-controlled URL" do
      file =
        write_lib_file(~S"""
        defmodule Foo do
          def bar(params) do
            HTTPoison.get("#{params["url"]}/api")
          end
        end
        """)

      assert {:violations, violations} = Seal.check([file], [])
      assert Enum.any?(violations, &(&1.check == "SSRF"))
    end
  end

  defp code_injection_lines(result) do
    case result do
      :ok -> []
      {:violations, vs} -> for %{check: "CODE_INJECTION", line: line} <- vs, do: line
    end
  end

  describe "code-loading primitives ADR-0111 gates (#2050)" do
    # The pattern matched only Code.eval_string/eval_quoted/eval_file/compile_string, so a
    # new :code.load_binary/3 call site — the exact capability ADR-0111 decision 3 requires
    # to sit behind a refusable check — passed SEAL clean.
    #
    # These tests go through Seal.check/2 on a real lib file, not through a copy of the
    # regex: a copy keeps passing when the production pattern is reverted, so it could
    # never catch the regression it exists for.
    test "every loader primitive the ADR names is flagged" do
      for call <- [
            "Code.eval_string(s)",
            "Code.compile_quoted(ast)",
            "Code.compile_file(p)",
            "Code.require_file(p)",
            ":code.load_binary(m, f, b)",
            ":code.load_file(m)",
            ":code.load_abs(p)",
            "Module.create(A, q, e)",
            "Code.eval_quoted_with_env(q, [], e)",
            "Enum.map(p, &Code.eval_string/1)",
            "Enum.map(p, &:code.load_binary/3)",
            "Enum.map(p, &Module.create/3)"
          ] do
        file =
          write_lib_file("""
          defmodule Foo do
            def bar(m, f, b, s, ast, p, q, e), do: #{call}
          end
          """)

        assert code_injection_lines(Seal.check([file], [])) == [2],
               "#{call} must produce one CODE_INJECTION violation on line 2"
      end
    end

    test "a module whose name merely ends in Module is not flagged" do
      # Without the (?<![\w.]) lookbehind, `Module\.create\(` matches any identifier
      # ending in "Module" followed by .create( — a context module with a create/1 would
      # have tripped CODE_INJECTION across the repository.
      for call <- [
            "SomeModule.create(x)",
            "UserModule.create(attrs)",
            "MyModule.create()",
            "Modules.create(x)",
            ":other_code.load_binary(a)",
            "Enum.map(x, &SomeModule.create/1)",
            "\"see Code.eval_string/1\""
          ] do
        file =
          write_lib_file("""
          defmodule Foo do
            def bar(x, attrs, a), do: #{call}
          end
          """)

        assert code_injection_lines(Seal.check([file], [])) == [],
               "#{call} must not be flagged as CODE_INJECTION"
      end
    end

    test "SEAL:CODE_EVAL_OK still suppresses a newly matched loader form" do
      file =
        write_lib_file("""
        defmodule Foo do
          # SEAL:CODE_EVAL_OK - trusted, repository-local path
          def bar(p), do: Code.require_file(p)
        end
        """)

      assert code_injection_lines(Seal.check([file], [])) == []
    end
  end
end
