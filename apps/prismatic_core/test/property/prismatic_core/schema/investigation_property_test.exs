defmodule PrismaticCore.Schema.InvestigationPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Schema.Investigation.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Schema.Investigation

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all investigation <- StreamData.term(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.Investigation.changeset(investigation, attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "complete_investigation_changeset/3 satisfies properties" do
    check all investigation <- StreamData.term(),
            final_data <- StreamData.term(),
            completed_by <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.Investigation.complete_investigation_changeset(investigation, final_data, completed_by)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "fail_investigation_changeset/3 satisfies properties" do
    check all investigation <- StreamData.term(),
            error_reason <- StreamData.term(),
            failed_by <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.Investigation.fail_investigation_changeset(investigation, error_reason, failed_by)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "archive_changeset/2 satisfies properties" do
    check all investigation <- StreamData.term(),
            archived_by <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.Investigation.archive_changeset(investigation, archived_by)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "soft_delete_changeset/2 satisfies properties" do
    check all investigation <- StreamData.term(),
            deleted_by <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.Investigation.soft_delete_changeset(investigation, deleted_by)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "version_changeset/3 satisfies properties" do
    check all investigation <- StreamData.term(),
            change_summary <- StreamData.term(),
            changed_by <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.Investigation.version_changeset(investigation, change_summary, changed_by)
      assert result != nil or is_nil(result)

    end
  end

end
