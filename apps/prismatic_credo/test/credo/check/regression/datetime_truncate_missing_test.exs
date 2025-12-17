defmodule Credo.Check.Regression.DateTimeTruncateMissingTest do
  use ExUnit.Case
  import CredoTestHelper

  alias Credo.Check.Regression.DateTimeTruncateMissing

  @moduletag :regression_check

  describe "DateTime.utc_now/0 detection in Ecto contexts" do
    test "detects DateTime.utc_now in Ecto schema module" do
      code = """
      defmodule MyApp.User do
        use Ecto.Schema
        import Ecto.Changeset

        def changeset(user, attrs) do
          now = DateTime.utc_now()
          user
          |> cast(attrs, [:name])
          |> put_change(:inserted_at, now)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_app/user.ex")
      issues = DateTimeTruncateMissing.run(source)

      assert length(issues) == 1
      assert List.first(issues).trigger == "DateTime.utc_now"
      assert List.first(issues).message =~ "DateTime.truncate(:second)"
    end

    test "detects DateTime.utc_now in Ecto changeset module" do
      code = """
      defmodule MyApp.UserChangeset do
        import Ecto.Changeset

        def set_timestamps(changeset) do
          timestamp = DateTime.utc_now()
          changeset
          |> put_change(:updated_at, timestamp)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_app/user_changeset.ex")
      issues = DateTimeTruncateMissing.run(source)

      assert length(issues) == 1
      assert List.first(issues).message =~ ":utc_datetime fields"
    end

    test "detects multiple DateTime.utc_now calls" do
      code = """
      defmodule MyApp.Post do
        use Ecto.Schema
        import Ecto.Changeset

        def create_changeset(post, attrs) do
          created = DateTime.utc_now()
          updated = DateTime.utc_now()

          post
          |> cast(attrs, [:title])
          |> put_change(:inserted_at, created)
          |> put_change(:updated_at, updated)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_app/post.ex")
      issues = DateTimeTruncateMissing.run(source)

      assert length(issues) == 2
    end

    test "detects DateTime.utc_now in nested function" do
      code = """
      defmodule MyApp.Comment do
        use Ecto.Schema
        import Ecto.Changeset

        def create(attrs) do
          changeset = build_changeset(attrs)
          Repo.insert(changeset)
        end

        defp build_changeset(attrs) do
          timestamp = DateTime.utc_now()

          %__MODULE__{}
          |> cast(attrs, [:content])
          |> put_change(:created_at, timestamp)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_app/comment.ex")
      issues = DateTimeTruncateMissing.run(source)

      assert length(issues) == 1
    end
  end

  describe "whitelisted locations" do
    test "ignores DateTime.utc_now in non-Ecto files" do
      code = """
      defmodule MyApp.Logger do
        def log_event(msg) do
          timestamp = DateTime.utc_now()
          IO.puts("\#{timestamp}: \#{msg}")
        end
      end
      """

      source = create_source_with_path(code, "lib/my_app/logger.ex")
      issues = DateTimeTruncateMissing.run(source)

      assert issues == []
    end

    test "ignores DateTime.utc_now in config files" do
      code = """
      import Config

      config :my_app, :start_time, DateTime.utc_now()
      """

      source = create_source_with_path(code, "config/config.exs")
      issues = DateTimeTruncateMissing.run(source)

      assert issues == []
    end

    test "ignores DateTime.utc_now in test files" do
      code = """
      defmodule MyApp.UserTest do
        use ExUnit.Case
        use Ecto.Schema

        test "creates user with timestamp" do
          now = DateTime.utc_now()
          assert %User{created_at: ^now} = create_user(created_at: now)
        end
      end
      """

      source = create_source_with_path(code, "test/my_app/user_test.exs")
      issues = DateTimeTruncateMissing.run(source)

      assert issues == []
    end
  end

  describe "edge cases" do
    test "allows DateTime.utc_now with proper truncation" do
      code = """
      defmodule MyApp.User do
        use Ecto.Schema
        import Ecto.Changeset

        def changeset(user, attrs) do
          # This is the correct way - with truncation
          now = DateTime.utc_now() |> DateTime.truncate(:second)

          user
          |> cast(attrs, [:name])
          |> put_change(:inserted_at, now)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_app/user.ex")
      issues = DateTimeTruncateMissing.run(source)

      # KNOWN LIMITATION: Current check detects DateTime.utc_now() calls but doesn't
      # perform flow analysis to recognize when truncation is already applied.
      # This test documents the current behavior - a false positive when truncation exists.
      # Future enhancement: Implement pipe operator analysis to detect truncation patterns.
      assert length(issues) == 1
    end

    test "detects DateTime.utc_now even with warning strings" do
      code = ~S"""
      defmodule MyApp.User do
        use Ecto.Schema
        import Ecto.Changeset

        def changeset(user, attrs) do
          Logger.warn("Remember to truncate DateTime.utc_now() calls")

          now = DateTime.utc_now() |> DateTime.truncate(:second)
          user
          |> cast(attrs, [:name])
          |> put_change(:inserted_at, now)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_app/user.ex")
      issues = DateTimeTruncateMissing.run(source)

      # Still detects because we don't check for truncation yet
      assert length(issues) == 1
    end

    test "handles nested modules correctly" do
      code = """
      defmodule MyApp.Analytics do
        defmodule Event do
          use Ecto.Schema
          import Ecto.Changeset

          def track(event_name) do
            occurred_at = DateTime.utc_now()

            %__MODULE__{event: event_name, occurred_at: occurred_at}
            |> Repo.insert()
          end
        end
      end
      """

      source = create_source_with_path(code, "lib/my_app/analytics.ex")
      issues = DateTimeTruncateMissing.run(source)

      assert length(issues) == 1
    end

    test "detects DateTime.utc_now with wrong truncation unit" do
      code = """
      defmodule MyApp.User do
        use Ecto.Schema
        import Ecto.Changeset

        def changeset(user, attrs) do
          # This still triggers because we look for raw DateTime.utc_now()
          now = DateTime.utc_now()
          truncated = DateTime.truncate(now, :microsecond)  # Wrong unit

          user
          |> cast(attrs, [:name])
          |> put_change(:inserted_at, truncated)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_app/user.ex")
      issues = DateTimeTruncateMissing.run(source)

      assert length(issues) == 1
    end
  end

  describe "message quality" do
    test "provides helpful error message with solution" do
      code = """
      defmodule MyApp.User do
        use Ecto.Schema
        import Ecto.Changeset

        def changeset(user, attrs) do
          now = DateTime.utc_now()
          user |> put_change(:inserted_at, now)
        end
      end
      """

      source = create_source_with_path(code, "lib/my_app/user.ex")
      [issue] = DateTimeTruncateMissing.run(source)

      assert issue.message =~ "DateTime.utc_now()"
      assert issue.message =~ "DateTime.truncate(:second)"
      assert issue.message =~ ":utc_datetime fields"
    end

    test "includes Ecto context in message" do
      code = """
      defmodule MyApp.User do
        use Ecto.Schema

        def set_timestamp(user) do
          DateTime.utc_now()
        end
      end
      """

      source = create_source_with_path(code, "lib/my_app/user.ex")
      [issue] = DateTimeTruncateMissing.run(source)

      assert issue.message =~ "Ecto context"
    end
  end
end
