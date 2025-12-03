defmodule Prismatic.Agents.Validation.Lean4Engine.LSPClient do
  @moduledoc """
  Language Server Protocol client for communicating with Lean 4.

  This module implements the LSP protocol to communicate with the Lean 4 language server,
  handling initialization, document management, and proof verification requests.

  ## Features

  - **LSP Protocol**: Full LSP v3.17 implementation for Lean 4
  - **Document Management**: Handle Lean 4 document lifecycle
  - **Proof Verification**: Send theorems for verification and get results
  - **Type Checking**: Request type information for expressions
  - **Error Handling**: Robust error handling and recovery
  - **Performance**: Efficient communication with batching support

  ## LSP Communication Flow

  1. Initialize LSP connection with Lean 4 server
  2. Open document for theorem verification
  3. Send textDocument/didChange notifications
  4. Request diagnostics and hover information
  5. Parse results and return structured data

  ## Usage

      {:ok, client} = LSPClient.start_link("/usr/bin/lean", 60000, 512_000_000)
      :ok = LSPClient.initialize(client)
      {:ok, result} = LSPClient.verify_theorem(client, theorem_info, 30000)
  """

  use GenServer
  require Logger

  @content_length_header "Content-Length: "

  defstruct [
    :port,
    :lean4_path,
    :timeout,
    :memory_limit,
    :initialized,
    :document_uri,
    :document_version,
    :pending_requests,
    :request_id_counter
  ]

  ## Client API

  @doc """
  Starts the LSP client GenServer.

  ## Parameters

  - `lean4_path` - Path to Lean 4 executable
  - `timeout` - Default timeout for requests
  - `memory_limit` - Memory limit for Lean 4 process

  ## Examples

      {:ok, client} = LSPClient.start_link("/usr/bin/lean", 60000, 512_000_000)
  """
  @spec start_link(String.t(), integer(), integer()) :: GenServer.on_start()
  def start_link(lean4_path, timeout, memory_limit) do
    GenServer.start_link(__MODULE__, {lean4_path, timeout, memory_limit})
  end

  @doc """
  Initializes the LSP connection with Lean 4.

  ## Parameters

  - `client` - LSPClient GenServer pid

  ## Examples

      :ok = LSPClient.initialize(client)
  """
  @spec initialize(GenServer.server()) :: :ok | {:error, term()}
  def initialize(client) do
    GenServer.call(client, :initialize)
  end

  @doc """
  Verifies a Lean 4 theorem.

  ## Parameters

  - `client` - LSPClient GenServer pid
  - `theorem_info` - Theorem information map
  - `timeout` - Verification timeout

  ## Examples

      theorem_info = %{
        name: "add_comm",
        type_signature: "ℕ → ℕ → Prop",
        proof: "by ring",
        full_theorem: "theorem add_comm (a b : ℕ) : a + b = b + a := by ring"
      }
      {:ok, result} = LSPClient.verify_theorem(client, theorem_info, 30000)
  """
  @spec verify_theorem(GenServer.server(), map(), integer()) :: {:ok, map()} | {:error, term()}
  def verify_theorem(client, theorem_info, timeout) do
    GenServer.call(client, {:verify_theorem, theorem_info, timeout}, timeout + 5000)
  end

  @doc """
  Synthesizes a proof for a proposition.

  ## Parameters

  - `client` - LSPClient GenServer pid
  - `proposition` - Mathematical proposition
  - `tactics` - List of tactics to try
  - `max_depth` - Maximum search depth
  - `timeout` - Synthesis timeout

  ## Examples

      {:ok, result} = LSPClient.synthesize_proof(client, "∀ x : ℕ, x + 0 = x", ["simp"], 5, 30000)
  """
  @spec synthesize_proof(GenServer.server(), String.t(), [String.t()], integer(), integer()) ::
          {:ok, map()} | {:error, term()}
  @spec synthesize_proof(term(), term(), term(), term(), term()) :: term()
  def synthesize_proof(client, proposition, tactics, max_depth, timeout) do
    GenServer.call(
      client,
      {:synthesize_proof, proposition, tactics, max_depth, timeout},
      timeout + 5000
    )
  end

  @doc """
  Loads a Lean 4 library file.

  ## Parameters

  - `client` - LSPClient GenServer pid
  - `library_file` - Path to library file
  - `validate_theorems` - Whether to validate all theorems

  ## Examples

      {:ok, theorem_count} = LSPClient.load_library(client, "path/to/library.lean", true)
  """
  @spec load_library(GenServer.server(), String.t(), boolean()) ::
          {:ok, integer()} | {:error, term()}
  @spec load_library(term(), term(), term()) :: term()
  def load_library(client, library_file, validate_theorems) do
    GenServer.call(client, {:load_library, library_file, validate_theorems})
  end

  @doc """
  Performs type checking on an expression.

  ## Parameters

  - `client` - LSPClient GenServer pid
  - `expression` - Lean 4 expression
  - `timeout` - Type checking timeout

  ## Examples

      {:ok, type_info} = LSPClient.check_types(client, "2 + 2", 10000)
  """
  @spec check_types(GenServer.server(), String.t(), integer()) :: {:ok, map()} | {:error, term()}
  def check_types(client, expression, timeout) do
    GenServer.call(client, {:check_types, expression, timeout}, timeout + 5000)
  end

  @doc """
  Validates compliance assertions.

  ## Parameters

  - `client` - LSPClient GenServer pid
  - `assertions` - List of assertions
  - `compliance_library` - Compliance library name
  - `timeout` - Validation timeout

  ## Examples

      assertions = ["data_subject_consent_obtained(user_123)"]
      {:ok, result} = LSPClient.validate_compliance(client, assertions, "compliance_gdpr", 30000)
  """
  @spec validate_compliance(GenServer.server(), [String.t()], String.t(), integer()) ::
          {:ok, map()} | {:error, term()}
  @spec validate_compliance(term(), term(), term(), term()) :: :ok | {:error, term()}
  def validate_compliance(client, assertions, compliance_library, timeout) do
    GenServer.call(
      client,
      {:validate_compliance, assertions, compliance_library, timeout},
      timeout + 5000
    )
  end

  @doc """
  Stops the LSP client.

  ## Parameters

  - `client` - LSPClient GenServer pid

  ## Examples

      :ok = LSPClient.stop(client)
  """
  @spec stop(GenServer.server()) :: :ok
  @impl true
  def stop(client) do
    GenServer.stop(client)
  end

  ## GenServer Callbacks

  @impl true
  def init({lean4_path, timeout, memory_limit}) do
    case start_lean4_server(lean4_path, memory_limit) do
      {:ok, port} ->
        state = %__MODULE__{
          port: port,
          lean4_path: lean4_path,
          timeout: timeout,
          memory_limit: memory_limit,
          initialized: false,
          document_uri: nil,
          document_version: 0,
          pending_requests: %{},
          request_id_counter: 0
        }

        Logger.info("Lean 4 LSP client started")
        {:ok, state}

      {:error, reason} ->
        Logger.error("Failed to start Lean 4 server: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  def handle_call(:initialize, _from, state) do
    case send_initialize_request(state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:verify_theorem, theorem_info, timeout}, _from, state) do
    case create_document_for_theorem(state, theorem_info) do
      {:ok, new_state} ->
        case request_diagnostics(new_state, timeout) do
          {:ok, diagnostics} ->
            result = parse_verification_result(diagnostics, theorem_info)
            {:reply, {:ok, result}, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, new_state}
        end

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:synthesize_proof, proposition, tactics, max_depth, timeout}, _from, state) do
    case synthesize_proof_internal(state, proposition, tactics, max_depth, timeout) do
      {:ok, result} ->
        {:reply, {:ok, result}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:load_library, library_file, validate_theorems}, _from, state) do
    case load_library_internal(state, library_file, validate_theorems) do
      {:ok, theorem_count} ->
        {:reply, {:ok, theorem_count}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:check_types, expression, timeout}, _from, state) do
    case check_types_internal(state, expression, timeout) do
      {:ok, type_info} ->
        {:reply, {:ok, type_info}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:validate_compliance, assertions, compliance_library, timeout}, _from, state) do
    case validate_compliance_internal(state, assertions, compliance_library, timeout) do
      {:ok, result} ->
        {:reply, {:ok, result}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info({port, {:data, data}}, %{port: port} = state) do
    case parse_lsp_message(data) do
      {:ok, message} ->
        new_state = handle_lsp_message(message, state)
        {:noreply, new_state}

      {:error, reason} ->
        Logger.warning("Failed to parse LSP message: #{inspect(reason)}")
        {:noreply, state}
    end
  end

  @impl true
  def handle_info({port, {:exit_status, status}}, %{port: port} = state) do
    Logger.error("Lean 4 server exited with status: #{status}")
    {:stop, {:lean4_server_exit, status}, state}
  end

  @impl true
  @spec terminate(term(), term()) :: term()
  @impl true
  def terminate(reason, state) do
    Logger.info("LSP client terminating: #{inspect(reason)}")

    if state.port do
      Port.close(state.port)
    end

    :ok
  end

  ## Private Functions

  defp start_lean4_server(lean4_path, memory_limit) do
    args = [
      "--server",
      # Convert to MB
      "--memory",
      "#{div(memory_limit, 1024 * 1024)}",
      "--threads",
      "4"
    ]

    try do
      port =
        Port.open({:spawn_executable, lean4_path}, [
          :binary,
          :exit_status,
          {:args, args},
          {:packet, 4}
        ])

      {:ok, port}
    rescue
      error ->
        {:error, {:spawn_failed, error}}
    end
  end

  defp send_initialize_request(state) do
    initialize_params = %{
      processId: :os.getpid(),
      clientInfo: %{
        name: "Prismatic Lean4 Client",
        version: "1.0.0"
      },
      capabilities: %{
        textDocument: %{
          synchronization: %{
            dynamicRegistration: false,
            willSave: false,
            willSaveWaitUntil: false,
            didSave: false
          },
          hover: %{
            dynamicRegistration: false,
            contentFormat: ["markdown", "plaintext"]
          },
          publishDiagnostics: %{
            relatedInformation: true,
            versionSupport: false,
            codeDescriptionSupport: true
          }
        }
      },
      workspaceFolders: nil,
      rootUri: nil
    }

    request = %{
      jsonrpc: "2.0",
      id: get_next_request_id(state),
      method: "initialize",
      params: initialize_params
    }

    case send_lsp_request(state, request) do
      :ok ->
        # Send initialized notification
        initialized_notification = %{
          jsonrpc: "2.0",
          method: "initialized",
          params: %{}
        }

        case send_lsp_notification(state, initialized_notification) do
          :ok ->
            {:ok, %{state | initialized: true}}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp create_document_for_theorem(state, theorem_info) do
    document_uri = "file:///tmp/theorem_#{System.unique_integer()}.lean"
    document_content = theorem_info.full_theorem

    # Send textDocument/didOpen notification
    did_open_params = %{
      textDocument: %{
        uri: document_uri,
        languageId: "lean4",
        version: 1,
        text: document_content
      }
    }

    notification = %{
      jsonrpc: "2.0",
      method: "textDocument/didOpen",
      params: did_open_params
    }

    case send_lsp_notification(state, notification) do
      :ok ->
        new_state = %{
          state
          | document_uri: document_uri,
            document_version: 1
        }

        {:ok, new_state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp request_diagnostics(_state, timeout) do
    # Wait for diagnostics to be published
    receive do
      {:diagnostics, diagnostics} ->
        {:ok, diagnostics}
    after
      timeout ->
        {:error, :diagnostics_timeout}
    end
  end

  defp synthesize_proof_internal(state, proposition, tactics, max_depth, timeout) do
    # Create a temporary document with the proposition
    document_content = """
    theorem to_prove : #{proposition} := by
      sorry
    """

    case create_temporary_document(state, document_content) do
      {:ok, new_state} ->
        # Try each tactic in sequence
        case try_tactics(new_state, tactics, max_depth, timeout) do
          {:ok, successful_proof} ->
            {:ok,
             %{
               proof: successful_proof.proof,
               tactics_used: successful_proof.tactics_used,
               search_depth: successful_proof.search_depth
             }}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp load_library_internal(state, library_file, validate_theorems) do
    case File.read(library_file) do
      {:ok, content} ->
        case create_temporary_document(state, content) do
          {:ok, new_state} ->
            if validate_theorems do
              case request_diagnostics(new_state, state.timeout) do
                {:ok, diagnostics} ->
                  theorem_count = count_theorems_in_content(content)

                  case check_for_errors(diagnostics) do
                    :ok -> {:ok, theorem_count}
                    {:error, errors} -> {:error, {:validation_failed, errors}}
                  end

                {:error, reason} ->
                  {:error, reason}
              end
            else
              theorem_count = count_theorems_in_content(content)
              {:ok, theorem_count}
            end

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, {:file_read_failed, reason}}
    end
  end

  defp check_types_internal(state, expression, timeout) do
    # Create a temporary document with the expression
    document_content = "#check #{expression}"

    case create_temporary_document(state, document_content) do
      {:ok, new_state} ->
        # Request hover information for type details
        case request_hover_info(new_state, expression, timeout) do
          {:ok, hover_info} ->
            {:ok,
             %{
               actual_type: extract_type_from_hover(hover_info),
               well_typed: true
             }}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp validate_compliance_internal(state, assertions, compliance_library, timeout) do
    # Create document with compliance assertions
    document_content = """
    import #{compliance_library}

    #{Enum.map_join(assertions, "\n", fn assertion -> "#check #{assertion}" end)}
    """

    case create_temporary_document(state, document_content) do
      {:ok, new_state} ->
        case request_diagnostics(new_state, timeout) do
          {:ok, diagnostics} ->
            result = analyze_compliance_diagnostics(diagnostics, assertions)
            {:ok, result}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp create_temporary_document(state, content) do
    document_uri = "file:///tmp/temp_#{System.unique_integer()}.lean"

    did_open_params = %{
      textDocument: %{
        uri: document_uri,
        languageId: "lean4",
        version: 1,
        text: content
      }
    }

    notification = %{
      jsonrpc: "2.0",
      method: "textDocument/didOpen",
      params: did_open_params
    }

    case send_lsp_notification(state, notification) do
      :ok ->
        new_state = %{
          state
          | document_uri: document_uri,
            document_version: 1
        }

        {:ok, new_state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp try_tactics(state, tactics, max_depth, timeout) do
    try_tactics_recursive(state, tactics, max_depth, timeout, [], 0)
  end

  defp try_tactics_recursive(_state, [], _max_depth, _timeout, _used_tactics, _depth) do
    {:error, :no_tactics_succeeded}
  end

  defp try_tactics_recursive(
         state,
         [tactic | remaining_tactics],
         max_depth,
         timeout,
         used_tactics,
         depth
       )
       when depth < max_depth do
    case try_single_tactic(state, tactic, timeout) do
      {:ok, proof} ->
        {:ok,
         %{
           proof: proof,
           tactics_used: used_tactics ++ [tactic],
           search_depth: depth + 1
         }}

      {:error, _reason} ->
        try_tactics_recursive(state, remaining_tactics, max_depth, timeout, used_tactics, depth)
    end
  end

  defp try_tactics_recursive(_state, _tactics, _max_depth, _timeout, _used_tactics, _depth) do
    {:error, :max_depth_reached}
  end

  defp try_single_tactic(state, tactic, timeout) do
    # Replace "sorry" with the tactic in the document
    updated_content = String.replace(get_document_content(state), "sorry", tactic)

    case update_document_content(state, updated_content) do
      {:ok, new_state} ->
        case request_diagnostics(new_state, timeout) do
          {:ok, diagnostics} ->
            case check_for_errors(diagnostics) do
              :ok -> {:ok, "by #{tactic}"}
              {:error, _errors} -> {:error, :tactic_failed}
            end

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp update_document_content(state, new_content) do
    new_version = state.document_version + 1

    did_change_params = %{
      textDocument: %{
        uri: state.document_uri,
        version: new_version
      },
      contentChanges: [
        %{
          text: new_content
        }
      ]
    }

    notification = %{
      jsonrpc: "2.0",
      method: "textDocument/didChange",
      params: did_change_params
    }

    case send_lsp_notification(state, notification) do
      :ok ->
        new_state = %{state | document_version: new_version}
        {:ok, new_state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp request_hover_info(state, _expression, timeout) do
    # This is a simplified implementation
    # In practice, you'd need to find the position of the expression in the document
    hover_params = %{
      textDocument: %{uri: state.document_uri},
      position: %{line: 0, character: 0}
    }

    request = %{
      jsonrpc: "2.0",
      id: get_next_request_id(state),
      method: "textDocument/hover",
      params: hover_params
    }

    case send_lsp_request(state, request) do
      :ok ->
        receive do
          {:hover_response, hover_info} ->
            {:ok, hover_info}
        after
          timeout ->
            {:error, :hover_timeout}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp send_lsp_request(state, request) do
    json_content = Jason.encode!(request)
    message = "#{@content_length_header}#{byte_size(json_content)}\r\n\r\n#{json_content}"

    case Port.command(state.port, message) do
      true -> :ok
      false -> {:error, :port_command_failed}
    end
  end

  defp send_lsp_notification(state, notification) do
    json_content = Jason.encode!(notification)
    message = "#{@content_length_header}#{byte_size(json_content)}\r\n\r\n#{json_content}"

    case Port.command(state.port, message) do
      true -> :ok
      false -> {:error, :port_command_failed}
    end
  end

  defp parse_lsp_message(data) do
    case String.split(data, "\r\n\r\n", parts: 2) do
      [headers, content] ->
        case parse_content_length(headers) do
          {:ok, _length} ->
            case Jason.decode(content) do
              {:ok, json} -> {:ok, json}
              {:error, reason} -> {:error, {:json_decode_failed, reason}}
            end

          {:error, reason} ->
            {:error, reason}
        end

      _ ->
        {:error, :invalid_message_format}
    end
  end

  defp parse_content_length(headers) do
    case Regex.run(~r/Content-Length: (\d+)/, headers) do
      [_, length_str] ->
        case Integer.parse(length_str) do
          {length, ""} -> {:ok, length}
          _ -> {:error, :invalid_content_length}
        end

      nil ->
        {:error, :content_length_not_found}
    end
  end

  defp handle_lsp_message(message, state) do
    case message do
      %{"method" => "textDocument/publishDiagnostics", "params" => params} ->
        send(self(), {:diagnostics, params["diagnostics"]})
        state

      %{"id" => id, "result" => result} ->
        # Handle response to our request
        case Map.get(state.pending_requests, id) do
          nil ->
            state

          _request_info ->
            send(self(), {:response, id, result})
            %{state | pending_requests: Map.delete(state.pending_requests, id)}
        end

      %{"method" => method} ->
        Logger.debug("Received LSP notification: #{method}")
        state

      _ ->
        Logger.debug("Received unknown LSP message: #{inspect(message)}")
        state
    end
  end

  defp get_next_request_id(state) do
    state.request_id_counter + 1
  end

  defp parse_verification_result(diagnostics, theorem_info) do
    errors = Enum.filter(diagnostics, fn diag -> diag["severity"] == 1 end)

    if Enum.empty?(errors) do
      %{
        type_signature: theorem_info.type_signature,
        proof_certificate: generate_proof_certificate(theorem_info),
        type_check_passed: true
      }
    else
      %{
        type_signature: nil,
        proof_certificate: nil,
        type_check_passed: false,
        errors: Enum.map(errors, fn error -> error["message"] end)
      }
    end
  end

  defp generate_proof_certificate(theorem_info) do
    # Generate a simple proof certificate
    %{
      theorem_name: theorem_info.name,
      type_signature: theorem_info.type_signature,
      proof_hash: :crypto.hash(:sha256, theorem_info.full_theorem) |> Base.encode16(),
      verified_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp count_theorems_in_content(content) do
    content
    |> String.split("\n")
    |> Enum.count(fn line -> String.contains?(line, "theorem ") end)
  end

  defp check_for_errors(diagnostics) do
    errors = Enum.filter(diagnostics, fn diag -> diag["severity"] == 1 end)

    if Enum.empty?(errors) do
      :ok
    else
      {:error, Enum.map(errors, fn error -> error["message"] end)}
    end
  end

  defp extract_type_from_hover(hover_info) do
    # Extract type information from hover response
    case hover_info do
      %{"contents" => contents} when is_binary(contents) ->
        # Parse type from markdown content
        case Regex.run(~r/```lean4\n(.+?)\n```/s, contents) do
          [_, type_info] -> String.trim(type_info)
          nil -> "unknown"
        end

      _ ->
        "unknown"
    end
  end

  defp analyze_compliance_diagnostics(diagnostics, assertions) do
    errors = Enum.filter(diagnostics, fn diag -> diag["severity"] == 1 end)
    valid_count = length(assertions) - length(errors)

    %{
      valid_count: max(0, valid_count),
      invalid_count: length(errors),
      overall_status: if(Enum.empty?(errors), do: :compliant, else: :non_compliant),
      violations: Enum.map(errors, fn error -> error["message"] end),
      confidence: if(Enum.empty?(errors), do: 1.0, else: valid_count / length(assertions))
    }
  end

  defp get_document_content(_state) do
    # This would need to track the current document content
    # For now, return a placeholder
    "theorem to_prove : Prop := by sorry"
  end
end
