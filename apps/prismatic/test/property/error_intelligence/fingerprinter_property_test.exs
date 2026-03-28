defmodule Prismatic.ErrorIntelligence.FingerprinterPropertyTest do
  @moduledoc """
  Property-based tests for fingerprint stability and correctness.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.ErrorIntelligence.Fingerprinter

  property "fingerprint is always a 64-char lowercase hex string" do
    check all(
            source <-
              member_of([
                :frontend_js,
                :liveview,
                :service_worker,
                :network,
                :ui_wiring,
                :unknown
              ]),
            message <- string(:printable, min_length: 1, max_length: 500),
            file <- one_of([constant(nil), string(:printable, min_length: 1, max_length: 100)]),
            route <- one_of([constant(nil), string(:printable, min_length: 1, max_length: 100)])
          ) do
      event = %{source: source, message: message, file: file, route: route}
      fp = Fingerprinter.compute(event)

      assert String.length(fp) == 64
      assert fp =~ ~r/^[0-9a-f]{64}$/
    end
  end

  property "same input always produces same fingerprint (deterministic)" do
    check all(
            source <- member_of([:frontend_js, :service_worker, :network]),
            message <- string(:printable, min_length: 1, max_length: 200)
          ) do
      event = %{source: source, message: message}
      fp1 = Fingerprinter.compute(event)
      fp2 = Fingerprinter.compute(event)
      assert fp1 == fp2
    end
  end

  property "normalize_message strips all numbers" do
    check all(
            prefix <- string(:alphanumeric, min_length: 1, max_length: 20),
            number <- integer(0..999_999),
            suffix <- string(:alphanumeric, min_length: 1, max_length: 20)
          ) do
      message = "#{prefix} #{number} #{suffix}"
      normalized = Fingerprinter.normalize_message(message)
      refute normalized =~ ~r/\b#{number}\b/
    end
  end

  property "normalize_message strips UUIDs" do
    check all(uuid <- constant(Ecto.UUID.generate())) do
      message = "Error for #{uuid}"
      normalized = Fingerprinter.normalize_message(message)
      refute normalized =~ uuid
      assert normalized =~ "<UUID>"
    end
  end
end
