defmodule Prismatic.PromptLibrary.ErrorTest do
  use ExUnit.Case, async: true

  alias Prismatic.PromptLibrary.Error

  doctest Error

  # Phase 1 domain codes plus the Phase 3 (provider), Phase 4 (execution),
  # Phase 5 (cache), and Phase 8 (evaluation) codes added once those
  # subsystems landed real callers, plus the EvidenceWrapper code (mission
  # §16.1). See error.ex's @error_codes for the single source of truth this
  # list must track.
  @closed_set [
    :not_found,
    :version_not_found,
    :invalid_status_transition,
    :invalid_variable_schema,
    :missing_variable,
    :unknown_variable,
    :invalid_variable,
    :template_parse_error,
    :template_render_error,
    :output_contract_error,
    :conflict,
    :import_invalid,
    :provider_not_configured,
    :provider_unavailable,
    :model_not_available,
    :rate_limited,
    :request_timeout,
    :provider_error,
    :response_parse_error,
    :evaluation_error,
    :invalid_request,
    :response_validation_error,
    :cache_error,
    :invalid_evidence_label
  ]

  describe "codes/0" do
    test "exposes exactly the closed set" do
      assert Enum.sort(Error.codes()) == Enum.sort(@closed_set)
    end

    test "does not leak still-unmodelled codes" do
      forbidden = [:cache_miss, :execution_timeout, :not_a_real_code]

      for code <- forbidden do
        refute code in Error.codes()
        refute Error.valid_code?(code)
      end
    end
  end

  describe "new/3" do
    test "constructs with defaults" do
      err = Error.new(:not_found)

      assert %Error{code: :not_found, message: nil, details: nil, path: nil} = err
      assert err.retryable? == false
      assert err.cause == nil
    end

    test "code is always a member of the closed set" do
      for code <- @closed_set do
        err = Error.new(code, "boom")
        assert err.code in @closed_set
        assert Error.valid_code?(err.code)
      end
    end

    test "carries message, details, path, retryable?, cause" do
      cause = %RuntimeError{message: "underlying"}

      err =
        Error.new(:conflict, "kolize",
          details: %{slug: "x"},
          path: ["slug"],
          retryable?: true,
          cause: cause
        )

      assert err.code == :conflict
      assert err.message == "kolize"
      assert err.details == %{slug: "x"}
      assert err.path == ["slug"]
      assert err.retryable? == true
      assert err.cause == cause
    end

    test "raises ArgumentError for an out-of-set code" do
      assert_raise ArgumentError, fn -> Error.new(:totally_made_up) end
    end
  end

  describe "valid_code?/1" do
    test "true for every closed-set member, false otherwise" do
      Enum.each(@closed_set, fn code -> assert Error.valid_code?(code) end)
      refute Error.valid_code?(:nope)
      refute Error.valid_code?("not_found")
    end
  end
end
