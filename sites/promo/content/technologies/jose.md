+++
title = "JOSE"
weight = 80
[extra]
category = "security"
description = "JSON Object Signing and Encryption library for JWT token generation, verification, and cryptographic operations"
url = "https://hexdocs.pm/jose/"
version = "1.11+"
icon = "jose"
color = "rose"
+++

## Overview

JOSE (JSON Object Signing and Encryption) is the cryptographic library that handles all token-based authentication in the Prismatic Platform. It implements the complete JOSE standard family -- [JWT](@/glossary/jwt.md) (JSON Web Tokens), JWS (JSON Web Signature), JWE (JSON Web Encryption), and JWK (JSON Web Keys) -- providing the foundation for the platform's API authentication, session management, and inter-service authorization.

The Prismatic Platform uses JOSE for generating and verifying JWT tokens that authenticate API requests, establish [WebSocket](@/glossary/websocket.md) connections, and authorize inter-application communication within the umbrella. JOSE's support for multiple signing algorithms (HS256, RS256, ES256, EdDSA) enables the platform to use the appropriate algorithm for each security context.

JOSE's JWK support enables key rotation without service interruption -- the platform can publish new signing keys while continuing to accept tokens signed with previous keys during a transition period.

## Key Features

- **JWT Generation**: Create signed and encrypted tokens with custom claims
- **Token Verification**: Validate signatures, expiry, and claim assertions
- **Multiple Algorithms**: HMAC, RSA, ECDSA, EdDSA signing support
- **JWK Management**: JSON Web Key generation, import, and export
- **JWE Encryption**: Payload encryption for sensitive token contents
- **Key Rotation**: Multi-key verification for zero-downtime key rotation

## Platform Integration

JOSE handles all token-based authentication across the platform.

```elixir
defmodule PrismaticWeb.Auth.Token do
  @signing_key JOSE.JWK.generate_key({:oct, 32})
  @token_ttl_seconds 3600

  def generate(user_id, claims \\ %{}) do
    now = System.system_time(:second)

    payload = Map.merge(claims, %{
      "sub" => user_id,
      "iat" => now,
      "exp" => now + @token_ttl_seconds,
      "iss" => "prismatic"
    })

    {_, token} = JOSE.JWT.sign(@signing_key, %{"alg" => "HS256"}, payload)
    |> JOSE.JWS.compact()

    {:ok, token}
  end

  def verify(token) do
    case JOSE.JWT.verify_strict(@signing_key, ["HS256"], token) do
      {true, %JOSE.JWT{fields: claims}, _jws} -> {:ok, claims}
      {false, _, _} -> {:error, :invalid_token}
    end
  end
end
```

## Configuration

```elixir
config :prismatic_web, :auth,
  signing_algorithm: "HS256",
  token_ttl: 3600,
  refresh_ttl: 86400,
  issuer: "prismatic"
```

## Related Technologies

- [Argon2](@/technologies/argon2.md) - Password hashing companion
- [SSL/TLS](@/technologies/ssl-tls.md) - Transport encryption
- [Plug](@/technologies/plug.md) - Authentication middleware

## Related Apps

- [prismatic_web](@/apps/prismatic-web.md) - Browser session tokens
- [prismatic_api](@/apps/prismatic-api.md) - API authentication tokens
