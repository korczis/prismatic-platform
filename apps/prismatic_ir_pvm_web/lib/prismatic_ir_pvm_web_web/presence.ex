defmodule PrismaticIrPvmWebWeb.Presence do
  @moduledoc """
  EMERGENCY FIX (2025-11-24): Minimal Phoenix Presence for PrismaticIrPvmWeb

  This app appears to be a skeleton/incomplete Phoenix application.
  Creating minimal presence module to allow tests to run.

  Tracking: PLAT-PRESENCE - Fully implement presence tracking or remove from supervision tree. [priority:low]
  """

  use Phoenix.Presence,
    otp_app: :prismatic_ir_pvm_web,
    pubsub_server: PrismaticIrPvmWeb.PubSub
end
