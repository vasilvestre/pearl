# pearl

Runs [Harbor](https://pypi.org/project/harbor/) tasks with [OpenCode](https://opencode.ai).
Written in [Blood](https://github.com/anomalyco/blood). Pearl, Harbor.

It reads the job files Harbor reads and writes the result folders Harbor writes.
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

## Use

```bash
harbor download terminal-bench/sparql-university --cache
pearl check bare.json harness.json
pearl run bare.json harness.json --name baseline --samples 5 --slots 8
pearl status jobs/baseline
```

`status` also reads runs made by `harbor run`, when their folders are named `<arm>-s<sample>`.

| Option | Default | |
| --- | --- | --- |
| `--name` | `run` | Folder of the run. The same command again resumes it |
| `--samples` | 1 | Trials per task and arm |
| `--slots` | 4 | Trials at the same time |
| `--tasks a,b` | all | Only these tasks |
| `--out` | the job's `jobs_dir`, else `jobs` | Where runs go |

A trial lands in `<out>/<name>/<arm>-s<sample>/<task>__1/`.
The arm is the job's `BENCH_ARM`, or its `job_name`.
Paths inside a job are relative to the folder you run pearl from.

## Outcomes

`pass`, `fail`, `timeout` and `agent-error` are scored.
`provider` and `infra` say nothing about the agent: pearl tries the trial three times, then leaves it out of the score.
Abandoned tries stay in `.retries/`.
Output tokens include reasoning. Tokens of sub-agent sessions are not counted.
The rules are in `src/verdict.blood`, with their tests next to it.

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

## Build

Needs Blood 0.0.20, clang 16 or later, and Docker with Compose.

```bash
blood test
blood build pearl.main -o ./pearl
```

## Video

`video/pearl.mp4` is drawn frame by frame by `video/src/film.blood`, glow included. ffmpeg only encodes it.
Its timings are read from `bench/overhead.jsonl`. `video/render.sh OUT.mp4` renders it again in about 40 seconds.
The logo is Blood's (MIT), the fonts are Libre Caslon Condensed and OpenMono (OFL).
pearl is not an official Blood project.
