defmodule PrismaticDoctrine.Compiler do
  @moduledoc """
  Compile-time doctrine validation via @after_compile callback.

  Checks module compliance with configured doctrine pillars
  and emits warnings for violations.
  """

  @doc """
  Called after module compilation to validate doctrine compliance.
  """
  @spec validate(Macro.Env.t(), binary()) :: :ok
  def validate(env, _bytecode) do
    pillars = Module.get_attribute(env.module, :_prismatic_doctrine_pillars, [:docs])

    Enum.each(pillars, fn pillar ->
      check_pillar(pillar, env)
    end)

    :ok
  end

  @spec check_pillar(atom(), Macro.Env.t()) :: :ok
  defp check_pillar(:docs, env) do
    check_moduledoc(env)
    check_public_functions_docs(env)
    :ok
  end

  defp check_pillar(_other, _env), do: :ok

  @spec check_moduledoc(Macro.Env.t()) :: :ok
  defp check_moduledoc(env) do
    case Code.fetch_docs(env.module) do
      {:docs_v1, _, _, _, :none, _, _} ->
        IO.warn(
          "DOCS: #{inspect(env.module)} is missing @moduledoc",
          Macro.Env.stacktrace(env)
        )

      {:docs_v1, _, _, _, false, _, _} ->
        IO.warn(
          "DOCS: #{inspect(env.module)} has @moduledoc false",
          Macro.Env.stacktrace(env)
        )

      {:docs_v1, _, _, _, _, _, _} ->
        :ok

      {:error, _} ->
        :ok
    end
  end

  @spec check_public_functions_docs(Macro.Env.t()) :: :ok
  defp check_public_functions_docs(env) do
    case Code.fetch_docs(env.module) do
      {:docs_v1, _, _, _, _, _, docs} ->
        public_fns = env.module.__info__(:functions)

        # Build a set of documented functions
        documented =
          docs
          |> Enum.filter(fn
            {{:function, _, _}, _, _, doc, _} when doc != :none and doc != :hidden -> true
            _ -> false
          end)
          |> Enum.map(fn {{:function, name, arity}, _, _, _, _} -> {name, arity} end)
          |> MapSet.new()

        # Check each public function
        Enum.each(public_fns, fn {name, arity} ->
          # Skip __ prefixed functions (generated), callbacks, and common OTP callbacks
          unless skip_function?(name) do
            unless MapSet.member?(documented, {name, arity}) do
              IO.warn(
                "DOCS: #{inspect(env.module)}.#{name}/#{arity} is missing @doc",
                Macro.Env.stacktrace(env)
              )
            end
          end
        end)

      _ ->
        :ok
    end
  end

  @spec skip_function?(atom()) :: boolean()
  defp skip_function?(name) do
    name_str = Atom.to_string(name)

    String.starts_with?(name_str, "__") or
      name in [
        :child_spec,
        :start_link,
        :init,
        :handle_call,
        :handle_cast,
        :handle_info,
        :handle_continue,
        :terminate,
        :code_change,
        :format_status,
        :mount,
        :render,
        :handle_event,
        :handle_params,
        :handle_async
      ]
  end
end
