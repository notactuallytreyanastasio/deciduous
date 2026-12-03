defmodule DeciduousMcp.MCP.EvidenceProjection do
  @moduledoc """
  Opt-in presentation of candidates and their supporting context.

  This does not decide whether a statement is true or applicable today.
  Node lifecycle status is retained as evidence, not interpreted as currency.
  """

  alias DeciduousMcp.Graph.Nodes

  @semantic_edges ~w(chosen rejected requires blocks)

  def result(base, node, workspace, {out, inc}, opts) do
    base =
      base
      |> Map.put(:workspace, workspace)
      |> Map.put(:role, "candidate")
      |> Map.put(:description_truncated, base[:description_truncated] == true)
      |> Map.put(:expansion, %{
        tool: "show_node",
        arguments: %{workspace: workspace, node_id: node.id}
      })

    if opts[:include_context] do
      {shown_out, out_counts} = project(out, opts)
      {shown_inc, inc_counts} = project(inc, opts)

      base
      |> Map.put(:connects_to, shown_out)
      |> Map.put(:connected_from, shown_inc)
      |> Map.put(:connects_to_total, length(out))
      |> Map.put(:connected_from_total, length(inc))
      |> Map.put(:context_coverage, %{
        state: "included",
        connects_to: out_counts,
        connected_from: inc_counts
      })
      |> maybe_metadata(node, opts[:lean])
    else
      Map.put(base, :context_coverage, %{state: "not_requested"})
    end
  end

  defp project(edges, opts) do
    # Stable semantic precedence within a bounded projection. A revisit is a
    # node type, normally attached with leads_to, not a stored edge type.
    # The stable sort retains insertion order within each priority class.
    ordered = Enum.sort_by(edges, &priority/1)
    shown = if opts[:lean], do: Enum.take(ordered, opts[:edge_limit]), else: edges

    annotated =
      Enum.map(shown, fn edge ->
        edge
        |> Map.put(:role, "supporting_evidence")
        |> Map.put(:retired, Nodes.retired_note?(edge.node_type, edge.status))
      end)

    {annotated,
     %{
       total: length(edges),
       shown: length(shown),
       omitted: %{retired_filter: 0, edge_limit: length(edges) - length(shown)}
     }}
  end

  defp priority(%{node_type: "revisit"}), do: 0
  defp priority(%{edge_type: type}) when type in @semantic_edges, do: 0
  defp priority(%{edge_type: type}) when type in ~w(enables took_from), do: 1
  defp priority(_), do: 2

  defp maybe_metadata(base, _node, true), do: base
  defp maybe_metadata(base, node, _), do: Map.put(base, :metadata, node.metadata)
end
