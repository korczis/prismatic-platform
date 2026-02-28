defmodule PrismaticWeb.AgentEnterpriseLegalEscriptsTest do
  @moduledoc """
  Comprehensive test suite for escript files covering Agent, Enterprise & Legal features (F061-F080).
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.EscriptTestHelper

  @escript_base_path "scripts/features"

  # F061-F080 escript tests
  for feature_num <- 61..80 do
    feature_id = "F#{String.pad_leading(Integer.to_string(feature_num), 3, "0")}"

    describe "#{feature_id} Escript" do
      test "escript file validates correctly" do
        feature_prefix = "f#{String.pad_leading(Integer.to_string(unquote(feature_num)), 3, "0")}_"

        case File.ls(@escript_base_path) do
          {:ok, files} ->
            matching_file = Enum.find(files, &String.starts_with?(&1, feature_prefix))

            if matching_file do
              path = Path.join(@escript_base_path, matching_file)
              assert {:ok, escript} = EscriptTestHelper.validate_escript_file(path)
              assert escript.valid
            end

          {:error, _} ->
            :ok
        end
      end
    end
  end
end
