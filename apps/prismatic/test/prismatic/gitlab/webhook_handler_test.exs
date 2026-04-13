# TACH:GENERATED - Test coverage for webhook_handler.ex
defmodule Prismatic.Gitlab.WebhookHandlerTest do
  use ExUnit.Case, async: true

  @moduletag :unit

  describe "validate_webhook_signature/3" do
    test "uses constant-time comparison for webhook token" do
      # Regression test: timing attack fix (== → Plug.Crypto.secure_compare)
      # The handler must use Plug.Crypto.secure_compare/2, not ==
      source = File.read!("lib/prismatic/gitlab/webhook_handler.ex")
      assert source =~ "Plug.Crypto.secure_compare"
      refute source =~ ~r/received_token\s*==\s*state\.webhook_secret/
    end
  end
end
