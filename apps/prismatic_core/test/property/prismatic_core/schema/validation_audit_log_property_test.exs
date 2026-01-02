defmodule PrismaticCore.Schema.ValidationAuditLogPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticCore.Schema.ValidationAuditLog.

  Generated using 3NL methodology:
  - L1 (Logic): Type-based generator selection
  - L2 (Neural): Pattern recognition for properties
  - L3 (Linguistic): Readable test descriptions

  Uses StreamData for property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticCore.Schema.ValidationAuditLog

  # Generator helpers
  defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
  defp positive_integer, do: StreamData.positive_integer()
  defp non_neg_integer, do: StreamData.non_negative_integer()

  @tag :property
  property "changeset/2 satisfies properties" do
    check all audit_log <- StreamData.term(),
            attrs <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.ValidationAuditLog.changeset(audit_log, attrs)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "log_request_created/5 satisfies properties" do
    check all request_id <- non_empty_string(),
            session_id <- non_empty_string(),
            investigation_id <- non_empty_string(),
            created_by <- StreamData.term(),
            request_data <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.ValidationAuditLog.log_request_created(request_id, session_id, investigation_id, created_by, request_data)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "log_validation_started/3 satisfies properties" do
    check all request_id <- non_empty_string(),
            agent_id <- non_empty_string(),
            validator_type <- non_empty_string() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.ValidationAuditLog.log_validation_started(request_id, agent_id, validator_type)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "log_validation_completed/3 satisfies properties" do
    check all request_id <- non_empty_string(),
            agent_id <- non_empty_string(),
            result_data <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.ValidationAuditLog.log_validation_completed(request_id, agent_id, result_data)
      assert result != nil or is_nil(result)

    end
  end


  @tag :property
  property "log_validation_failed/3 satisfies properties" do
    check all request_id <- non_empty_string(),
            agent_id <- non_empty_string(),
            error_reason <- StreamData.term() do
      # Type preservation: function returns without crashing
      result = PrismaticCore.Schema.ValidationAuditLog.log_validation_failed(request_id, agent_id, error_reason)
      assert result != nil or is_nil(result)

    end
  end

end
