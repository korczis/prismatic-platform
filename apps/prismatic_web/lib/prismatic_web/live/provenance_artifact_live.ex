defmodule PrismaticWeb.ProvenanceArtifactLive do
  @moduledoc """
  ADR-028 evidence drill-down: shows the raw, content-addressed provenance
  artifact backing a dossier citation, with a live integrity re-verification
  (recomputed SHA-256 vs. the stored content hash) so a reader can confirm a
  claim traces back to an unmodified source response.

  Reached from a Golden Path dossier citation link
  (`PrismaticWeb.GoldenPathInvestigationLive`), never linked from primary
  navigation — this is drill-down detail, not a product surface on its own.
  """

  use PrismaticWeb, :live_view

  import PrismaticWeb.Components.PrismaticLayout, only: [inner_container: 1]

  alias PrismaticOsintCore.ProvenanceArtifacts

  # `provenance_artifacts` is a single shared, unscoped table written by
  # every OSINT/DD tool in the platform (ToolExecutor, PrismaticDd.Loader,
  # this Golden Path, etc.) — it has no tenant/case/source authorization
  # boundary at the schema or context level. This route is public and
  # unauthenticated (same live_session as /investigate), so it must only
  # ever disclose artifacts from sources explicitly vetted as safe for
  # anonymous public disclosure. Do not widen this without adding real
  # per-artifact authorization first.
  @public_source_ids ~w(czech-business-ares)

  @impl true
  def mount(%{"hash" => hash}, _session, socket) do
    {artifact, integrity, error} =
      case ProvenanceArtifacts.get_by_hash(hash) do
        {:ok, %{source_id: source_id} = artifact} when source_id in @public_source_ids ->
          integrity =
            case ProvenanceArtifacts.verify_integrity(artifact) do
              :ok -> :valid
              {:error, _reason} -> :tampered
            end

          {artifact, integrity, nil}

        {:ok, _artifact} ->
          # Deliberately indistinguishable from :not_found — do not confirm
          # that a hash outside the public allowlist exists.
          {nil, nil, "No provenance artifact found for this hash."}

        {:error, _reason} ->
          {nil, nil, "No provenance artifact found for this hash."}
      end

    {:ok,
     socket
     |> assign(:page_title, "Evidence Source")
     |> assign(:hash, hash)
     |> assign(:artifact, artifact)
     |> assign(:integrity, integrity)
     |> assign(:error, error)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-screen bg-gray-950 py-10">
      <.inner_container variant={:marketing_full}>
        <div class="max-w-3xl mx-auto">
          <.link navigate={~p"/investigate"} class="text-sm text-indigo-400 hover:text-indigo-300">
            ← Back to investigation
          </.link>

          <h1 class="text-2xl font-semibold text-white mt-4 mb-6">Evidence Source</h1>

          <div :if={@error} class="bg-red-500/10 border border-red-500/30 rounded-lg p-4 text-red-300">
            {@error}
          </div>

          <div :if={@artifact} class="bg-white/5 rounded-xl border border-white/10 p-6 space-y-4">
            <div class="flex items-center gap-2">
              <span
                :if={@integrity == :valid}
                class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-green-500/20 text-green-300"
              >
                ✓ Integrity verified — content hash matches raw response
              </span>
              <span
                :if={@integrity == :tampered}
                class="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-medium bg-red-500/20 text-red-300"
              >
                ✗ Integrity check failed
              </span>
            </div>

            <dl class="grid grid-cols-1 sm:grid-cols-2 gap-4 text-sm">
              <div>
                <dt class="text-gray-400">Source</dt>
                <dd class="text-white font-mono">{@artifact.source_id}</dd>
              </div>
              <div>
                <dt class="text-gray-400">Fetched at</dt>
                <dd class="text-white">{format_datetime(@artifact.fetched_at)}</dd>
              </div>
              <div :if={@artifact.source_url}>
                <dt class="text-gray-400">Source URL</dt>
                <dd class="text-white break-all">
                  <a href={@artifact.source_url} target="_blank" rel="noopener noreferrer" class="hover:text-indigo-300">
                    {@artifact.source_url}
                  </a>
                </dd>
              </div>
              <div :if={@artifact.http_status}>
                <dt class="text-gray-400">HTTP status</dt>
                <dd class="text-white">{@artifact.http_status}</dd>
              </div>
              <div class="sm:col-span-2">
                <dt class="text-gray-400">Content hash (SHA-256)</dt>
                <dd class="text-white font-mono text-xs break-all">{@artifact.content_hash}</dd>
              </div>
            </dl>

            <div>
              <p class="text-gray-400 text-sm mb-2">Raw source response</p>
              <pre class="bg-black/40 rounded-lg p-4 text-xs text-gray-300 overflow-x-auto max-h-96 overflow-y-auto"><%= Jason.encode!(@artifact.raw_data, pretty: true) %></pre>
            </div>
          </div>
        </div>
      </.inner_container>
    </div>
    """
  end

  defp format_datetime(nil), do: "N/A"
  defp format_datetime(%DateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
  defp format_datetime(%NaiveDateTime{} = dt), do: Calendar.strftime(dt, "%Y-%m-%d %H:%M:%S UTC")
end
