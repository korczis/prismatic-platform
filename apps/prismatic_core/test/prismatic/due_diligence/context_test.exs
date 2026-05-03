defmodule Prismatic.DueDiligence.ContextTest do
  use ExUnit.Case, async: true

  alias Prismatic.DueDiligence.Context

  describe "new/1" do
    test "constructs a fresh context with required slots" do
      ctx = Context.new(%{subject: "Acme"})

      assert is_binary(ctx.run_id)
      assert String.starts_with?(ctx.run_id, "dd-")
      assert ctx.input == %{subject: "Acme"}
      assert %DateTime{} = ctx.started_at
      assert ctx.stage == :pending
      assert ctx.stage_outputs == %{}
      assert ctx.signals == []
      assert ctx.sources == []
      assert ctx.flags == []
      assert ctx.reasoning == []
    end

    test "generates unique run_ids per call" do
      a = Context.new(%{})
      b = Context.new(%{})
      assert a.run_id != b.run_id
    end
  end

  describe "put_stage/2" do
    test "updates the stage atom" do
      ctx = %{} |> Context.new() |> Context.put_stage(:validate_input)
      assert ctx.stage == :validate_input
    end
  end

  describe "put_stage_output/3" do
    test "appends per-stage output to stage_outputs map" do
      ctx =
        %{}
        |> Context.new()
        |> Context.put_stage_output(:validate_input, %{ok: true})
        |> Context.put_stage_output(:normalize_subject, %{type: :company})

      assert ctx.stage_outputs == %{
               validate_input: %{ok: true},
               normalize_subject: %{type: :company}
             }
    end
  end

  describe "merge_flags/2" do
    test "appends flags and ignores nil entries" do
      flag1 = %{severity: :info, code: :a, message: "a"}
      flag2 = %{severity: :warning, code: :b, message: "b"}

      ctx =
        %{}
        |> Context.new()
        |> Context.merge_flags([flag1, nil, flag2])

      assert ctx.flags == [flag1, flag2]
    end

    test "is append-only across calls" do
      flag1 = %{severity: :info, code: :a, message: "a"}
      flag2 = %{severity: :warning, code: :b, message: "b"}

      ctx =
        %{}
        |> Context.new()
        |> Context.merge_flags([flag1])
        |> Context.merge_flags([flag2])

      assert ctx.flags == [flag1, flag2]
    end
  end
end
