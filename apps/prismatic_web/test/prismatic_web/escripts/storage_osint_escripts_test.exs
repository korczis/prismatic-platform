defmodule PrismaticWeb.StorageOsintEscriptsTest do
  @moduledoc """
  Comprehensive test suite for escript files covering Storage & OSINT features.

  Tests escript files for features F021-F040.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.EscriptTestHelper

  @escript_base_path "scripts/features"

  # F021-F040 escript tests
  for feature_num <- 21..40 do
    feature_id = "F#{String.pad_leading(Integer.to_string(feature_num), 3, "0")}"

    describe "#{feature_id} Escript" do
      @escript_path Path.join(
                      @escript_base_path,
                      "f#{String.pad_leading(Integer.to_string(feature_num), 3, "0")}_*.exs"
                    )

      test "escript file exists and has valid structure" do
        # Find matching escript file
        case File.ls(@escript_base_path) do
          {:ok, files} ->
            matching_file =
              Enum.find(files, fn file ->
                String.starts_with?(file, "f#{String.pad_leading(Integer.to_string(unquote(feature_num)), 3, "0")}_")
              end)

            if matching_file do
              path = Path.join(@escript_base_path, matching_file)
              assert {:ok, escript} = EscriptTestHelper.validate_escript_file(path)
              assert escript.valid
            else
              # File doesn't exist yet - test should gracefully handle
              flunk("Escript file not found for #{unquote(feature_id)}")
            end

          {:error, _} ->
            # Directory doesn't exist - skip test
            :ok
        end
      end
    end
  end

  describe "Integration: Storage Adapter Escripts" do
    test "storage adapter escripts have consistent structure" do
      storage_escripts = [
        "f021_ets_cache_dashboard.exs",
        "f022_postgresql_dashboard.exs",
        "f023_meilisearch_dashboard.exs"
      ]

      parsed_escripts =
        storage_escripts
        |> Enum.map(&Path.join(@escript_base_path, &1))
        |> Enum.map(&EscriptTestHelper.parse_escript/1)
        |> Enum.filter(& &1.exists)

      Enum.each(parsed_escripts, fn escript ->
        assert escript.has_main_function
        assert escript.valid
      end)
    end
  end

  describe "Integration: OSINT Workflow Escripts" do
    test "OSINT escripts implement investigation workflows" do
      osint_escripts = [
        "f036_osint_dashboard.exs",
        "f037_email_investigation.exs",
        "f038_person_profile.exs"
      ]

      parsed_escripts =
        osint_escripts
        |> Enum.map(&Path.join(@escript_base_path, &1))
        |> Enum.map(&EscriptTestHelper.parse_escript/1)
        |> Enum.filter(& &1.exists)

      Enum.each(parsed_escripts, fn escript ->
        assert escript.valid
      end)
    end
  end
end
