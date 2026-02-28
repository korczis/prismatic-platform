defmodule Integration.PubSubDiagnosticTest do
  @moduledoc """
  Diagnostic test to understand PubSub availability in test environment.
  """

  use ExUnit.Case, async: false
  require Logger

  test "PubSub process is available" do
    pid = Process.whereis(Prismatic.PubSub)
    assert pid != nil, "PubSub process should be registered"
    assert Process.alive?(pid), "PubSub process should be alive"
  end

  test "PubSub can be queried" do
    # Try to get node name - this should work if PubSub is initialized
    assert is_atom(Phoenix.PubSub.node_name(Prismatic.PubSub))
  end

  test "PubSub can handle subscriptions" do
    # Try to subscribe to a test topic
    topic = "test:diagnostic:#{:rand.uniform(10000)}"
    assert :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

    # Unsubscribe
    assert :ok = Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
  end

  test "PubSub can broadcast and receive messages" do
    topic = "test:echo:#{:rand.uniform(10000)}"
    message = {:test_message, "hello"}

    # Subscribe
    assert :ok = Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)

    # Broadcast
    assert :ok = Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, message)

    # Receive
    assert_receive ^message, 1000
  end
end
