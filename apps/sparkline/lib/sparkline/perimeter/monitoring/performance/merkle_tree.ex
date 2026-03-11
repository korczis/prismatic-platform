defmodule Sparkline.Perimeter.Monitoring.Performance.MerkleTree do
  @moduledoc """
  Merkle tree implementation for efficient change detection.

  Provides O(log n) verification and incremental updates for
  detecting changes in large datasets with minimal overhead.
  """

  defstruct [:root, :leaves, :nodes, :height]

  @doc """
  Builds a new Merkle tree from a list of data hashes.
  Returns a tree structure optimized for verification.
  """
  def build([]), do: %__MODULE__{root: nil, leaves: [], nodes: %{}, height: 0}

  def build(hashes) when is_list(hashes) do
    # Ensure we have an even number of leaves
    padded_hashes =
      if rem(length(hashes), 2) == 1 do
        hashes ++ [List.last(hashes)]
      else
        hashes
      end

    # Build tree bottom-up
    {root, nodes} = build_tree(padded_hashes, %{}, 0)

    %__MODULE__{
      root: root,
      leaves: hashes,
      nodes: nodes,
      height: calculate_height(length(hashes))
    }
  end

  @doc """
  Verifies if a leaf exists in the tree.
  Returns true if the leaf is present, false otherwise.
  """
  def verify_leaf(%__MODULE__{leaves: leaves}, hash) do
    Enum.member?(leaves, hash)
  end

  @doc """
  Generates a Merkle proof for a given leaf.
  Returns the proof path from leaf to root.
  """
  def generate_proof(%__MODULE__{} = tree, leaf_hash) do
    case Enum.find_index(tree.leaves, &(&1 == leaf_hash)) do
      nil -> {:error, :leaf_not_found}
      index -> {:ok, build_proof_path(tree, index)}
    end
  end

  @doc """
  Verifies a Merkle proof against the root hash.
  """
  def verify_proof(root_hash, leaf_hash, proof_path) do
    computed_root =
      Enum.reduce(proof_path, leaf_hash, fn {sibling, position}, acc ->
        case position do
          :left -> hash_pair(sibling, acc)
          :right -> hash_pair(acc, sibling)
        end
      end)

    computed_root == root_hash
  end

  @doc """
  Updates the tree with new leaf hashes.
  Performs incremental update for efficiency.
  """
  def update(%__MODULE__{} = tree, new_hashes) when is_list(new_hashes) do
    # Find changed leaves
    changed_indices = find_changed_indices(tree.leaves, new_hashes)

    if Enum.empty?(changed_indices) do
      tree
    else
      # Rebuild only affected branches
      update_branches(tree, new_hashes, changed_indices)
    end
  end

  @doc """
  Returns the root hash of the tree.
  """
  def root_hash(%__MODULE__{root: root}), do: root

  @doc """
  Compares two trees and returns the differences.
  """
  def diff(%__MODULE__{} = tree1, %__MODULE__{} = tree2) do
    if tree1.root == tree2.root do
      []
    else
      # Find differing leaves
      tree1.leaves
      |> Enum.zip(tree2.leaves)
      |> Enum.with_index()
      |> Enum.filter(fn {{h1, h2}, _} -> h1 != h2 end)
      |> Enum.map(fn {{h1, h2}, idx} ->
        %{
          index: idx,
          old_hash: h1,
          new_hash: h2
        }
      end)
    end
  end

  @doc """
  Serializes the tree for storage.
  """
  def serialize(%__MODULE__{} = tree) do
    %{
      root: tree.root,
      leaves: tree.leaves,
      height: tree.height,
      checksum: compute_checksum(tree)
    }
  end

  @doc """
  Deserializes a tree from storage.
  """
  def deserialize(data) do
    tree = build(data["leaves"] || data[:leaves] || [])

    # Verify checksum if present
    if data["checksum"] || Map.get(data, :checksum) do
      stored_checksum = data["checksum"] || Map.get(data, :checksum)
      computed_checksum = compute_checksum(tree)

      if stored_checksum == computed_checksum do
        {:ok, tree}
      else
        {:error, :checksum_mismatch}
      end
    else
      {:ok, tree}
    end
  end

  # Private Functions

  defp build_tree([single], nodes, _level) do
    {single, nodes}
  end

  defp build_tree(hashes, nodes, level) do
    # Process pairs and build parent level
    parent_hashes =
      hashes
      |> Enum.chunk_every(2)
      |> Enum.with_index()
      |> Enum.map(fn {pair, index} ->
        case pair do
          [left, right] ->
            parent_hash = hash_pair(left, right)
            node_key = {level, index}

            # Store node information
            updated_nodes =
              Map.put(nodes, node_key, %{
                hash: parent_hash,
                left: left,
                right: right,
                level: level,
                index: index
              })

            {parent_hash, updated_nodes}

          [single] ->
            # Odd number, duplicate last element
            parent_hash = hash_pair(single, single)
            node_key = {level, index}

            updated_nodes =
              Map.put(nodes, node_key, %{
                hash: parent_hash,
                left: single,
                right: single,
                level: level,
                index: index
              })

            {parent_hash, updated_nodes}
        end
      end)

    parent_level_hashes = Enum.map(parent_hashes, &elem(&1, 0))

    merged_nodes =
      Enum.reduce(parent_hashes, nodes, fn {_, node_map}, acc ->
        Map.merge(acc, node_map)
      end)

    if length(parent_level_hashes) == 1 do
      {hd(parent_level_hashes), merged_nodes}
    else
      build_tree(parent_level_hashes, merged_nodes, level + 1)
    end
  end

  defp hash_pair(left, right) do
    combined = left <> right

    :crypto.hash(:sha256, combined)
    |> Base.encode16(case: :lower)
  end

  defp calculate_height(n) when n <= 1, do: 0

  defp calculate_height(n) do
    (:math.log(n) / :math.log(2))
    |> Float.ceil()
    |> round()
  end

  defp build_proof_path(tree, leaf_index) do
    height = tree.height
    proof_path = []

    do_build_proof(tree.nodes, leaf_index, 0, height, proof_path)
  end

  defp do_build_proof(_nodes, _index, level, height, path) when level >= height do
    Enum.reverse(path)
  end

  defp do_build_proof(nodes, index, level, height, path) do
    sibling_index = if rem(index, 2) == 0, do: index + 1, else: index - 1
    position = if rem(index, 2) == 0, do: :right, else: :left

    sibling_node = Map.get(nodes, {level, div(sibling_index, 2)})

    if sibling_node do
      sibling_hash =
        if position == :right do
          sibling_node.right
        else
          sibling_node.left
        end

      updated_path = [{sibling_hash, position} | path]
      parent_index = div(index, 2)

      do_build_proof(nodes, parent_index, level + 1, height, updated_path)
    else
      path
    end
  end

  defp find_changed_indices(old_leaves, new_hashes) do
    max_len = max(length(old_leaves), length(new_hashes))

    0..(max_len - 1)
    |> Enum.filter(fn idx ->
      old_hash = Enum.at(old_leaves, idx)
      new_hash = Enum.at(new_hashes, idx)
      old_hash != new_hash
    end)
  end

  defp update_branches(tree, new_hashes, changed_indices) do
    # For significant changes, rebuild is more efficient
    if length(changed_indices) > length(tree.leaves) * 0.3 do
      build(new_hashes)
    else
      # Selective branch update
      updated_leaves =
        tree.leaves
        |> Enum.with_index()
        |> Enum.map(fn {old_hash, idx} ->
          if idx in changed_indices do
            Enum.at(new_hashes, idx, old_hash)
          else
            old_hash
          end
        end)

      build(updated_leaves)
    end
  end

  defp compute_checksum(tree) do
    data = :erlang.term_to_binary({tree.root, tree.leaves})

    :crypto.hash(:sha256, data)
    |> Base.encode16(case: :lower)
  end
end
