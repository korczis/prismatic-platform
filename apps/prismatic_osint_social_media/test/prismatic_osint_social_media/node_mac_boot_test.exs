defmodule PrismaticOsintSocialMedia.NodeMacBootTest do
  # Writes the :grant_signing_key application env, so it must not share the VM
  # with async tests: ExUnit runs async: false modules after the async ones.
  use ExUnit.Case, async: false

  alias PrismaticOsintSocialMedia.NodeMac

  @app :prismatic_osint_social_media

  test "the real test-config boot initialized NodeMac (no overrides)" do
    assert {:ok, token} = NodeMac.instance_token()
    assert byte_size(token) == 16

    assert {:ok, mac} = NodeMac.sign(:boot_check, %{round: :trip})
    assert NodeMac.valid?(:boot_check, %{round: :trip}, mac)
    refute NodeMac.valid?(:boot_check, %{round: :other}, mac)
  end

  test "changing or deleting the env after init does not switch keys" do
    original = Application.fetch_env(@app, :grant_signing_key)
    {:ok, before} = NodeMac.hmac("payload")

    try do
      Application.put_env(@app, :grant_signing_key, :crypto.strong_rand_bytes(32))
      assert {:ok, ^before} = NodeMac.hmac("payload")

      Application.put_env(@app, :grant_signing_key, "too-short")
      assert {:ok, ^before} = NodeMac.hmac("payload")

      Application.delete_env(@app, :grant_signing_key)
      assert {:ok, ^before} = NodeMac.hmac("payload")
    after
      case original do
        {:ok, value} -> Application.put_env(@app, :grant_signing_key, value)
        :error -> Application.delete_env(@app, :grant_signing_key)
      end
    end
  end
end
