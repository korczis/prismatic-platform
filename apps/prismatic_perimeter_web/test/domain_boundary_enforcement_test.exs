defmodule Perimeter.DomainBoundaryEnforcementTest do
  @moduledoc """
  Regression tests to enforce domain boundaries for Phase 1.5.
  Ensures web layer doesn't reference Ecto.Repo directly and
  database doesn't have banned defaults.
  """
  use ExUnit.Case

  @web_layer_path "apps/prismatic_perimeter_web/lib"
  @forbidden_patterns [
    "Ecto.Schema",
    "Ecto.Multi",
    ~r/\bRepo\./,
    "Ecto.Repo"
  ]

  describe "Web layer boundary enforcement" do
    test "web layer must not reference Ecto.Repo or domain schemas directly" do
      # Scan all files in web layer
      web_files = Path.wildcard("#{@web_layer_path}/**/*.ex")

      violations =
        web_files
        |> Enum.flat_map(fn file ->
          content = File.read!(file)

          @forbidden_patterns
          |> Enum.filter(fn pattern ->
            case pattern do
              regex when is_struct(regex, Regex) ->
                Regex.match?(regex, content)
              string ->
                String.contains?(content, string)
            end
          end)
          |> Enum.map(fn pattern -> {file, pattern} end)
        end)
        # Whitelist: HealthService is allowed to reference domain's Repo
        |> Enum.reject(fn {file, _pattern} ->
          String.ends_with?(file, "/health_service.ex")
        end)

      assert violations == [],
        "Web layer boundary violations found: #{inspect(violations)}"
    end
  end

  describe "Database defaults enforcement" do
    test "no banned defaults in migration up functions" do
      migration_path = "priv/repo/migrations"
      migration_files = Path.wildcard("#{migration_path}/*.exs")

      banned_defaults = [
        ~r/add\s+:status.*default:\s*"pending"/,
        ~r/add\s+.*confidence.*default:\s*1\.0/,
        ~r/add\s+.*confidence.*default:\s*0\.0/
      ]

      violations =
        migration_files
        |> Enum.flat_map(fn file ->
          content = File.read!(file)

          # Only check within "def up" or "def change" blocks
          # Skip "def down" blocks
          up_sections =
            Regex.scan(~r/def\s+(up|change).*?(?=def\s+down|$)/s, content)
            |> Enum.map(fn [section | _] -> section end)

          up_content = Enum.join(up_sections, "\n")

          # Skip the RemoveBannedDefaults migration itself
          if String.contains?(file, "remove_banned_defaults") do
            []
          else
            banned_defaults
            |> Enum.filter(&Regex.match?(&1, up_content))
            |> Enum.map(fn pattern -> {file, pattern} end)
          end
        end)

      assert violations == [],
        "Database banned defaults found: #{inspect(violations)}"
    end
  end
end
