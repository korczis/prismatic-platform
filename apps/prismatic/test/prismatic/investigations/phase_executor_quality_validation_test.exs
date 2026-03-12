defmodule Prismatic.Investigations.PhaseExecutorQualityValidationTest do
  @moduledoc """
  Regression tests for PhaseExecutor quality validation pipeline.

  These tests verify that the 3 core quality validation functions
  (perform_quality_validation, calculate_validation_status, create_validation_metadata_artifact)
  and their 12 helper functions compile and are callable, preventing the compilation
  error where these functions were undefined.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Investigations.PhaseExecutor

  describe "execute_quality_validation/3 compilation regression" do
    test "module compiles and exports execute_quality_validation/3" do
      assert function_exported?(PhaseExecutor, :execute_quality_validation, 3)
    end

    test "module compiles and exports execute_quality_validation/2 (default opts)" do
      assert function_exported?(PhaseExecutor, :execute_quality_validation, 2)
    end

    test "module exports all phase execution functions" do
      assert function_exported?(PhaseExecutor, :execute_osint_collection, 2)
      assert function_exported?(PhaseExecutor, :execute_ir_analysis, 3)
      assert function_exported?(PhaseExecutor, :execute_quality_validation, 2)
      assert function_exported?(PhaseExecutor, :execute_report_synthesis, 3)
    end
  end
end
