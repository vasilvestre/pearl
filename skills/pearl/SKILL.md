---
name: pearl
description: Run Harbor and Terminal-Bench tasks with OpenCode using the pearl command line, and read the results. Use when the user mentions pearl, wants to benchmark OpenCode or compare models, configs, plugins or skills on Harbor tasks, asks why a benchmark trial failed, wants to see what an agent or its sub-agents did in a trial, or finds `harbor run` slow because it installs the agent every time.
---

# pearl

pearl reads Harbor job files, runs each trial in Docker with OpenCode, and writes Harbor's result folders.
It runs one agent, `opencode-v2`. For another agent use `harbor run`.

## Before the first run

- `pearl` on the `PATH`. If it is missing: clone https://github.com/vasilvestre/pearl and run
  `blood pkg fetch && blood build pearl.main -o ./pearl`, with Blood 0.0.20 and clang 16 or later.
- Docker with Compose, and Harbor to download tasks: `harbor download terminal-bench/sparql-university --cache`.
- The provider's key in the environment. Never write its value in a job, a command or a reply.

## Write a job

One file per arm. Two arms should differ by one thing only.

```json
{
  "job_name": "bare",
  "agents": [{
    "name": "opencode-v2",
    "model_name": "my-provider/my-model",
    "kwargs": {
      "version": "2.6.3",
      "opencode_config": {
        "providers": {
          "my-provider": {
            "package": "@opencode/ai/providers/openai-compatible",
            "settings": { "baseURL": "https://api.example.com/v1", "apiKey": "{env:MY_API_KEY}" },
            "models": { "my-model": { "name": "My model", "modelID": "my-model" } }
          }
        }
      }
    },
    "env": { "MY_API_KEY": "${MY_API_KEY}" }
  }],
  "datasets": [{
    "name": "terminal-bench/terminal-bench-2-1",
    "task_names": ["terminal-bench/sparql-university"]
  }]
}
```

- `version` must pin an OpenCode release.
- `"KEY": "${KEY}"` passes a secret by name. Other `env` values are plain text.
- The arm's name is `env.BENCH_ARM`, or `job_name`.
- `skills` of the agent lists folders to copy in. `environment.mounts` and `environment.extra_docker_compose` work as in Harbor.
- `kwargs.disable_web_search: true` stops the agent from looking the task up.
- pearl refuses a setting it does not know. Remove it, or use Harbor: do not work around the refusal.

## Run

```bash
pearl check bare.json harness.json
pearl run bare.json harness.json --name compare --samples 5 --slots 4
```

Always `check` first. It prepares one image per arm and asks each model one question, so a bad key or a retired model costs one request.
A run calls a paid model for every trial. Trials are tasks x samples x arms: tell the user the number before you start a large run.

Options: `--name` (default `run`), `--samples` (1), `--slots` (4), `--tasks a,b` (short names), `--out` (the job's `jobs_dir`, else `jobs`).

A run takes minutes to hours. Start it in the background.
The same command resumes it: finished trials are kept, `provider` and `infra` ones run again.
It stops by itself after six provider failures in a row.

## Read the results

```bash
pearl status jobs/compare
pearl view jobs
```

`status` prints one line per arm and one per failed trial, with the reason.
`view` serves http://127.0.0.1:8791 (`--port N` to change it) until you stop it. Run it in the background and give the user the link:
`/<run>` for the grid, `/<run>/<arm>-s<sample>/<trial>` for one trial.

| Outcome | Scored | Meaning |
| --- | --- | --- |
| `pass` | yes | The tests passed |
| `fail` | yes | The tests ran and failed |
| `timeout` | yes | The agent ran out of time |
| `agent-error` | yes | OpenCode reported an error or exited with one |
| `provider` | no | Quota, outage, retired model |
| `infra` | no | The container or the tests could not run |

Files of a trial, in `<out>/<run>/<arm>-s<sample>/<task>__1/`:

- `result.json`: `pearl.outcome`, `pearl.why`, times, tokens of the main session
- `agent/opencode-v2.txt`: the event stream, one JSON object per line, written while the agent works
- `verifier/test-stdout.txt`: what the tests printed

To explain a failure, read `pearl.why`, then the tests, then the end of the transcript.

## Pitfalls

- One sample proves little. Use five or more before you say an arm is better, and give the counts, not only a percentage.
- `status` leaves out sub-agent tokens. `pearl view` counts them. Compare arms with sub-agents there: the run page puts each arm against `bare`, or against the first one.
- Scores exclude `provider` and `infra`. If an arm has many, say so.
- "has N versions": keep in Harbor's cache only the task version you mean to run.
- The first run of a task builds its image, about two minutes. Later runs reuse it.
- Paths in a job are relative to the folder you run pearl from.
- A transcript shows whatever the agent printed. Read it before you publish it.
