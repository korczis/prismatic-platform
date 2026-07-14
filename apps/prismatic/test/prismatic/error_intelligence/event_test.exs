defmodule Prismatic.ErrorIntelligence.EventTest do
  @moduledoc """
  Pure changeset tests for the raw error/finding Event schema.

  Verifies required fields and that the `source` enum stays in sync with the
  broadened canonical source list shared with Incident (ADR-025 D4a).
  """

  use ExUnit.Case, async: true

  alias Prismatic.ErrorIntelligence.Event

  defp valid_attrs(overrides \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    Map.merge(
      %{
        fingerprint: String.duplicate("b", 64),
        source: :frontend_js,
        message: "boom",
        severity: :high,
        probable_cause: "cause",
        occurred_at: now
      },
      overrides
    )
  end

  describe "changeset/2" do
    test "is valid with required fields" do
      assert Event.changeset(%Event{}, valid_attrs()).valid?
    end

    test "accepts a broadened adapter source shared with Incident" do
      assert Event.changeset(%Event{}, valid_attrs(%{source: :test_suite})).valid?
    end

    test "rejects an invalid source" do
      changeset = Event.changeset(%Event{}, valid_attrs(%{source: :not_a_source}))

      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :source)
    end

    test "requires a message" do
      changeset = Event.changeset(%Event{}, Map.delete(valid_attrs(), :message))

      refute changeset.valid?
      assert Keyword.has_key?(changeset.errors, :message)
    end
  end
end
