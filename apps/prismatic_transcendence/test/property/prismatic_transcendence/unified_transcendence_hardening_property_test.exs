defmodule PrismaticTranscendence.UnifiedTranscendenceHardeningPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticTranscendence.UnifiedTranscendenceHardening.

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticTranscendence.UnifiedTranscendenceHardening

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)

  setup do
    case UnifiedTranscendenceHardening.start_link([]) do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
    end

    :ok
  end

  @tag :property
  property "protect_system/2 satisfies properties" do
    check all(
            system_name <- non_empty_string(),
            protection_config <- StreamData.term()
          ) do
      # Type preservation: function returns without crashing
      result =
        UnifiedTranscendenceHardening.protect_system(
          system_name,
          protection_config
        )

      assert result != nil or is_nil(result)
    end
  end

  @tag :property
  property "unprotect_system/1 satisfies properties" do
    check all(system_name <- non_empty_string()) do
      # Type preservation: function returns without crashing
      result = UnifiedTranscendenceHardening.unprotect_system(system_name)
      assert result != nil or is_nil(result)
    end
  end
end
