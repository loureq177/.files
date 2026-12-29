#!/usr/bin/env bats
# Behavioral tests for workspace-sync (Kaneo close, PR comment wakeup, branch prune).

load helpers

@test "workspace-sync closes merged Kaneo tickets, wakes T3 on new PR comments, and prunes merged branches" {
    local tmp="$BATS_TEST_TMPDIR"
    mkdir -p "$tmp/bin" "$tmp/state"

    git init -q --bare "$tmp/origin.git"
    git init -q -b main "$tmp/repo"
    git -C "$tmp/repo" config user.email "t@example.com"
    git -C "$tmp/repo" config user.name "Test"
    printf 'ok\n' >"$tmp/repo/a.txt"
    git -C "$tmp/repo" add -A && git -C "$tmp/repo" commit -q -m "init"
    git -C "$tmp/repo" remote add origin "$tmp/origin.git"
    git -C "$tmp/repo" push -q -u origin main
    git -C "$tmp/repo" branch fix/merged
    git -C "$tmp/repo" branch feat/open

    cat >"$tmp/bin/gh" <<'EOF'
#!/usr/bin/env bash
case "$*" in
*"--state merged"*) printf '[{"number":150,"title":"fix","body":"Ticket: HAL-276","headRefName":"fix/merged"}]\n' ;;
*"--state open"*)   cat "$FAKE_OPEN_PRS" ;;
*)                  printf '[]\n' ;;
esac
EOF
    chmod +x "$tmp/bin/gh"

    python3 - "$REPO/home/.local/bin/workspace-sync" "$tmp" <<'PY'
import http.server, json, os, pathlib, subprocess, sys, threading

bin_path, tmp = sys.argv[1], pathlib.Path(sys.argv[2])
hits = {"kaneo": [], "webhook": []}

class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *_): pass
    def do_GET(self):
        body = [{"id": "p1", "slug": "HAL"}] if self.path.startswith("/api/project") else {"data": {"columns": [{"slug": "in-progress", "isFinal": False, "tasks": [{"id": "t276", "number": 276}]}]}}
        self.send_response(200); self.end_headers(); self.wfile.write(json.dumps(body).encode())
    def do_PUT(self):
        hits["kaneo"].append((self.path, json.loads(self.rfile.read(int(self.headers["Content-Length"])))))
        self.send_response(200); self.end_headers(); self.wfile.write(b"{}")
    def do_POST(self):
        hits["webhook"].append(json.loads(self.rfile.read(int(self.headers["Content-Length"]))))
        self.send_response(200); self.end_headers(); self.wfile.write(b"{}")

srv = http.server.HTTPServer(("127.0.0.1", 0), H)
threading.Thread(target=srv.serve_forever, daemon=True).start()
port = srv.server_address[1]
(tmp / "cfg.json").write_text(json.dumps({
    "kaneoWorkspaceId": "ws1", "kaneoApiUrl": f"http://127.0.0.1:{port}/api",
    "t3WebhookUrl": f"http://127.0.0.1:{port}/hook",
    "repos": [{"slug": "o/r", "path": str(tmp / "repo")}],
}))
open_prs = tmp / "open.json"
open_prs.write_text(json.dumps([{"number": 161, "url": "https://x/161", "headRefName": "feat/open", "comments": [{"id": "c1", "body": "old", "author": {"login": "u"}, "url": "https://x/1"}], "reviews": []}]))
env = {**os.environ, "PATH": f"{tmp / 'bin'}:{os.environ['PATH']}", "KANEO_API_KEY": "k", "FAKE_OPEN_PRS": str(open_prs)}
cmd = [bin_path, "--config", str(tmp / "cfg.json"), "--state-dir", str(tmp / "state")]

d1 = json.loads(subprocess.check_output(cmd, env=env, text=True))
assert d1["kaneoClosed"] == ["HAL-276"] and hits["kaneo"] == [("/api/task/status/t276", {"status": "done"})], (d1, hits)
assert hits["webhook"] == [] and d1["pruned"] == [{"repo": "o/r", "deleted": ["fix/merged"]}], (d1, hits)

open_prs.write_text(json.dumps([{"number": 161, "url": "https://x/161", "headRefName": "feat/open", "comments": [{"id": "c1", "body": "old", "author": {"login": "u"}, "url": "https://x/1"}, {"id": "c2", "body": "fix this", "author": {"login": "u"}, "url": "https://x/2"}], "reviews": []}]))
d2 = json.loads(subprocess.check_output(cmd, env=env, text=True))
assert d2["kaneoClosed"] == [] and len(hits["webhook"]) == 1 and hits["webhook"][0]["commentBody"] == "fix this", (d2, hits)
srv.shutdown()
PY
    ! git -C "$tmp/repo" show-ref --verify --quiet refs/heads/fix/merged
    git -C "$tmp/repo" show-ref --verify --quiet refs/heads/feat/open
}
