defmodule PrismaticIrPvmWebWeb.Presence do
  @moduledoc """
  Phoenix Presence for tracking user presence in LiveView sessions.

  Tracks which users are currently viewing workflows and enables
  real-time collaboration features.
  """

  use Phoenix.Presence,
    otp_app: :prismatic_ir_pvm_web,
    pubsub_server: PrismaticIrPvmWeb.PubSub
end
