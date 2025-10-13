defmodule Prismatic.Chaos.Injectors.SemanticDeformTest do
  @moduledoc """
  Tests for SemanticDeform chaos injector.
  Tests semantic assumption perturbations (timezones, locales, units).
  """
  use ExUnit.Case, async: false

  alias Prismatic.Chaos.Injectors.SemanticDeform
  alias Prismatic.Blackboard

  @moduletag :chaos

  setup do
    {:ok, blackboard} = Blackboard.start_link()
    on_exit(fn -> if Process.alive?(blackboard), do: GenServer.stop(blackboard) end)
    {:ok, %{blackboard: blackboard}}
  end

  describe "timezone_shift" do
    test "shifts timestamps by timezone offset", %{blackboard: blackboard} do
      content = "Meeting at 2024-01-01T10:00:00Z"

      {:ok, result} =
        SemanticDeform.inject(
          %{content: content, severity: :low, strategy: :timezone_shift},
          blackboard: blackboard
        )

      assert result.success
      assert result.deformed_content != content
      assert result.timezone_offset != 0
    end
  end

  describe "locale_mutation" do
    test "changes locale-specific formatting", %{blackboard: blackboard} do
      content = "Price: $1,234.56"

      {:ok, result} =
        SemanticDeform.inject(
          %{content: content, severity: :medium, strategy: :locale_mutation},
          blackboard: blackboard
        )

      assert result.success
      assert result.locale_changed
      # Might become "1 234,56 €" or similar
    end
  end

  describe "unit_conversion" do
    test "converts between measurement units incorrectly", %{blackboard: blackboard} do
      content = "Distance: 100 km"

      {:ok, result} =
        SemanticDeform.inject(
          %{content: content, severity: :high, strategy: :unit_conversion},
          blackboard: blackboard
        )

      assert result.success
      # Has numbers
      assert result.deformed_content =~ ~r/\d+/
      # Might become "62.14 miles" with wrong conversion factor
    end
  end

  describe "date_format_corruption" do
    test "corrupts date formatting", %{blackboard: blackboard} do
      content = "Date: 2024-01-15"

      {:ok, result} =
        SemanticDeform.inject(
          %{content: content, severity: :low, strategy: :date_format_corruption},
          blackboard: blackboard
        )

      assert result.success
      assert result.deformed_content != content
      # Might become "15/01/2024" or "01/15/24"
    end
  end

  describe "number_format_change" do
    test "changes number formatting conventions", %{blackboard: blackboard} do
      content = "Amount: 1,234,567.89"

      {:ok, result} =
        SemanticDeform.inject(
          %{content: content, severity: :medium, strategy: :number_format_change},
          blackboard: blackboard
        )

      assert result.success
      # Might become "1.234.567,89" (European) or "1 234 567.89"
    end
  end

  test "records injection in blackboard", %{blackboard: blackboard} do
    {:ok, _result} =
      SemanticDeform.inject(
        %{content: "test", severity: :low, strategy: :timezone_shift},
        blackboard: blackboard
      )

    frames = Blackboard.query(blackboard, %{type: :chaos_injection})
    assert length(frames) > 0
  end
end
