#!/usr/bin/env python3
"""Times one trial with Harbor and with pearl, on the same task, image and agent.

A local fake model gives everyone the same instant answer, so what differs is
the runner. Three arms:

  harbor        harbor run as it is: every trial installs Node and OpenCode
  harbor-ready  harbor run started from the image pearl prepared
  pearl         pearl run, its model check included

"overhead" is the wall time of the whole command minus the task's own tests.
The order changes every round. Usage: overhead.py ROUNDS OUT.jsonl
"""
import datetime, http.server, json, os, pathlib, subprocess, sys, tempfile, threading, time

TASK, IMAGE, VERSION = "sparql-university", "alexgshaw/sparql-university:20251031", "2.6.3"
READY = f"pearl/{IMAGE.replace(':', '-')}:{VERSION}"
PEARL = pathlib.Path(__file__).resolve().parent.parent / "pearl"


class Model(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass

    def do_POST(self):
        self.rfile.read(int(self.headers["content-length"]))
        self.send_response(200)
        self.send_header("content-type", "text/event-stream")
        self.end_headers()
        for delta, stop in (({"role": "assistant", "content": "OK"}, None), ({}, "stop")):
            chunk = {"id": "x", "object": "chat.completion.chunk", "created": 1, "model": "m",
                     "choices": [{"index": 0, "delta": delta, "finish_reason": stop}],
                     "usage": {"prompt_tokens": 5, "completion_tokens": 1, "total_tokens": 6}}
            self.wfile.write(f"data: {json.dumps(chunk)}\n\n".encode())
        self.wfile.write(b"data: [DONE]\n\n")


def seconds(span):
    a, b = (datetime.datetime.fromisoformat(span[k]) for k in ("started_at", "finished_at"))
    return (b - a).total_seconds()


def once(arm, url, work):
    job = {"job_name": arm, "jobs_dir": str(work), "n_concurrent_trials": 1, "quiet": True,
           "datasets": [{"name": "terminal-bench/terminal-bench-2-1", "task_names": [f"terminal-bench/{TASK}"]}],
           "agents": [{"name": "opencode-v2", "model_name": "fake/m", "kwargs": {"version": VERSION, "opencode_config": {
               "providers": {"fake": {"package": "@opencode/ai/providers/openai-compatible",
                                      "settings": {"baseURL": url, "apiKey": "none"},
                                      "models": {"m": {"name": "m", "modelID": "m"}}}}}}}]}
    if arm == "harbor-ready":
        (work / "ready.yaml").write_text(f"services:\n  main:\n    image: {READY}\n    pull_policy: never\n")
        job["environment"] = {"extra_docker_compose": [str(work / "ready.yaml")]}
    (work / "job.json").write_text(json.dumps(job))
    command = [str(PEARL), "run", str(work / "job.json"), "--slots", "1"] if arm == "pearl" else ["harbor", "run", "-y", "-c", str(work / "job.json")]
    start = time.monotonic()
    done = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    wall = time.monotonic() - start
    results = [json.loads(p.read_text()) for p in work.rglob("result.json") if "__" in p.parent.name]
    if len(results) != 1 or not (results[0].get("verifier_result") or {}).get("rewards"):
        sys.exit(f"{arm}: the trial did not finish\n{done.stdout[-2000:]}\n{json.dumps(results)[:1500]}")
    r = results[0]
    tests = seconds(r["verifier"])
    return {"arm": arm, "wall": round(wall, 2), "tests": round(tests, 2), "overhead": round(wall - tests, 2),
            "agent": round(seconds(r["agent_execution"]), 2), "reward": r["verifier_result"]["rewards"]["reward"]}


gateway = subprocess.check_output(["docker", "network", "inspect", "bridge", "--format", "{{(index .IPAM.Config 0).Gateway}}"], text=True).strip()
server = http.server.ThreadingHTTPServer((gateway, 0), Model)
threading.Thread(target=server.serve_forever, daemon=True).start()
url = f"http://{gateway}:{server.server_port}"
arms = ["harbor", "harbor-ready", "pearl"]
for n in range(int(sys.argv[1])):
    for arm in arms[n % 3:] + arms[:n % 3]:
        row = once(arm, url, pathlib.Path(tempfile.mkdtemp(prefix="pearl-bench-")))
        row |= {"round": n + 1, "load": round(os.getloadavg()[0], 1), "at": datetime.datetime.now(datetime.timezone.utc).isoformat(timespec="seconds")}
        with open(sys.argv[2], "a") as f: f.write(json.dumps(row) + "\n")
        print(row, flush=True)
