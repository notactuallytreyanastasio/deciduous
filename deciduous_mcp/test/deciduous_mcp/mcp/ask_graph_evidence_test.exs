defmodule DeciduousMcp.MCP.AskGraphEvidenceTest do
  use DeciduousMcp.DataCase, async: false

  alias DeciduousMcp.Graph.{Edges, Nodes, Workspaces}
  alias DeciduousMcp.Test.McpClient

  @ws "ask-evidence"

  setup do
    {:ok, ws} = Workspaces.find_or_create(@ws)
    decision = node!(ws, "decision", "Copperfin caching design", "completed")

    {:ok, decision} =
      Nodes.update_node(decision.id, %{
        description: String.duplicate("Copperfin reasoning. ", 30) <> "Exception: v1 stays local."
      })

    # The critical relationship is deliberately newer than the cap's five
    # routine edges. The old rendering silently lost it from this context.
    for n <- 1..6 do
      note = node!(ws, "action", "Copperfin implementation step #{n}", "completed")
      edge!(ws, decision, note, "leads_to", "implementation")
    end

    rejected = node!(ws, "option", "Copperfin Redis option", "rejected")

    edge!(
      ws,
      rejected,
      decision,
      "rejected",
      "Single instance did not justify operations overhead"
    )

    retired = node!(ws, "observation", "Copperfin earlier outage evidence", "superseded")
    edge!(ws, decision, retired, "requires", "The failure evidence constrains the design")
    revisit = node!(ws, "revisit", "Copperfin re-evaluation", "pending")

    edge!(
      ws,
      decision,
      revisit,
      "leads_to",
      "Multiple instances challenge the earlier assumption"
    )

    %{
      ws: ws,
      decision: decision,
      retired: retired,
      revisit: revisit,
      rejected: rejected,
      client: McpClient.connect()
    }
  end

  defp node!(ws, type, title, status) do
    {:ok, node} = Nodes.create_node(ws.id, %{node_type: type, title: title, status: status})
    node
  end

  defp edge!(ws, from, to, type, rationale) do
    {:ok, edge} =
      Edges.create_edge(ws.id, %{
        from_node_id: from.id,
        to_node_id: to.id,
        edge_type: type,
        rationale: rationale
      })

    edge
  end

  defp ask(client, extra \\ %{}) do
    McpClient.call!(
      client,
      "ask_graph",
      Map.merge(
        %{
          "workspace" => @ws,
          "question" => "Copperfin caching",
          "detail" => "lean",
          "include_retired" => false,
          "evidence_mode" => "preserve"
        },
        extra
      )
    )
  end

  defp hit(answer, node), do: Enum.find(answer["results"], &(&1["id"] == node.id))

  test "retired observations are supporting evidence, not result candidates", ctx do
    answer = ask(ctx.client)
    refute hit(answer, ctx.retired)
    assert answer["candidate_omissions"]["retired_notes"] == 1
    assert answer["applicability"] == "not_inferred"
    decision = hit(answer, ctx.decision)
    assert decision["role"] == "candidate"
    evidence = Enum.find(decision["connects_to"], &(&1["node_id"] == ctx.retired.id))
    assert evidence["status"] == "superseded"
    assert evidence["change_id"] == ctx.retired.change_id
    assert evidence["role"] == "supporting_evidence"
    assert evidence["retired"]
    assert evidence["rationale"] == "The failure evidence constrains the design"
  end

  test "lean context prioritizes late constraints and revisits and reports all omissions", ctx do
    answer = ask(ctx.client)
    decision = hit(answer, ctx.decision)
    assert length(decision["connects_to"]) == 5

    assert Enum.map(Enum.take(decision["connects_to"], 2), & &1["node_id"]) ==
             [ctx.retired.id, ctx.revisit.id]

    assert decision["connects_to_total"] == 8

    assert decision["context_coverage"]["connects_to"] == %{
             "total" => 8,
             "shown" => 5,
             "omitted" => %{"retired_filter" => 0, "edge_limit" => 3}
           }

    assert decision["context_coverage"]["connected_from"] == %{
             "total" => 1,
             "shown" => 1,
             "omitted" => %{"retired_filter" => 0, "edge_limit" => 0}
           }

    assert hd(decision["connected_from"])["node_id"] == ctx.rejected.id
    assert hd(decision["connected_from"])["status"] == "rejected"
  end

  test "expansion recovers the exact description and complete edge rationale", ctx do
    answer = ask(ctx.client)
    decision = hit(answer, ctx.decision)
    assert decision["description_truncated"]
    refute decision["description"] =~ "Exception: v1 stays local."

    assert decision["expansion"] == %{
             "tool" => "show_node",
             "arguments" => %{"workspace" => @ws, "node_id" => ctx.decision.id}
           }

    expanded =
      McpClient.call!(
        ctx.client,
        decision["expansion"]["tool"],
        decision["expansion"]["arguments"]
      )

    assert expanded["description"] == ctx.decision.description
    assert length(expanded["edges_from"]) == 8

    assert Enum.any?(
             expanded["edges_from"],
             &(&1["to"] == ctx.retired.id and
                 &1["rationale"] == "The failure evidence constrains the design")
           )

    rerun = answer["evidence_expansion"]
    full = McpClient.call!(ctx.client, rerun["tool"], rerun["arguments"])
    assert hit(full, ctx.retired)
    assert hit(full, ctx.decision)["description_truncated"] == false

    assert hit(full, ctx.decision)["context_coverage"]["connects_to"]["omitted"]["edge_limit"] ==
             0
  end

  test "no-context calls retain description and node expansion without inventing context counts",
       ctx do
    answer = ask(ctx.client, %{"include_context" => false})
    decision = hit(answer, ctx.decision)
    assert decision["description_truncated"]
    assert decision["expansion"]["arguments"]["node_id"] == ctx.decision.id
    assert decision["context_coverage"] == %{"state" => "not_requested"}
    refute Map.has_key?(decision, "connects_to")
    refute Map.has_key?(decision, "connects_to_total")
  end

  test "legacy remains the default and preserves Adam's filtering and response shape", ctx do
    legacy = ask(ctx.client, %{"evidence_mode" => "legacy"})

    default_args = %{
      "workspace" => @ws,
      "question" => "Copperfin caching",
      "detail" => "lean",
      "include_retired" => false
    }

    assert McpClient.call!(ctx.client, "ask_graph", default_args) == legacy
    refute Map.has_key?(legacy, "evidence_mode")
    decision = hit(legacy, ctx.decision)
    refute Map.has_key?(decision, "expansion")
    refute Map.has_key?(decision, "context_coverage")
    assert decision["connects_to_total"] == 7
    refute Enum.any?(decision["connects_to"], &(&1["node_id"] == ctx.retired.id))
    refute Enum.any?(decision["connects_to"], &Map.has_key?(&1, "status"))
  end

  test "global expansion uses actual workspaces, and a pinned client cannot expand foreign nodes",
       ctx do
    {:ok, other_ws} = Workspaces.find_or_create("ask-evidence-other")
    other = node!(other_ws, "decision", "Copperfin separate project", "completed")
    global = ask(ctx.client, %{"workspace" => "*"})
    other_hit = hit(global, other)
    assert other_hit["expansion"]["arguments"]["workspace"] == other_ws.name

    assert McpClient.call!(ctx.client, "show_node", other_hit["expansion"]["arguments"])["id"] ==
             other.id

    assert global["evidence_expansion"]["arguments"]["workspace"] == "*"

    pinned = McpClient.connect(pin: @ws)
    answer = ask(pinned, %{"workspace" => other_ws.name})
    refute hit(answer, other)
    assert hit(answer, ctx.decision)["expansion"]["arguments"]["workspace"] == @ws
    assert answer["evidence_expansion"]["arguments"]["workspace"] == @ws
    assert {:error, _} = McpClient.call(pinned, "show_node", other_hit["expansion"]["arguments"])
  end

  test "an empty candidate set retains a bounded rerun handle", ctx do
    {:ok, ws} = Workspaces.find_or_create("ask-evidence-retired-only")
    note = node!(ws, "observation", "Copperfin only retired evidence", "superseded")
    answer = ask(ctx.client, %{"workspace" => ws.name})
    assert answer["results"] == []
    assert answer["evidence_expansion"]["arguments"]["workspace"] == ws.name
    expanded = McpClient.call!(ctx.client, "ask_graph", answer["evidence_expansion"]["arguments"])
    assert hit(expanded, note)
  end
end
