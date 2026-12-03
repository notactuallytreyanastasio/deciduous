defmodule DeciduousMcp.Eval.EvidenceEvalTest do
  use DeciduousMcp.DataCase, async: false

  alias DeciduousMcp.Eval.EvidenceEval

  @first "11111111-1111-4111-8111-111111111111"
  @second "22222222-2222-4222-8222-222222222222"

  test "references count as available nodes without pretending their full text was returned" do
    answer = %{
      "question" => "the decisive qualification",
      "results" => [
        %{
          "id" => "server-a",
          "change_id" => @first,
          "title" => "Choice",
          "connects_to" => [
            %{"node_id" => "server-b", "edge_type" => "chosen", "rationale" => "bounded effort"}
          ]
        }
      ]
    }

    q = %{
      "required_change_ids" => [@first, @second],
      "required_edges" => [
        %{
          "from_change_id" => @first,
          "to_change_id" => @second,
          "edge_type" => "chosen",
          "rationale" => "bounded effort"
        }
      ],
      "required_facts" => ["the decisive qualification", "bounded effort"]
    }

    ids = %{"server-a" => @first, "server-b" => @second}
    direct = EvidenceEval.score(answer, [], q, ids)
    assert direct.nodes.recall == 1.0
    assert direct.edges.recall == 1.0
    assert direct.facts.missing == ["the decisive qualification"]

    expanded = [
      %{"id" => "server-b", "change_id" => @second, "description" => "the decisive qualification"}
    ]

    recovered = EvidenceEval.score(answer, expanded, q, ids)
    assert recovered.nodes.recall == 1.0
    assert recovered.facts.recall == 1.0
  end

  test "deleted nodes and incident edges are excluded and counted without changing original input" do
    graph = graph()

    deleted =
      hd(graph["nodes"])
      |> Map.merge(%{
        "id" => 9,
        "change_id" => "deleted-node",
        "deleted_at" => "2025-02-01T00:00:00Z"
      })

    incident = hd(graph["edges"]) |> Map.put("to_node_id", 9)

    snapshot = %{
      graph
      | "nodes" => graph["nodes"] ++ [deleted],
        "edges" => graph["edges"] ++ [incident]
    }

    q = %{"id" => "q1", "question" => "Why orchard?", "required_change_ids" => [@first]}
    {normalized, [_]} = EvidenceEval.validate!(snapshot, [q])
    assert length(normalized["nodes"]) == 2
    assert length(normalized["edges"]) == 1
    assert normalized["_evidence_eval_excluded"]["deleted_nodes"] == 1
    assert normalized["_evidence_eval_excluded"]["deleted_or_incident_edges"] == 1
    assert length(snapshot["nodes"]) == 3

    assert_raise ArgumentError, ~r/absent from the snapshot/, fn ->
      EvidenceEval.validate!(snapshot, [%{q | "required_change_ids" => ["deleted-node"]}])
    end
  end

  test "validation refuses missing gold IDs and invented edges, and normalizes server metadata" do
    graph = graph()
    q = %{"id" => "q1", "question" => "Why orchard?", "required_change_ids" => [@first]}
    {normalized, [_]} = EvidenceEval.validate!(graph, [q])
    assert hd(normalized["nodes"])["metadata_json"] == %{"branch" => "main"}

    assert_raise ArgumentError, ~r/absent from the snapshot/, fn ->
      EvidenceEval.validate!(graph, [%{q | "required_change_ids" => ["unknown"]}])
    end

    assert_raise ArgumentError, ~r/edge absent/, fn ->
      EvidenceEval.validate!(graph, [
        Map.put(q, "required_edges", [
          %{"from_change_id" => @second, "to_change_id" => @first, "edge_type" => "supersedes"}
        ])
      ])
    end
  end

  test "validation refuses ambiguous source IDs and missing edge dates" do
    graph = graph()
    q = %{"id" => "q1", "question" => "Why orchard?", "required_change_ids" => [@first]}

    for nodes <- [
          Enum.map(graph["nodes"], &Map.delete(&1, "id")),
          Enum.map(graph["nodes"], &Map.put(&1, "id", 7))
        ] do
      assert_raise ArgumentError, ~r/unique non-null source IDs/, fn ->
        EvidenceEval.validate!(%{graph | "nodes" => nodes}, [q])
      end
    end

    assert_raise ArgumentError, ~r/edges need creation dates/, fn ->
      EvidenceEval.validate!(
        %{graph | "edges" => Enum.map(graph["edges"], &Map.delete(&1, "created_at"))},
        [q]
      )
    end

    edge = hd(graph["edges"])
    inserted = edge |> Map.put("inserted_at", edge["created_at"]) |> Map.delete("created_at")
    {normalized, _} = EvidenceEval.validate!(%{graph | "edges" => [inserted]}, [q])
    assert hd(normalized["edges"])["created_at"] == edge["created_at"]
  end

  test "task refuses database preparation from environment and loaded runtime config" do
    original_env = System.get_env("DECIDUOUS_PREPARE_DATABASE")
    original_config = Application.get_env(:deciduous_mcp, :prepare_database_at_start)

    try do
      System.put_env("DECIDUOUS_PREPARE_DATABASE", "true")

      assert_raise Mix.Error,
                   ~r/refuses env files/,
                   &Mix.Tasks.Deciduous.EvidenceEval.guard_runtime!/0

      System.delete_env("DECIDUOUS_PREPARE_DATABASE")
      Application.put_env(:deciduous_mcp, :prepare_database_at_start, true)

      assert_raise Mix.Error,
                   ~r/refuses env files/,
                   &Mix.Tasks.Deciduous.EvidenceEval.guard_runtime!/0
    after
      if original_env,
        do: System.put_env("DECIDUOUS_PREPARE_DATABASE", original_env),
        else: System.delete_env("DECIDUOUS_PREPARE_DATABASE")

      if original_config == nil,
        do: Application.delete_env(:deciduous_mcp, :prepare_database_at_start),
        else: Application.put_env(:deciduous_mcp, :prepare_database_at_start, original_config)
    end
  end

  test "all modes use one snapshot, retain dates, report bytes and leave semantics unassessed" do
    q = %{
      "id" => "q1",
      "question" => "Why orchard?",
      "required_change_ids" => [@first, @second],
      "required_facts" => ["final qualification"]
    }

    report = EvidenceEval.run(graph(), [q], max_expansions: 10)
    assert report.snapshot_nodes == 2
    assert report.snapshot_edges == 1
    assert report.semantic_verdict =~ "unassessed"
    [row] = report.questions
    assert Enum.sort(Map.keys(row.modes)) == ["full", "lean", "preserve"]
    full = row.modes["full"]
    lean = row.modes["lean"]
    assert Enum.any?(full.answer["results"], &(&1["created_at"] == "2025-01-02T00:00:00.000000Z"))
    assert full.response_bytes == byte_size(Jason.encode!(full.answer))
    assert lean.show_node_calls > 0
    assert lean.show_node_calls <= 10
    assert lean.expanded.facts.recall == 1.0
    assert lean.direct.facts.recall == 0.0
    assert lean.semantic_verdict =~ "human review"
  end

  test "sandbox runner permits isolated container hosts but requires the sandbox pool" do
    EvidenceEval.ensure_sandbox!(hostname: "db", pool: Ecto.Adapters.SQL.Sandbox)

    assert_raise ArgumentError, ~r/requires the SQL sandbox/, fn ->
      EvidenceEval.ensure_sandbox!(hostname: "localhost", pool: DBConnection.ConnectionPool)
    end
  end

  test "task refuses non-loopback hosts and URL overrides" do
    for host <- ["localhost", "127.0.0.1", "::1"] do
      Mix.Tasks.Deciduous.EvidenceEval.guard_database!(hostname: host)
    end

    for config <- [
          [hostname: "db"],
          [hostname: "remote.example"],
          [],
          [hostname: "localhost", url: "postgres://remote.example/test"]
        ] do
      assert_raise Mix.Error, ~r/only a local test database/, fn ->
        Mix.Tasks.Deciduous.EvidenceEval.guard_database!(config)
      end
    end
  end

  test "runtime guard rechecks a database host overridden by loaded configuration" do
    original = Application.fetch_env!(:deciduous_mcp, DeciduousMcp.Repo)

    try do
      Application.put_env(:deciduous_mcp, DeciduousMcp.Repo, hostname: "localhost")
      Mix.Tasks.Deciduous.EvidenceEval.guard_runtime!()
      Application.put_env(:deciduous_mcp, DeciduousMcp.Repo, hostname: "remote.example")

      assert_raise Mix.Error, ~r/only a local test database/, fn ->
        Mix.Tasks.Deciduous.EvidenceEval.guard_runtime!()
      end
    after
      Application.put_env(:deciduous_mcp, DeciduousMcp.Repo, original)
    end
  end

  defp graph do
    %{
      "nodes" => [
        %{
          "id" => 7,
          "change_id" => @first,
          "node_type" => "option",
          "title" => "Orchard storage option",
          "description" => "A bounded orchard option",
          "status" => "pending",
          "created_at" => "2025-01-02T00:00:00Z",
          "updated_at" => "2025-01-02T00:00:00Z",
          "metadata" => %{"branch" => "main"}
        },
        %{
          "id" => 8,
          "change_id" => @second,
          "node_type" => "decision",
          "title" => "Choose orchard storage",
          "description" => String.duplicate("é orchard rationale ", 40) <> "final qualification",
          "status" => "completed",
          "created_at" => "2025-01-03T00:00:00Z",
          "updated_at" => "2025-01-03T00:00:00Z"
        }
      ],
      "edges" => [
        %{
          "from_node_id" => 7,
          "to_node_id" => 8,
          "edge_type" => "chosen",
          "rationale" => "bounded effort",
          "created_at" => "2025-01-03T00:00:00Z"
        }
      ]
    }
  end
end
