defmodule PrismaticWeb.LLM.ChatSupervisor do
  @moduledoc """
  Dynamic supervisor for managing chat sessions.
  """
  use DynamicSupervisor

  def start_link(init_arg) do
    DynamicSupervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    DynamicSupervisor.init(strategy: :one_for_one)
  end

  @doc """
  Start a new chat session.
  """
  def start_chat_session(conversation_id) do
    child_spec = {PrismaticWeb.LLM.ChatSession, [conversation_id: conversation_id]}
    DynamicSupervisor.start_child(__MODULE__, child_spec)
  end

  @doc """
  Stop a chat session.
  """
  def stop_chat_session(conversation_id) do
    case Registry.lookup(PrismaticWeb.LLM.ChatRegistry, conversation_id) do
      [{pid, _}] ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  List all active chat sessions.
  """
  def list_chat_sessions do
    DynamicSupervisor.which_children(__MODULE__)
  end
end
