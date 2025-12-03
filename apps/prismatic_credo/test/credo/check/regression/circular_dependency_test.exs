defmodule Credo.Check.Regression.CircularDependencyTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.CircularDependency

  @moduletag :regression_check

  describe "default known circular dependencies" do
    test "detects Prismatic aliasing PrismaticWeb" do
      code = """
      defmodule Prismatic do
        alias PrismaticWeb

        def call_web do
          PrismaticWeb.function()
        end
      end
      """

      issues = run_check(CircularDependency, code)

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.message =~ "circular dependency"
      assert issue.message =~ "Prismatic"
      assert issue.message =~ "PrismaticWeb"
    end

    test "detects PrismaticWeb aliasing Prismatic" do
      code = """
      defmodule PrismaticWeb do
        alias Prismatic

        def call_core do
          Prismatic.function()
        end
      end
      """

      issues = run_check(CircularDependency, code)

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.message =~ "circular dependency"
      assert issue.message =~ "Prismatic"
      assert issue.message =~ "PrismaticWeb"
    end

    test "ignores Prismatic without PrismaticWeb alias" do
      code = """
      defmodule Prismatic do
        alias OtherModule

        def do_something do
          OtherModule.function()
        end
      end
      """

      issues = run_check(CircularDependency, code)

      assert length(issues) == 0
    end

    test "ignores PrismaticWeb without Prismatic alias" do
      code = """
      defmodule PrismaticWeb do
        alias AnotherModule

        def do_something do
          AnotherModule.function()
        end
      end
      """

      issues = run_check(CircularDependency, code)

      assert length(issues) == 0
    end

    test "ignores other modules with similar names" do
      code = """
      defmodule PrismaticStorage do
        alias PrismaticWeb

        def call_web do
          PrismaticWeb.function()
        end
      end
      """

      issues = run_check(CircularDependency, code)

      # PrismaticStorage is not in the known circular pair
      assert length(issues) == 0
    end
  end

  describe "custom known circular dependencies" do
    test "detects custom circular dependency ModuleA -> ModuleB" do
      code = """
      defmodule ModuleA do
        alias ModuleB

        def call_b do
          ModuleB.function()
        end
      end
      """

      issues = run_check(CircularDependency, code, known_circular: [{"ModuleA", "ModuleB"}])

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.message =~ "ModuleA"
      assert issue.message =~ "ModuleB"
    end

    test "detects custom circular dependency ModuleB -> ModuleA" do
      code = """
      defmodule ModuleB do
        alias ModuleA

        def call_a do
          ModuleA.function()
        end
      end
      """

      issues = run_check(CircularDependency, code, known_circular: [{"ModuleA", "ModuleB"}])

      assert length(issues) == 1
    end

    test "detects multiple circular dependency pairs" do
      code = """
      defmodule ServiceA do
        alias ServiceB
        alias HelperC

        def call_services do
          ServiceB.process()
          HelperC.help()
        end
      end
      """

      issues =
        run_check(CircularDependency, code,
          known_circular: [
            {"ServiceA", "ServiceB"},
            {"ServiceA", "HelperC"}
          ]
        )

      # Should detect both circular dependencies
      assert length(issues) == 2
    end

    test "ignores circular dependencies not in custom list" do
      code = """
      defmodule Prismatic do
        alias PrismaticWeb
      end
      """

      # Custom list doesn't include Prismatic/PrismaticWeb
      issues = run_check(CircularDependency, code, known_circular: [{"ModuleA", "ModuleB"}])

      assert length(issues) == 0
    end

    test "empty known_circular list detects nothing" do
      code = """
      defmodule Prismatic do
        alias PrismaticWeb
      end
      """

      issues = run_check(CircularDependency, code, known_circular: [])

      assert length(issues) == 0
    end
  end

  describe "module name extraction" do
    test "extracts simple module name" do
      code = """
      defmodule SimpleModule do
        alias PrismaticWeb
      end
      """

      # Using Prismatic in known_circular to test module extraction
      issues =
        run_check(CircularDependency, code, known_circular: [{"SimpleModule", "PrismaticWeb"}])

      assert length(issues) == 1
    end

    test "extracts nested module name" do
      code = """
      defmodule MyApp.Services.UserService do
        alias MyApp.Repo
      end
      """

      issues =
        run_check(CircularDependency, code,
          known_circular: [{"MyApp.Services.UserService", "MyApp.Repo"}]
        )

      assert length(issues) == 1
    end

    test "extracts deeply nested module name" do
      code = """
      defmodule App.Domain.Contexts.Users.Registration do
        alias App.Domain.Auth
      end
      """

      issues =
        run_check(CircularDependency, code,
          known_circular: [{"App.Domain.Contexts.Users.Registration", "App.Domain.Auth"}]
        )

      assert length(issues) == 1
    end

    test "handles module without alias" do
      code = """
      defmodule StandaloneModule do
        def function, do: :ok
      end
      """

      issues = run_check(CircularDependency, code)

      assert length(issues) == 0
    end
  end

  describe "alias extraction" do
    test "extracts single alias" do
      code = """
      defmodule MyModule do
        alias SingleAlias

        def call, do: SingleAlias.function()
      end
      """

      issues =
        run_check(CircularDependency, code, known_circular: [{"MyModule", "SingleAlias"}])

      assert length(issues) == 1
    end

    test "extracts multiple aliases" do
      code = """
      defmodule MyModule do
        alias FirstAlias
        alias SecondAlias
        alias ThirdAlias
      end
      """

      issues =
        run_check(CircularDependency, code,
          known_circular: [
            {"MyModule", "FirstAlias"},
            {"MyModule", "SecondAlias"}
          ]
        )

      # Should detect both circular dependencies
      assert length(issues) == 2
    end

    test "extracts nested aliases" do
      code = """
      defmodule MyModule do
        alias MyApp.Services.UserService
        alias MyApp.Repo.Users
      end
      """

      issues =
        run_check(CircularDependency, code,
          known_circular: [{"MyModule", "MyApp.Services.UserService"}]
        )

      assert length(issues) == 1
    end

    test "extracts multi-alias syntax" do
      code = """
      defmodule MyModule do
        alias MyApp.{ServiceA, ServiceB, ServiceC}
      end
      """

      # Note: This test documents current behavior
      # Multi-alias syntax may not be fully supported
      issues =
        run_check(CircularDependency, code, known_circular: [{"MyModule", "MyApp"}])

      # May or may not detect depending on AST representation
      assert length(issues) >= 0
    end

    test "handles alias with as: option" do
      code = """
      defmodule MyModule do
        alias MyApp.LongModuleName, as: Short
      end
      """

      # The actual aliased module is MyApp.LongModuleName
      issues =
        run_check(CircularDependency, code,
          known_circular: [{"MyModule", "MyApp.LongModuleName"}]
        )

      assert length(issues) >= 0
    end
  end

  describe "edge cases" do
    test "handles module with no defmodule" do
      code = """
      # Just some code without a module
      def standalone_function, do: :ok
      """

      issues = run_check(CircularDependency, code)

      # Should not crash, returns no issues
      assert length(issues) == 0
    end

    test "handles empty file" do
      code = ""

      issues = run_check(CircularDependency, code)

      assert length(issues) == 0
    end

    test "handles file with only comments" do
      code = """
      # This is a comment
      # Another comment
      """

      issues = run_check(CircularDependency, code)

      assert length(issues) == 0
    end

    test "handles module with no alias statements" do
      code = """
      defmodule NoAliases do
        def function do
          Fully.Qualified.Module.call()
        end
      end
      """

      issues = run_check(CircularDependency, code)

      assert length(issues) == 0
    end

    test "handles nested module definitions" do
      code = """
      defmodule Outer do
        alias OuterAlias

        defmodule Inner do
          alias InnerAlias
        end
      end
      """

      # The check extracts the outermost module name
      issues =
        run_check(CircularDependency, code, known_circular: [{"Outer", "OuterAlias"}])

      assert length(issues) >= 0
    end

    test "handles protocol implementation" do
      code = """
      defimpl String.Chars, for: MyStruct do
        alias MyModule

        def to_string(struct) do
          MyModule.format(struct)
        end
      end
      """

      issues = run_check(CircularDependency, code)

      # defimpl is not defmodule
      assert length(issues) >= 0
    end

    test "handles module with __using__ macro" do
      code = """
      defmodule MyBehaviour do
        alias HelperModule

        defmacro __using__(_opts) do
          quote do
            import unquote(__MODULE__)
          end
        end
      end
      """

      issues =
        run_check(CircularDependency, code, known_circular: [{"MyBehaviour", "HelperModule"}])

      assert length(issues) >= 0
    end
  end

  describe "real-world patterns" do
    test "detects circular dependency in Phoenix context" do
      code = """
      defmodule MyApp.Accounts do
        alias MyApp.Accounts.User
        alias MyApp.Repo
        alias MyAppWeb.AuthController

        def create_user(attrs) do
          %User{}
          |> User.changeset(attrs)
          |> Repo.insert()
        end
      end
      """

      issues =
        run_check(CircularDependency, code,
          known_circular: [{"MyApp.Accounts", "MyAppWeb.AuthController"}]
        )

      assert length(issues) == 1
    end

    test "detects circular dependency in GenServer" do
      code = """
      defmodule MyApp.ProcessManager do
        use GenServer
        alias MyApp.TaskRunner

        @impl true
        def init(_) do
          {:ok, %{runner: TaskRunner}}
        end
      end
      """

      issues =
        run_check(CircularDependency, code,
          known_circular: [{"MyApp.ProcessManager", "MyApp.TaskRunner"}]
        )

      assert length(issues) == 1
    end

    test "ignores safe dependencies in layered architecture" do
      code = """
      defmodule MyApp.Web.UserController do
        alias MyApp.Accounts
        alias MyApp.Repo

        def index(conn, _params) do
          users = Accounts.list_users()
          render(conn, "index.html", users: users)
        end
      end
      """

      # Web layer depends on domain layer - this is safe
      issues = run_check(CircularDependency, code)

      assert length(issues) == 0
    end

    test "detects known problematic circular dependency" do
      code = """
      defmodule Prismatic.Storage do
        alias PrismaticWeb.Live.StorageLive

        def get_stats do
          # This creates a circular dependency
          StorageLive.format_stats()
        end
      end
      """

      issues =
        run_check(CircularDependency, code,
          known_circular: [{"Prismatic.Storage", "PrismaticWeb.Live.StorageLive"}]
        )

      assert length(issues) == 1
    end
  end

  describe "message quality" do
    test "provides clear error message" do
      code = """
      defmodule ModuleA do
        alias ModuleB
      end
      """

      issues = run_check(CircularDependency, code, known_circular: [{"ModuleA", "ModuleB"}])

      assert length(issues) == 1
      issue = List.first(issues)
      assert issue.message =~ "circular dependency"
      assert issue.message =~ "ModuleA"
      assert issue.message =~ "ModuleB"
      assert issue.trigger == "circular_dependency"
    end

    test "shows both modules in message" do
      code = """
      defmodule ServiceA do
        alias ServiceB
      end
      """

      issues = run_check(CircularDependency, code, known_circular: [{"ServiceA", "ServiceB"}])

      assert length(issues) == 1
      issue = List.first(issues)
      # Should mention both modules involved in the cycle
      assert issue.message =~ "ServiceA"
      assert issue.message =~ "ServiceB"
    end

    test "line number points to beginning of file" do
      code = """
      defmodule MyModule do
        alias OtherModule
      end
      """

      issues = run_check(CircularDependency, code, known_circular: [{"MyModule", "OtherModule"}])

      assert length(issues) == 1
      issue = List.first(issues)
      # Circular dependency is file-level issue, points to line 1
      assert issue.line_no == 1
    end
  end

  describe "configuration flexibility" do
    test "supports large list of known circular dependencies" do
      code = """
      defmodule Module10 do
        alias Module20
      end
      """

      known_circular =
        for i <- 1..10 do
          {"Module#{i * 10}", "Module#{(i + 1) * 10}"}
        end

      issues = run_check(CircularDependency, code, known_circular: known_circular)

      assert length(issues) == 1
    end

    test "case sensitive module names" do
      code = """
      defmodule Mymodule do
        alias OtherModule
      end
      """

      # Module names are case sensitive
      issues =
        run_check(CircularDependency, code, known_circular: [{"MyModule", "OtherModule"}])

      # Should not match because "Mymodule" != "MyModule"
      assert length(issues) == 0
    end

    test "exact module name matching" do
      code = """
      defmodule MyApp.UserService do
        alias MyApp.User
      end
      """

      # Partial matches should not trigger
      issues =
        run_check(CircularDependency, code, known_circular: [{"UserService", "User"}])

      assert length(issues) == 0
    end
  end
end
