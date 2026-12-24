# Notes for agents

pearl runs Harbor tasks with OpenCode, in Blood 0.0.20.
Read this before you change it. Contribution rules are in [CONTRIBUTING.md](CONTRIBUTING.md).

## Layout

| File | |
| --- | --- |
| `src/pearl.blood` | Command line, queue of trials, retries, `status` |
| `src/job.blood` | Reads a Harbor job and a task's `task.toml`, refuses what it cannot honour |
| `src/suite.blood` | A suite: lays each arm on the base, gives jobs |
| `src/record.blood` | `run.json`: what ran, and why a run may not resume |
| `src/trial.blood` | One trial: prepared image, container, agent, tests, `result.json` |
| `src/verdict.blood` | Why a trial ended the way it did. Pure, no files |
| `src/session.blood` | The transcript, from OpenCode's database or its event stream; hides secrets |
| `src/view.blood` | The pages of `pearl view` |
| `src/debug.blood` | The text of `pearl debug`, from what `view` reads |
| `src/update.blood` | `pearl update`: latest release, checksum, then a rename over the binary |
| `src/*_tests.blood` | Tests, beside what they test |
| `bench/` | Timing against Harbor: `overhead.py`, and its rows in `overhead.jsonl` |
| `video/` | The film, a Blood package of its own |
| `skills/pearl/` | The skill `npx skills add` installs |

## Commands

```bash
blood pkg fetch                      # once after a clone
blood check                          # types, a few seconds
blood test                           # no Docker, no network
blood build pearl.main -o ./pearl    # about a minute
```

`pearl check` and `pearl run` start containers and call a paid model. The tests never do.

## Rules

- **A secret travels by name.** A job says `"KEY": "${KEY}"`, and `docker compose exec -e KEY` inherits it.
  The value reaches no command line, no `config.json`, no file pearl writes.
- **Honour a setting or refuse it.** Ignoring one changes what a result means. `only(...)` in `src/job.blood` lists what is known.
- **The result folder is Harbor's.** Other tools read `result.json`, `config.json`, `agent/`, `verifier/`.
  What pearl adds goes under the `pearl` key.
- **Every folder with a `result.json` counts as a trial.** A probe writes `probe.json`, an abandoned try is renamed `attempt.json`.
- **A page shows untrusted text.** Escape every value with `esc`, check every name from a URL with `safe`.
  `view` answers on 127.0.0.1 and checks `Host`, so a web site cannot read it.
- **A Compose project is named from the whole path.** Two runs at once have trials of the same name.
- A trap ends the whole process, server included. For outside data use what can fail, not what can trap.

## Release

Change `VERSION` in `src/pearl.blood`, commit, then push the tag `vX.Y.Z`. `release.yml` builds and tests three
systems, checks that the binary says the tag's version, and publishes the archives.
The macOS archive joins the release when GitHub finds a Mac. If it gives up, rerun the failed jobs of that run.
Started by hand (`gh workflow run release`), it does all but publish.

## Verdicts

`judge` in `src/verdict.blood` takes the first that holds:

1. The provider failed for good, or time ran out on a provider retry: `provider`.
2. Time ran out and there is no reward: `timeout`.
3. No reward: `infra`.
4. Reward 1: `pass`.
5. The tests could not download their own tools: `infra`. The three signs of that are all required.
6. Time ran out: `timeout`. OpenCode reported an error or a non-zero exit: `agent-error`.
7. Otherwise: `fail`.

A 400, 413 or 422, or an overflowing context, comes from what the agent sent. It is not a provider failure.
`provider` and `infra` are tried three times and never scored.
Six provider failures in a row stop the run.

## Where a transcript comes from

OpenCode's database holds every session, but only root can read it while the agent works.
Until then `view` reads `agent/opencode-v2.txt`, the event stream of the main session.
A child session names its parent in `parent_id`, or in `parentSessionID` of its metadata when AWF started it.

## Blood 0.0.20

What cost time here:

- `blood show NAME` prints any definition, `std` and packages included. Ask it before guessing.
- `scope(max_concurrency = n)` takes a literal only. Hence the queue of workers in `run`.
- `str` has no `+`: interpolate `"$a$b"`, or `push`. A literal dollar is `$$` in a plain string; a raw string `r#"..."#` keeps `$`.
- An empty `Vec` needs its type: `let xs: Vec<str> = []`.
- A parameter is a view. `.clone()` what you keep, `move` what you give away.
- Lowercase is `std.text.lower(s)`. Square root, exp and cos are in `std.f64`.
- `std.text.Char` has no `Show`. Write `let code: u32 = c`.
- A float changed in a loop needs its type: `let x: f64 = 0.0`.
- An error that is an enum is matched by variant or `_`, not with `{ .. }`.
- Packages: `blood pkg add NAME --caps ...`, then the `grants` it prints, then `blood pkg lock`.
- Tests can swap the machine: `std.sys.MemFs()`, `std.sys.Clock.Fixed`, and `http.call` for a page without a socket.

## The video

```bash
video/render.sh video/pearl.mp4      # about 90 seconds, needs ffmpeg
```

`video/src/film.blood` writes raw frames, six processes draw a part each, ffmpeg encodes.
GitHub only plays a video it hosts. After a new render, run `video/github.sh pearl.mp4`, drop the result in the text box of a new issue, and put the `user-attachments` address it gives alone on its line in the README.
`video/src/shots.blood` films the pages of `pearl view`: each page is drawn flat, then seen by a camera in perspective.
The run and its deltas come from `video/run.tsv`, copied from the page of a finished run. The trial with two sub-agents is real too, and so is the failure `pearl debug` shows, shortened; the `opencode.json` is an example.
The timings come from `bench/overhead.jsonl`, except the 181 seconds of the second scene: the median of 87 real trials.
When the length changes, change `total` and `step` in `render.sh` too.

Letters are outlines, because Blood's `svg` package draws no text. New characters or fonts:

```bash
cd video && uv run glyphs.py FONT_DIR BLOOD_SVG > glyphs.tsv
```

To measure again, build pearl, prepare the image with one `pearl check` on `sparql-university`, then run
`python3 bench/overhead.py 5 out.jsonl`. It needs Harbor and takes about 20 minutes. Keep the machine quiet.
