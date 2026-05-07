defmodule PrismaticWeb.Plugs.CSPNonce do
  @moduledoc """
  Generates a per-request CSP nonce and assigns it to the connection.

  The nonce is a 144-bit cryptographically random value, base64url-encoded
  without padding (24 chars). It is exposed to templates and LiveView as
  `@csp_nonce` and consumed by `PrismaticWeb.Plugs.SecurityHeaders` to
  build the `Content-Security-Policy` header for the response.

  ## Why per-request

  CSP `'nonce-...'` directives are only effective when the nonce changes
  every response and matches the inline `<script nonce="...">` /
  `<style nonce="...">` attributes rendered for that request. A static
  nonce defeats the purpose; a per-process cache cannot be reused across
  requests.

  ## LiveView propagation

  Phoenix LiveView reads the nonce from the connection assigns when the
  endpoint is configured with
  `live_view: [csp_nonce_assign_key: %{script: :csp_nonce, style: :csp_nonce, img: :csp_nonce}]`.
  LiveView then applies the nonce to its own injected `<script>` blocks
  (debug overlay, error pages) so a strict policy without `'unsafe-inline'`
  still works through navigation.

  ## Usage

      # endpoint.ex — must come BEFORE Plugs.SecurityHeaders
      plug PrismaticWeb.Plugs.CSPNonce
      plug PrismaticWeb.Plugs.SecurityHeaders

      # layouts — every inline <script>/<style> block must carry the nonce
      <script nonce={@csp_nonce}>...</script>
      <style nonce={@csp_nonce}>...</style>
  """

  @behaviour Plug

  @impl true
  def init(opts), do: opts

  @impl true
  def call(conn, _opts) do
    nonce = generate_nonce()

    conn
    |> Plug.Conn.assign(:csp_nonce, nonce)
    |> Plug.Conn.put_private(:csp_nonce, nonce)
  end

  @doc """
  Generates a fresh CSP nonce. Public so tests can assert the format.
  """
  @spec generate_nonce() :: String.t()
  def generate_nonce do
    18
    |> :crypto.strong_rand_bytes()
    |> Base.url_encode64(padding: false)
  end
end
