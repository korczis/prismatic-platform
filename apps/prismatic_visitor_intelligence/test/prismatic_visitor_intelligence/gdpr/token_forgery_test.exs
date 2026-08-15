defmodule PrismaticVisitorIntelligence.GDPR.TokenForgeryTest do
  @moduledoc """
  Regression tests for the P0 finding: forgeable GDPR erasure/data-export
  tokens.

  Root cause (fixed): `DataDeletionService`/`DataExportService` referenced a
  `PrismaticVisitorIntelligenceWeb.Endpoint` module that never existed, and
  fell back to `Base.url_encode64(:erlang.term_to_binary(data))` — a plain
  encoding with **no signature at all** — whenever `Phoenix.Token` could not
  be used. Anyone who knew the payload shape (including the `%{admin: true}`
  escape hatch) could mint a token for any visitor without ever touching the
  secret. These tests prove that path is gone: tokens are now HMAC-signed
  with `Phoenix.Token`, checked for expiry, and bound to the requesting
  subject, and hand-crafted/tampered/expired/wrong-subject tokens are
  rejected by both the deletion and export authorization checks.
  """

  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.GDPR.DataDeletionService
  alias PrismaticVisitorIntelligence.GDPR.DataExportService
  alias PrismaticVisitorIntelligence.GDPR.TokenSecret

  describe "freshly-issued tokens for the correct subject are accepted" do
    test "a real deletion token authorizes deletion for its own subject" do
      subject = "regression_subject_#{System.unique_integer([:positive])}"
      {:ok, token} = DataDeletionService.generate_deletion_token(subject)

      assert DataDeletionService.verify_deletion_authorization(token, subject) == true
    end

    test "a real export token authorizes export for its own subject" do
      subject = "regression_subject_#{System.unique_integer([:positive])}"
      {:ok, token} = DataExportService.generate_export_token(subject)

      assert DataExportService.verify_export_authorization(token, subject) == true
    end
  end

  describe "erasure and export tokens are not interchangeable (per-purpose salt isolation)" do
    test "a deletion token does not authorize export for the same subject" do
      subject = "regression_subject_#{System.unique_integer([:positive])}"
      {:ok, token} = DataDeletionService.generate_deletion_token(subject)

      refute DataExportService.verify_export_authorization(token, subject)
    end

    test "an export token does not authorize deletion for the same subject" do
      subject = "regression_subject_#{System.unique_integer([:positive])}"
      {:ok, token} = DataExportService.generate_export_token(subject)

      refute DataDeletionService.verify_deletion_authorization(token, subject)
    end
  end

  describe "wrong-subject tokens are rejected (no confused-deputy replay)" do
    test "a deletion token for subject A does not authorize deletion for subject B" do
      subject_a = "victim_#{System.unique_integer([:positive])}"
      subject_b = "attacker_#{System.unique_integer([:positive])}"
      {:ok, token} = DataDeletionService.generate_deletion_token(subject_a)

      refute DataDeletionService.verify_deletion_authorization(token, subject_b)
    end

    test "an export token for subject A does not authorize export for subject B" do
      subject_a = "victim_#{System.unique_integer([:positive])}"
      subject_b = "attacker_#{System.unique_integer([:positive])}"
      {:ok, token} = DataExportService.generate_export_token(subject_a)

      refute DataExportService.verify_export_authorization(token, subject_b)
    end
  end

  describe "expired tokens are rejected" do
    test "a deletion-authorization token signed more than 24h ago is rejected" do
      subject = "expired_subject_#{System.unique_integer([:positive])}"

      stale_token =
        Phoenix.Token.sign(
          TokenSecret.fetch!(),
          TokenSecret.deletion_authorization_salt(),
          %{subject_id: subject, purpose: "gdpr_deletion"},
          signed_at: System.system_time(:second) - 100_000
        )

      refute DataDeletionService.verify_deletion_authorization(stale_token, subject)
    end

    test "an export-authorization token signed more than 24h ago is rejected" do
      subject = "expired_subject_#{System.unique_integer([:positive])}"

      stale_token =
        Phoenix.Token.sign(
          TokenSecret.fetch!(),
          TokenSecret.export_authorization_salt(),
          %{subject_id: subject, purpose: "gdpr_export"},
          signed_at: System.system_time(:second) - 100_000
        )

      refute DataExportService.verify_export_authorization(stale_token, subject)
    end
  end

  describe "tampered tokens are rejected" do
    test "flipping a character in a valid deletion token invalidates the signature" do
      subject = "tamper_subject_#{System.unique_integer([:positive])}"
      {:ok, token} = DataDeletionService.generate_deletion_token(subject)

      tampered = tamper(token)

      refute DataDeletionService.verify_deletion_authorization(tampered, subject)
    end

    test "flipping a character in a valid export token invalidates the signature" do
      subject = "tamper_subject_#{System.unique_integer([:positive])}"
      {:ok, token} = DataExportService.generate_export_token(subject)

      tampered = tamper(token)

      refute DataExportService.verify_export_authorization(tampered, subject)
    end
  end

  describe "unsigned/forged tokens (the original vulnerability) are rejected" do
    test "a hand-crafted Base64-encoded Erlang term is rejected for deletion" do
      subject = "forge_subject_#{System.unique_integer([:positive])}"

      # This is EXACTLY the shape the pre-fix fallback path accepted with no
      # signature check whatsoever: Base.url_encode64(:erlang.term_to_binary(data)).
      forged =
        %{subject_id: subject, purpose: "gdpr_deletion"}
        |> :erlang.term_to_binary()
        |> Base.url_encode64()

      refute DataDeletionService.verify_deletion_authorization(forged, subject)
    end

    test "a hand-crafted admin-escalation payload is rejected outright" do
      # The pre-fix code trusted ANY decoded map containing `admin: true`,
      # with no signature requirement in the fallback path — full deputy
      # confusion for any visitor. An unsigned admin claim must now fail.
      forged = %{admin: true} |> :erlang.term_to_binary() |> Base.url_encode64()

      refute DataDeletionService.verify_deletion_authorization(forged, "anyone")
      refute DataExportService.verify_export_authorization(forged, "anyone")
    end

    test "a plain non-token string is rejected" do
      refute DataDeletionService.verify_deletion_authorization("not-a-token", "any_subject")
      refute DataExportService.verify_export_authorization("not-a-token", "any_subject")
    end

    test "an empty token is rejected" do
      refute DataDeletionService.verify_deletion_authorization("", "any_subject")
      refute DataExportService.verify_export_authorization("", "any_subject")
    end
  end

  describe "cross-salt isolation" do
    setup do
      # execute_erasure/1 calls PrismaticVisitorIntelligence.GDPR.SuppressionList,
      # which is not part of this app's supervision tree (a pre-existing,
      # separate gap — see PrismaticVisitorIntelligence.GDPR.DataDeletionServiceTest,
      # which fails the same way when run outside the full umbrella test
      # suite). Started defensively here so this test can exercise the real
      # execute_erasure/1 confirmation-token path rather than hand-constructing
      # one, without depending on that unrelated fix.
      case start_supervised({PrismaticVisitorIntelligence.GDPR.SuppressionList, []}) do
        {:ok, _pid} -> :ok
        {:error, {:already_started, _pid}} -> :ok
      end

      :ok
    end

    test "a deletion confirmation (audit) token is not accepted as a deletion authorization token" do
      subject = "confirmation_subject_#{System.unique_integer([:positive])}"

      {:ok, %{confirmation_token: confirmation_token}} =
        DataDeletionService.execute_erasure(subject)

      refute DataDeletionService.verify_deletion_authorization(confirmation_token, subject)
    end
  end

  defp tamper(token) do
    case String.reverse(token) do
      ^token -> token <> "x"
      reversed -> reversed
    end
  end
end
