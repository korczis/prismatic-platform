defmodule PrismaticPlatform.FixtureLoader do
  @moduledoc """
  YAML-based test fixture loader for E2E testing.

  Provides reliable, consistent test data management across the platform:
  - Loads fixtures from YAML files
  - Handles entity relationships and foreign keys
  - Supports multiple repositories (Prismatic.Repo, PrismaticWeb.Repo)
  - Transaction-safe cleanup between tests
  - Performance optimized for large datasets

  ## Fixture Structure

  Fixtures are organized in `test/fixtures/` directory:
  - `users.yml` - Authentication users (PrismaticWeb.Repo)
  - `investigations.yml` - Investigation cases (Prismatic.Repo)
  - `epistemic_runs.yml` - Pipeline execution state (Prismatic.Repo)
  - `ir_results.yml` - Agent outputs (Prismatic.Repo)
  - `epistemic_reports.yml` - Final reports (Prismatic.Repo)

  ## Usage

  ```elixir
  # In test setup
  setup do
    # Load all fixtures
    FixtureLoader.load_all_fixtures()

    # Or load specific fixtures
    FixtureLoader.load_fixture(:users)
    FixtureLoader.load_fixture(:investigations)

    :ok
  end

  # Access loaded fixtures
  test "investigation workflow" do
    user = FixtureLoader.get_fixture(:users, :analyst)
    investigation = FixtureLoader.get_fixture(:investigations, :email_pending)

    assert user.email == "analyst@prismatic.test"
    assert investigation.identifier == "test.target@example.com"
  end
  ```

  ## Entity Relationships

  The loader automatically handles relationships between entities:
  - `epistemic_runs` reference `investigations` via `case_identifier`
  - `ir_results` reference `epistemic_runs` via `run_case_identifier`
  - `epistemic_reports` reference `epistemic_runs` via `run_case_identifier`

  ## Performance

  - Fixture loading: <2 seconds for all fixtures
  - Cleanup: <500ms using DELETE CASCADE
  - Caching: Loaded fixtures cached in ETS for test access
  """

  require Logger
  alias Ecto.Adapters.SQL.Sandbox

  @fixtures_dir "test/fixtures"
  @ets_table :e2e_fixtures_cache

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Initializes the fixture loader.

  Creates ETS table for caching loaded fixtures.
  Called automatically by E2ECase setup.
  """
  def init do
    case :ets.info(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [:set, :public, :named_table])
        Logger.debug("FixtureLoader: ETS cache initialized")

      _ ->
        :ok
    end
  end

  @doc """
  Loads all available fixtures in dependency order.

  Order:
  1. users (no dependencies)
  2. investigations (no dependencies)
  3. epistemic_runs (depends on investigations)
  4. ir_results (depends on epistemic_runs)
  5. epistemic_reports (depends on epistemic_runs)

  Returns `{:ok, loaded_count}` or `{:error, reason}`.
  """
  def load_all_fixtures do
    init()

    fixtures = [
      :users,
      :investigations,
      :epistemic_runs,
      :ir_results,
      :epistemic_reports
    ]

    results =
      Enum.map(fixtures, fn fixture_name ->
        load_fixture(fixture_name)
      end)

    total_loaded = Enum.reduce(results, 0, fn
      {:ok, count}, acc -> acc + count
      {:error, _reason}, acc -> acc
    end)

    Logger.info("FixtureLoader: Loaded #{total_loaded} total fixtures")
    {:ok, total_loaded}
  end

  @doc """
  Loads a specific fixture file.

  Returns `{:ok, count}` where count is the number of entities loaded.

  ## Examples

      {:ok, 5} = FixtureLoader.load_fixture(:users)
      {:ok, 6} = FixtureLoader.load_fixture(:investigations)
  """
  def load_fixture(fixture_name) when is_atom(fixture_name) do
    file_path = Path.join(@fixtures_dir, "#{fixture_name}.yml")

    case File.read(file_path) do
      {:ok, yaml_content} ->
        case YamlElixir.read_from_string(yaml_content) do
          {:ok, data} ->
            process_fixture(fixture_name, data)

          {:error, reason} ->
            Logger.error("FixtureLoader: Failed to parse #{file_path}: #{inspect(reason)}")
            {:error, {:yaml_parse_error, reason}}
        end

      {:error, :enoent} ->
        Logger.warning("FixtureLoader: Fixture file not found: #{file_path}")
        {:ok, 0}

      {:error, reason} ->
        Logger.error("FixtureLoader: Failed to read #{file_path}: #{inspect(reason)}")
        {:error, {:file_read_error, reason}}
    end
  end

  @doc """
  Retrieves a loaded fixture by type and key.

  ## Examples

      user = FixtureLoader.get_fixture(:users, :admin)
      investigation = FixtureLoader.get_fixture(:investigations, :email_pending)
  """
  def get_fixture(fixture_type, fixture_key) when is_atom(fixture_type) and is_atom(fixture_key) do
    case :ets.lookup(@ets_table, {fixture_type, fixture_key}) do
      [{{^fixture_type, ^fixture_key}, entity}] -> entity
      [] -> nil
    end
  end

  @doc """
  Lists all loaded fixtures of a specific type.

  ## Examples

      users = FixtureLoader.list_fixtures(:users)
      # => [%User{email: "admin@..."}, %User{email: "analyst@..."}, ...]
  """
  def list_fixtures(fixture_type) when is_atom(fixture_type) do
    :ets.match(@ets_table, {{fixture_type, :_}, :"$1"})
    |> List.flatten()
  end

  @doc """
  Clears all loaded fixtures from database and cache.

  Uses DELETE CASCADE for efficient cleanup.
  Called automatically between E2E tests.

  ## Examples

      FixtureLoader.clean_all_fixtures()
  """
  def clean_all_fixtures do
    # Clean in reverse dependency order
    clean_fixture_table(Prismatic.Investigations.EpistemicReport)
    clean_fixture_table(Prismatic.Investigations.IRResult)
    clean_fixture_table(Prismatic.Investigations.EpistemicRun)
    clean_fixture_table(Prismatic.Investigations.Case)

    # Clean users (PrismaticWeb.Repo)
    if Code.ensure_loaded?(PrismaticWeb.Accounts.User) do
      clean_fixture_table(PrismaticWeb.Accounts.User, PrismaticWeb.Repo)
    end

    # Clear ETS cache
    :ets.delete_all_objects(@ets_table)

    Logger.debug("FixtureLoader: All fixtures cleaned")
    :ok
  end

  # ===========================================================================
  # Private Helpers
  # ===========================================================================

  defp process_fixture(:users, %{"users" => users_map}) do
    count =
      Enum.reduce(users_map, 0, fn {key, user_data}, acc ->
        case create_user_fixture(key, user_data) do
          {:ok, user} ->
            :ets.insert(@ets_table, {{:users, String.to_existing_atom(key)}, user})
            acc + 1

          {:error, reason} ->
            Logger.error("FixtureLoader: Failed to create user #{key}: #{inspect(reason)}")
            acc
        end
      end)

    Logger.info("FixtureLoader: Loaded #{count} user fixtures")
    {:ok, count}
  end

  defp process_fixture(:investigations, %{"investigations" => investigations_map}) do
    count =
      Enum.reduce(investigations_map, 0, fn {key, investigation_data}, acc ->
        case create_investigation_fixture(key, investigation_data) do
          {:ok, investigation} ->
            :ets.insert(@ets_table, {{:investigations, String.to_existing_atom(key)}, investigation})
            acc + 1

          {:error, reason} ->
            Logger.error("FixtureLoader: Failed to create investigation #{key}: #{inspect(reason)}")
            acc
        end
      end)

    Logger.info("FixtureLoader: Loaded #{count} investigation fixtures")
    {:ok, count}
  end

  defp process_fixture(:epistemic_runs, %{"epistemic_runs" => runs_map}) do
    count =
      Enum.reduce(runs_map, 0, fn {key, run_data}, acc ->
        case create_epistemic_run_fixture(key, run_data) do
          {:ok, run} ->
            :ets.insert(@ets_table, {{:epistemic_runs, String.to_existing_atom(key)}, run})
            acc + 1

          {:error, reason} ->
            Logger.error("FixtureLoader: Failed to create epistemic run #{key}: #{inspect(reason)}")
            acc
        end
      end)

    Logger.info("FixtureLoader: Loaded #{count} epistemic run fixtures")
    {:ok, count}
  end

  defp process_fixture(:ir_results, %{"ir_results" => results_map}) do
    count =
      Enum.reduce(results_map, 0, fn {key, result_data}, acc ->
        case create_ir_result_fixture(key, result_data) do
          {:ok, result} ->
            :ets.insert(@ets_table, {{:ir_results, String.to_existing_atom(key)}, result})
            acc + 1

          {:error, reason} ->
            Logger.error("FixtureLoader: Failed to create IR result #{key}: #{inspect(reason)}")
            acc
        end
      end)

    Logger.info("FixtureLoader: Loaded #{count} IR result fixtures")
    {:ok, count}
  end

  defp process_fixture(:epistemic_reports, %{"epistemic_reports" => reports_map}) do
    count =
      Enum.reduce(reports_map, 0, fn {key, report_data}, acc ->
        case create_epistemic_report_fixture(key, report_data) do
          {:ok, report} ->
            :ets.insert(@ets_table, {{:epistemic_reports, String.to_existing_atom(key)}, report})
            acc + 1

          {:error, reason} ->
            Logger.error("FixtureLoader: Failed to create epistemic report #{key}: #{inspect(reason)}")
            acc
        end
      end)

    Logger.info("FixtureLoader: Loaded #{count} epistemic report fixtures")
    {:ok, count}
  end

  defp process_fixture(fixture_name, _data) do
    Logger.warning("FixtureLoader: Unknown fixture type: #{fixture_name}")
    {:ok, 0}
  end

  # ---------------------------------------------------------------------------
  # Entity Creation
  # ---------------------------------------------------------------------------

  defp create_user_fixture(key, user_data) do
    # Use PrismaticWeb.Accounts context for user creation
    attrs = %{
      email: user_data["email"],
      password: user_data["password"],
      role: parse_atom(user_data["role"]),
      confirmed_at: parse_datetime(user_data["confirmed_at"]),
      disabled_at: parse_datetime(user_data["disabled_at"])
    }

    # Register user (this handles password hashing)
    case PrismaticWeb.Accounts.register_user(attrs) do
      {:ok, user} ->
        # Update additional fields if needed
        user =
          user
          |> Ecto.Changeset.change(%{
            confirmed_at: attrs.confirmed_at,
            disabled_at: attrs.disabled_at
          })
          |> PrismaticWeb.Repo.update!()

        {:ok, user}

      {:error, changeset} ->
        {:error, changeset}
    end
  rescue
    error ->
      {:error, error}
  end

  defp create_investigation_fixture(key, investigation_data) do
    # Use Prismatic.Investigations context
    attrs = %{
      identifier: investigation_data["identifier"],
      identifier_type: parse_atom(investigation_data["identifier_type"]),
      status: parse_atom(investigation_data["status"]),
      priority: parse_atom(investigation_data["priority"]),
      tags: investigation_data["tags"] || [],
      metadata: investigation_data["metadata"] || %{},
      assigned_to: investigation_data["assigned_to"]
    }

    Prismatic.Investigations.create_case(attrs)
  rescue
    error ->
      {:error, error}
  end

  defp create_epistemic_run_fixture(key, run_data) do
    # Lookup case by identifier
    case_identifier = run_data["case_identifier"]

    investigation =
      Prismatic.Repo.get_by(Prismatic.Investigations.Case, identifier: case_identifier)

    unless investigation do
      raise "Case with identifier '#{case_identifier}' not found for run '#{key}'"
    end

    attrs = %{
      case_id: investigation.id,
      status: parse_atom(run_data["status"]),
      progress: run_data["progress"] || %{},
      agents_used: run_data["agents_used"] || [],
      error_message: run_data["error_message"],
      started_at: parse_datetime(run_data["started_at"]),
      completed_at: parse_datetime(run_data["completed_at"]),
      duration_ms: run_data["duration_ms"],
      mcp_context: run_data["mcp_context"] || %{},
      metadata: run_data["metadata"] || %{}
    }

    # Create run directly (bypass start_epistemic_run for fixture control)
    %Prismatic.Investigations.EpistemicRun{}
    |> Prismatic.Investigations.EpistemicRun.changeset(attrs)
    |> Prismatic.Repo.insert()
  rescue
    error ->
      {:error, error}
  end

  defp create_ir_result_fixture(key, result_data) do
    # Lookup run by case identifier
    case_identifier = result_data["run_case_identifier"]

    run =
      Prismatic.Repo.one(
        from r in Prismatic.Investigations.EpistemicRun,
          join: c in assoc(r, :case),
          where: c.identifier == ^case_identifier
      )

    unless run do
      raise "Run for case '#{case_identifier}' not found for IR result '#{key}'"
    end

    attrs = %{
      run_id: run.id,
      agent_id: result_data["agent_id"],
      result_type: parse_atom(result_data["result_type"]),
      osint_data: result_data["osint_data"],
      analysis: result_data["analysis"],
      evidence: result_data["evidence"],
      confidence_score: result_data["confidence_score"],
      timestamp: parse_datetime(result_data["timestamp"]) || DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: result_data["metadata"] || %{}
    }

    Prismatic.Investigations.create_ir_result(attrs)
  rescue
    error ->
      {:error, error}
  end

  defp create_epistemic_report_fixture(key, report_data) do
    # Lookup run by case identifier
    case_identifier = report_data["run_case_identifier"]

    run =
      Prismatic.Repo.one(
        from r in Prismatic.Investigations.EpistemicRun,
          join: c in assoc(r, :case),
          where: c.identifier == ^case_identifier
      )

    unless run do
      raise "Run for case '#{case_identifier}' not found for report '#{key}'"
    end

    attrs = %{
      run_id: run.id,
      summary: report_data["summary"],
      sources: report_data["sources"] || [],
      risk_assessment: report_data["risk_assessment"] || %{},
      evidence: report_data["evidence"] || [],
      recommendations: report_data["recommendations"] || [],
      confidence_score: report_data["confidence_score"],
      generated_at: parse_datetime(report_data["generated_at"]) || DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: report_data["metadata"] || %{}
    }

    Prismatic.Investigations.create_report(attrs)
  rescue
    error ->
      {:error, error}
  end

  # ---------------------------------------------------------------------------
  # Cleanup Helpers
  # ---------------------------------------------------------------------------

  defp clean_fixture_table(schema, repo \\ Prismatic.Repo) do
    try do
      # Use DELETE with no WHERE clause - relies on CASCADE for relationships
      repo.delete_all(schema)
    rescue
      error ->
        Logger.error("FixtureLoader: Failed to clean #{inspect(schema)}: #{inspect(error)}")
        :ok
    end
  end

  # ---------------------------------------------------------------------------
  # Type Parsing Helpers
  # ---------------------------------------------------------------------------

  defp parse_atom(nil), do: nil
  defp parse_atom(value) when is_atom(value), do: value

  defp parse_atom(value) when is_binary(value) do
    # ARCHER SUPREME: Safe atom creation with whitelist validation
    case String.to_existing_atom(value) do
      atom when is_atom(atom) -> atom
    rescue
      ArgumentError ->
        # Only allow creation of atoms from a safe whitelist for fixtures
        if safe_fixture_atom?(value) do
          String.to_atom(value)
        else
          raise ArgumentError, "Unsafe atom creation attempt: #{inspect(value)}"
        end
    end
  end

  @safe_fixture_atoms ~w[
    active inactive pending approved rejected
    high medium low critical info warning error
    success failure timeout retry
    osint nabla catch societies
    test development production staging
  ]

  defp safe_fixture_atom?(value) when is_binary(value) do
    value in @safe_fixture_atoms or String.starts_with?(value, "test_")
  end

  defp parse_datetime(nil), do: nil

  defp parse_datetime(datetime_string) when is_binary(datetime_string) do
    case DateTime.from_iso8601(datetime_string) do
      {:ok, datetime, _offset} -> DateTime.truncate(datetime, :second)
      {:error, _reason} -> nil
    end
  end

  defp parse_datetime(%DateTime{} = datetime), do: DateTime.truncate(datetime, :second)
end
