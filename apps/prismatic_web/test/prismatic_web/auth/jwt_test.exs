defmodule PrismaticWeb.Auth.JwtTest do
  @moduledoc """
  Behavioural tests for the public API of `PrismaticWeb.Auth.JWT`.

  Ported from the inert `jwt_test.ex` (#1933 c2), which only checked that the functions
  existed at some arity. Both secrets the module can read are set per test through
  Application env and restored on exit, so no test depends on the hardcoded default key.
  """

  # Application env is global state, so these tests cannot run concurrently.
  use ExUnit.Case, async: false

  alias PrismaticWeb.Auth.JWT

  @secret "jwt-test-secret-#{__MODULE__}"
  @env_keys [{:joken, :default_signer}, {:prismatic_web, JWT}]

  setup_all do
    Code.ensure_loaded!(JWT)
    :ok
  end

  setup do
    originals = for {app, key} <- @env_keys, do: {app, key, Application.fetch_env(app, key)}

    on_exit(fn ->
      Enum.each(originals, fn
        {app, key, {:ok, value}} -> Application.put_env(app, key, value)
        {app, key, :error} -> Application.delete_env(app, key)
      end)
    end)

    # Signing reads :joken's default signer; get_signer/0 reads the module config.
    # They are set equal here; #2183 tracks that signing ignores the module's secret_key.
    Application.put_env(:joken, :default_signer, @secret)
    Application.put_env(:prismatic_web, JWT, secret_key: @secret, token_ttl: 3600)
    :ok
  end

  describe "generate_token/1" do
    test "rejects non-map claims" do
      assert JWT.generate_token("user_id=1") == {:error, :invalid_claims}
      assert JWT.generate_token(nil) == {:error, :invalid_claims}
    end

    test "names the missing required claim" do
      assert JWT.generate_token(%{}) == {:error, {:missing_required_claims, [:user_id]}}
    end

    test "round trips through verify_token/1 and is not expired" do
      assert {:ok, token} = JWT.generate_token(%{user_id: 1})

      assert {:ok, claims} = JWT.verify_token(token)
      assert claims["user_id"] == 1
      assert claims["iss"] == "prismatic-platform"
      assert JWT.expired?(token) == false
    end
  end

  describe "verify_token/1" do
    test "rejects non-binary and malformed tokens" do
      assert JWT.verify_token(nil) == {:error, :invalid_token}
      assert JWT.verify_token(123) == {:error, :invalid_token}
      assert JWT.verify_token("invalid.token") == {:error, :invalid_token}
    end

    test "rejects a token signed with a different secret" do
      foreign = Joken.Signer.create("HS256", "some-other-secret")
      exp = System.system_time(:second) + 3600
      claims = %{"user_id" => 1, "exp" => exp, "iss" => "prismatic-platform"}
      {:ok, token, _claims} = Joken.encode_and_sign(claims, foreign)

      assert JWT.verify_token(token) == {:error, :invalid_token}
    end

    test "accepts a correctly signed token with valid platform claims" do
      assert {:ok, %{"user_id" => 1}} = JWT.verify_token(sign(valid_claims()))
    end

    test "rejects a correctly signed token whose exp is in the past" do
      claims = %{valid_claims() | "exp" => System.system_time(:second) - 60}

      assert JWT.verify_token(sign(claims)) == {:error, :invalid_token}
    end

    test "rejects a correctly signed token that is not valid before a future nbf" do
      claims = %{valid_claims() | "nbf" => System.system_time(:second) + 3600}

      assert JWT.verify_token(sign(claims)) == {:error, :invalid_token}
    end

    test "rejects a correctly signed token issued by another issuer" do
      claims = %{valid_claims() | "iss" => "another-issuer"}

      assert JWT.verify_token(sign(claims)) == {:error, :invalid_token}
    end

    test "rejects a correctly signed token issued for another audience" do
      claims = %{valid_claims() | "aud" => "another-audience"}

      assert JWT.verify_token(sign(claims)) == {:error, :invalid_token}
    end

    test "rejects a token whose payload was altered after signing" do
      [header, _payload, signature] = String.split(sign(valid_claims()), ".")
      forged = Base.url_encode64(Jason.encode!(%{valid_claims() | "user_id" => 2}), padding: false)

      assert JWT.verify_token(Enum.join([header, forged, signature], ".")) ==
               {:error, :invalid_token}
    end

    test "rejects an unsigned alg=none token" do
      header = Base.url_encode64(~s({"alg":"none","typ":"JWT"}), padding: false)
      payload = Base.url_encode64(Jason.encode!(valid_claims()), padding: false)

      assert JWT.verify_token(header <> "." <> payload <> ".") == {:error, :invalid_token}
    end
  end

  describe "decode_token/1" do
    test "rejects non-binary input" do
      assert JWT.decode_token(nil) == {:error, :invalid_token}
      assert JWT.decode_token(%{}) == {:error, :invalid_token}
    end

    test "returns the claims of a generated token without verifying it" do
      {:ok, token} = JWT.generate_token(%{user_id: 7})

      assert {:ok, %{"user_id" => 7, "aud" => "prismatic-platform"}} = JWT.decode_token(token)
    end
  end

  describe "expired?/1" do
    test "treats an undecodable token as expired" do
      assert JWT.expired?("garbage") == true
    end

    test "is true for a token whose exp is in the past" do
      signer = Joken.Signer.create("HS256", @secret)
      exp = System.system_time(:second) - 60
      {:ok, token, _claims} = Joken.encode_and_sign(%{"user_id" => 1, "exp" => exp}, signer)

      assert JWT.expired?(token) == true
    end
  end

  describe "token_config/0" do
    test "issues and validates the platform issuer and audience" do
      config = JWT.token_config()

      assert %Joken.Claim{generate: iss} = config["iss"]
      assert %Joken.Claim{generate: aud} = config["aud"]
      assert iss.() == "prismatic-platform"
      assert aud.() == "prismatic-platform"
      assert Map.has_key?(config, "exp")
    end
  end

  describe "get_signer/0" do
    test "builds an HS256 signer from the configured secret" do
      assert %Joken.Signer{alg: "HS256"} = signer = JWT.get_signer()

      {:ok, token} = JWT.generate_token(%{user_id: 1})
      assert {:ok, %{"user_id" => 1}} = Joken.verify(token, signer)
    end

    test "raises on a non-binary secret instead of signing with it" do
      Application.put_env(:prismatic_web, JWT, secret_key: 12_345)

      assert_raise RuntimeError, "Invalid JWT secret key configuration", fn ->
        JWT.get_signer()
      end
    end
  end

  # Claims that pass every validator in token_config/0, signed with the test secret.
  defp valid_claims do
    now = System.system_time(:second)

    %{
      "user_id" => 1,
      "iat" => now,
      "nbf" => now,
      "exp" => now + 3600,
      "iss" => "prismatic-platform",
      "aud" => "prismatic-platform"
    }
  end

  defp sign(claims) do
    {:ok, token, _claims} = Joken.encode_and_sign(claims, Joken.Signer.create("HS256", @secret))
    token
  end
end
