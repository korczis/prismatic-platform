defmodule PrismaticVisitorIntelligence.GDPR.TokenSecret do
  @moduledoc """
  Resolves the signing secret used for GDPR data-subject-request tokens
  (Article 15/17/20 erasure and export authorization/confirmation tokens).

  ## Security rationale

  GDPR erasure and export tokens grant a self-service caller the right to
  destroy or exfiltrate another person's personal data. They MUST be
  cryptographically signed (HMAC via `Phoenix.Token`), MUST NOT fall back to
  an unsigned encoding, and MUST NOT silently default to a secret value that
  is checked into source control — a hardcoded default is equivalent to no
  secret at all, since anyone with repository access can forge tokens.

  This module fails closed: if no secret is configured, callers get a raised
  exception rather than a forgeable token.
  """

  @min_secret_bytes 32

  # Phoenix.Token salts (namespaces, NOT secrets) — one per GDPR operation.
  # Article 15/20 (export) and Article 17 (erasure) are legally distinct
  # rights with very different consequences (export is read-only;
  # erasure is destructive and irreversible), so a token authorizing one
  # must NOT authorize the other: a leaked "export my data" link (email
  # client link-preview crawlers, browser history sync, forwarded email)
  # must not double as a deletion authorization. Each operation therefore
  # gets its own salt, and Phoenix.Token.verify/4 rejects any token signed
  # under a different salt outright — the salt IS the scope boundary, not
  # merely the `purpose` field carried in the payload for audit purposes.
  @deletion_authorization_salt "prismatic_visitor_intelligence.gdpr.deletion_authorization"
  @export_authorization_salt "prismatic_visitor_intelligence.gdpr.export_authorization"

  @doc """
  Phoenix.Token salt for GDPR erasure (Article 17) authorization tokens.
  Not a secret — only namespaces the signed payload.
  """
  @spec deletion_authorization_salt() :: String.t()
  def deletion_authorization_salt, do: @deletion_authorization_salt

  @doc """
  Phoenix.Token salt for GDPR export (Article 15/20) authorization tokens.
  Not a secret — only namespaces the signed payload.
  """
  @spec export_authorization_salt() :: String.t()
  def export_authorization_salt, do: @export_authorization_salt

  @doc """
  Returns the configured GDPR token signing secret.

  Raises if the secret is missing or shorter than #{@min_secret_bytes} bytes,
  refusing to silently sign/verify tokens with a weak or absent secret.
  """
  @spec fetch!() :: String.t()
  def fetch! do
    case Application.get_env(:prismatic_visitor_intelligence, :gdpr_token_secret) do
      secret when is_binary(secret) and byte_size(secret) >= @min_secret_bytes ->
        secret

      _ ->
        raise """
        GDPR token secret is not configured (or is too short) for \
        :prismatic_visitor_intelligence.

        GDPR erasure/export tokens grant destructive/exfiltration rights over
        another person's data and MUST be signed with a real secret — this
        app refuses to fall back to an unsigned or hardcoded token.

        Set it via:

            config :prismatic_visitor_intelligence, :gdpr_token_secret, "<#{@min_secret_bytes}+ byte secret>"

        In production this is read from the GDPR_TOKEN_SECRET environment
        variable by config/runtime.exs. Generate one with:

            mix phx.gen.secret 64
        """
    end
  end
end
