defmodule Mix.Tasks.Deciduous.EvidenceEval do
  @shortdoc "Compare evidence availability on an external snapshot, rolled back locally"
  @moduledoc """
      MIX_ENV=test mix deciduous.evidence_eval --snapshot /private/graph.json \\
        --questions /private/questions.json --json /private/report.json

  Requires an existing, migrated local test database. Never creates or migrates
  a database. Imports one disposable workspace inside a shared SQL sandbox and
  rolls it back even on failure. Calls the in-process MCP router, not a live
  server. Full, lean and preserve modes use the same imported snapshot.

  --max-expansions defaults to 100 per question per mode. Output contains graph
  excerpts and must be outside this source repository. No semantic quality
  verdict is automated; the report explicitly requires human review.
  """
  use Mix.Task

  @impl true
  def run(argv) do
    {opts, args, invalid} =
      OptionParser.parse(argv,
        strict: [snapshot: :string, questions: :string, json: :string, max_expansions: :integer]
      )

    if invalid != [] or args != [], do: Mix.raise("unknown arguments")

    if Mix.env() != :test,
      do: Mix.raise("run with MIX_ENV=test; evidence eval requires SQL sandbox")

    guard_runtime!()

    Enum.each([:snapshot, :questions, :json], fn key ->
      unless opts[key], do: Mix.raise("missing --#{key}")
    end)

    output = Path.expand(opts[:json])
    repo_root = Mix.Project.project_file() |> Path.dirname() |> Path.dirname() |> Path.expand()

    if output == repo_root or String.starts_with?(output, repo_root <> "/"),
      do:
        Mix.raise(
          "--json must be outside the source repository; reports contain private evidence"
        )

    snapshot = opts[:snapshot] |> File.read!() |> Jason.decode!()
    questions = opts[:questions] |> File.read!() |> Jason.decode!()
    DeciduousMcp.Eval.EvidenceEval.validate!(snapshot, questions)

    System.put_env("PORT", "0")
    System.put_env("DECIDUOUS_BIND_ADDRESS", "127.0.0.1")

    System.put_env(
      "DECIDUOUS_MCP_TOKEN",
      Base.encode16(:crypto.strong_rand_bytes(32), case: :lower)
    )

    Mix.Task.run("app.config")
    guard_runtime!()
    Mix.Task.run("app.start")
    repo = DeciduousMcp.Repo
    guard_database!(repo.config())
    Ecto.Adapters.SQL.Sandbox.mode(repo, :manual)

    owner =
      Ecto.Adapters.SQL.Sandbox.start_owner!(repo, shared: true, ownership_timeout: :infinity)

    try do
      report =
        DeciduousMcp.Eval.EvidenceEval.run(snapshot, questions,
          max_expansions: opts[:max_expansions] || 100
        )

      File.write!(output, Jason.encode_to_iodata!(report, pretty: true))
      File.chmod!(output, 0o600)

      Mix.shell().info(
        "Wrote #{output}; #{length(report.questions)} questions, three modes. Semantic verdict: unassessed; human review required."
      )
    after
      Ecto.Adapters.SQL.Sandbox.stop_owner(owner)
    end
  end

  @doc false
  def guard_runtime! do
    if System.get_env("DECIDUOUS_ENV_FILE") not in [nil, ""] or
         System.get_env("DECIDUOUS_PREPARE_DATABASE") == "true" or
         System.get_env("DECIDUOUS_MCP_COMMAND") not in [nil, ""] or
         Application.get_env(:deciduous_mcp, :prepare_database_at_start, false) or
         Application.get_env(:deciduous_mcp, :command) not in [nil, ""] do
      Mix.raise("evidence eval refuses env files and database preparation/command settings")
    end

    guard_database!(Application.get_env(:deciduous_mcp, DeciduousMcp.Repo, []))
  end

  @doc false
  def guard_database!(config) do
    loopback = ["localhost", "127.0.0.1", "::1"]
    url = config[:url]

    unless config[:hostname] in loopback and
             (is_nil(url) or (is_binary(url) and URI.parse(url).host in loopback)),
           do: Mix.raise("only a local test database is allowed")
  end
end
