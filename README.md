# pearl

[![BloodPkg](https://bloodpkg.org/badge/vasilvestre/pearl.svg)](https://bloodpkg.org/pkg/vasilvestre/pearl/)

Runs [Harbor](https://pypi.org/project/harbor/) tasks with [OpenCode](https://opencode.ai).
Written in [Blood](https://github.com/anomalyco/blood). Pearl, Harbor.

https://github.com/user-attachments/assets/e62049c3-a250-46c4-8222-5cfaed884f03

Harbor benchmarks coding agents: a container, a task, the agent, then hidden tests.
pearl reads the job files Harbor reads and writes the result folders Harbor writes.
It replaces `harbor run` for one agent, `opencode-v2`, on Docker.
Harbor itself is only needed to download the tasks.

## Why

| With `harbor run` | With pearl |
| --- | --- |
| Every trial installs Node and OpenCode, about three minutes | One image per task, prepared once |
| A retired model or a bad key shows up as failed trials | Each arm asks its model one question before the run starts |
| A provider outage counts as an agent error | It is named `provider`, tried again, and never scored |
| A test script that cannot download its tools writes 0 | The tests alone run again, up to three times |
| The provider goes down and every trial left fails | The run stops after six provider failures in a row |
| Several arms mean several runs | One queue runs the arms side by side, so a slow hour hits them all |

## Install

You need Docker with Compose. The [releases](https://github.com/vasilvestre/pearl/releases) have a binary for
Linux x64, Linux arm64 and macOS arm64. The Linux ones are static, so any distribution runs them.
The macOS one can reach the page later than the others. If it is not there yet, build pearl as below.

```bash
curl -fsSL https://github.com/vasilvestre/pearl/releases/latest/download/pearl-linux-x64.tar.gz | tar -xz pearl
```

Or build it, with [Blood 0.0.25](https://github.com/anomalyco/blood#get-started) and clang 16 or later:

```bash
git clone https://github.com/vasilvestre/pearl && cd pearl
blood pkg fetch
blood build pearl.main -o ./pearl
```

Put `./pearl` on your `PATH` if you want to call it from anywhere.
Later, `pearl update` replaces it with the latest release. Version 0.1.0 does not have that command: download the next one by hand.

Your coding agent can learn pearl too:

```bash
npx skills add vasilvestre/pearl
```

## Quick start

Download a task with Harbor:

```bash
harbor download terminal-bench/sparql-university --cache
```

Write a job, here `bare.json`. A job written for `harbor run` works too, within the [limits](#limits):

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

Then:

```bash
export MY_API_KEY=...
pearl check bare.json
pearl run bare.json --name first --samples 5 --slots 4
pearl status jobs/first
pearl view
```

`check` prepares the image of the first task, about two minutes, and asks the model one question.
Pass several jobs to compare arms: `pearl run bare.json harness.json --name compare`.

## Compare arms from one file

A suite describes every arm by what sets it apart from a shared job, the `base`:

```json
{
  "base": { "agents": [{ "name": "opencode-v2", "model_name": "my-provider/my-model", "kwargs": { "version": "2.6.3" } }] },
  "arms": {
    "bare": {},
    "harness": { "agents": [{ "skills": ["./skills"], "kwargs": { "opencode_config": { "plugins": ["my-plugin"] } } }] }
  },
  "tasks": {
    "short": ["terminal-bench/sparql-university", "terminal-bench/write-compressor"],
    "one": ["terminal-bench/sparql-university"]
  },
  "samples": 5,
  "slots": 4
}
```

```bash
pearl run bench.json --tasks short --arms bare,harness --name first
```

- Objects merge key by key. A list replaces the list, except `agents`, whose single entry merges. `null` removes a setting.
- `base` is a job without its tasks. The key of an arm is its name.
- `--tasks` takes the name of a list, or task names. You can leave it out when there is one list.
- `samples` and `slots` are defaults: the options win.

## Commands

| Command | |
| --- | --- |
| `pearl check FILE.json...` | Ask each arm's model one question, run no trial |
| `pearl run FILE.json...` | Run the trials. The same command again resumes the run |
| `pearl status RUN_DIR` | One line per arm, finished or not |
| `pearl debug DIR` | A run or one trial as short text, made for an agent |
| `pearl view [DIR] [--port N]` | The runs under `DIR` as pages. Defaults: `jobs`, port 8791 |
| `pearl update` | Replace this binary with the latest release, once its checksum matches |

`check` and `run` take these options:

| Option | Default | |
| --- | --- | --- |
| `--name` | `run` | Folder of the run |
| `--samples` | the suite's, else 1 | Trials per task and arm |
| `--slots` | the suite's, else 4 | Trials at the same time |
| `--tasks a,b` | all | Only these tasks, by short name, or a list of the suite |
| `--arms a,b` | all | Only these arms |
| `--model provider/model` | the job's | The model of every arm |
| `--out` | the job's `jobs_dir`, else `jobs` | Where runs go |

A trial lands in `<out>/<name>/<arm>-s<sample>/<task>__1/`.
The arm is the job's `BENCH_ARM`, or its `job_name`.
Paths inside a job are relative to the folder you run pearl from.

`run.json`, in the run's folder, says what ran: for each arm the model, the OpenCode version, the ID of every image,
and a hash of the configuration, the environment, the skills, the mounts and the compose files.
pearl refuses to resume a run when one of them changed, and names it. More samples, tasks or arms are fine.
The content of a folder mounted with `"type": "bind"` is not checked.

## See what the agent did

`pearl view` serves pages on `127.0.0.1` and nowhere else.

- The home page: every run, its state, its score per arm, and when it was last active.
- The run: every task, arm and sample, with what passed, failed, runs or has not started.
- The arms against each other: points passed, agent time, tokens, cost and tool calls, task by task, and whether the gap in passes is more than luck.
- The provider: wait before the first visible token and tokens a second, per arm. Not a score: it says whether the provider may explain a gap in time.
- The trial: agent, model, OpenCode version, time, tokens, cost, and why it ended that way.
- How fast it went: tokens a second, wait before the first visible token, largest context, and each tool with its calls, failures and time.
- The transcript: each message, tool call and result. It follows a pearl trial while it runs.
- Sub-agents: each session on its own, with its agent, tokens and cost, once the agent is done.
- The output of the tests, the skills, and `opencode.json` with its secrets hidden.

It reads runs made by `harbor run` too, when their folders are named `<arm>-s<sample>`.
Harbor copies the log out when the trial ends, so those trials have no live transcript.

Harbor has its own viewer, `harbor view`, and it covers every agent.
It shows the trajectory of a trial once it has ended.
Its agent log tab reads `command-*/stdout.txt`, which `opencode-v2` does not write, so it stays empty here.

Only the configuration is filtered.
The transcript and the tests show what the agent printed, secrets included if it printed any.
Read a page before you share it.

## Let an agent debug it

`pearl debug` prints what `view` shows as text, short enough for an agent to read whole.

```bash
pearl debug jobs/compare                              # the run: arms, failures, trials far from the usual
pearl debug jobs/compare/bare-s1/sparql-university__1 # one trial: why, tools, failed calls, last steps, tests
```

A trial's report ends with the commands that say more: `--steps` lists every step, `--step 0.12` prints one in full,
and `--config` prints `opencode.json` with its secrets hidden.
With the [skill](#install), you can ask your agent to run a job, find what broke, change one thing and compare.

## Is it faster?

One trial, median of five, the task's own tests left out:

| | Seconds | Range |
| --- | --- | --- |
| `harbor run` | 140.5 | 139.4 to 144.2 |
| `harbor run`, started from pearl's prepared image | 27.4 | 27.2 to 30.3 |
| `pearl run`, its model check included | 16.1 | 15.1 to 18.9 |

So 8.7 times less waiting than stock Harbor, and 1.7 times less when Harbor gets the same image.
Most of the gain is the prepared image, not the language.

What this does not say: a real agent works for minutes, and pearl does not make it work faster.
The model here is a local fake that answers at once, the task is `sparql-university`, and Harbor is 0.30.0.
Building the image takes about two minutes, once per task, and is not counted.
The machine was running another benchmark; the order of the three changed every round.
The rows are in `bench/overhead.jsonl`. To measure again, prepare the image with one `pearl check`, then:

```bash
python3 bench/overhead.py 5 out.jsonl
```

## Outcomes

`pass`, `fail`, `timeout` and `agent-error` are scored.
`provider` and `infra` say nothing about the agent: pearl tries the trial three times, then leaves it out of the score.
Abandoned tries stay in `.retries/`.
The rules are in `src/verdict.blood`, with their tests next to it.

Output tokens include reasoning.
Tokens a second cover the whole request, thinking included. They need OpenCode's database, so they show once the agent is done.

`result.json` and `pearl status` count the main session only. The pages of a run and of a trial in `pearl view` add the sub-agents.

## Limits

pearl refuses what it cannot honour, and says which setting.
Today that is: a task without a `docker_image`, without internet, with a GPU, with several steps, with its own MCP servers or its own environment variables.
A job needs explicit `task_names`, one agent, and a pinned OpenCode version.
pearl does not check a dataset's `ref`: it uses the one version of a task in Harbor's cache, and stops if there are several.
An interrupted run can leave a container behind. It stops by itself once the task's time is up.
Tasks must run as root on a Debian or Ubuntu image.

Secrets are written `"KEY": "${KEY}"` in a job.
pearl passes them by name, so they reach neither a command line nor a file of its own.
The agent can still print them: read a log before you publish it.

## Contributing

Pull requests must be written by an AI. Really: [CONTRIBUTING.md](CONTRIBUTING.md).
Issues are open to everyone.

## Credits

`video/pearl.mp4` is drawn frame by frame by `video/src/film.blood`, glow included. ffmpeg only encodes it.
Its timings are read from `bench/overhead.jsonl`, and the run it shows is a real one, in `video/run.tsv`.
The logo is Blood's (MIT), the fonts are Libre Caslon Condensed and OpenMono (OFL).

pearl is not an official Blood project, nor a Harbor or OpenCode one.
[MIT](LICENSE).
