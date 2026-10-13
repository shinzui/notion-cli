#!/usr/bin/env python3
"""Check response metadata and page-create streams using a local HTTP fixture.

Usage: python3 scripts/test-response-json-cli.py PATH_TO_NTN [metadata|create]
No Notion credentials or live resources are used.
"""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

EXE = str(Path(sys.argv[1]).resolve())
MODE = sys.argv[2] if len(sys.argv) > 2 else "all"
DS = "aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee"
DB = "11111111-2222-3333-4444-555555555555"
PAGE = "22222222-3333-4444-5555-666666666666"
USER = {"object": "user", "id": DS}
BASE = {"created_time": "2026-10-12T00:00:00.000Z",
        "last_edited_time": "2026-10-12T00:00:00.000Z",
        "created_by": USER, "last_edited_by": USER,
        "url": "https://notion.test/" + PAGE}
PROPS = {
    "Name": {"id": "title", "type": "title", "title": []},
    "More": {"id": "more%3A", "type": "relation", "has_more": True,
             "relation": [{"id": DS}] * 25},
    "Complete": {"id": "complete", "type": "relation", "has_more": False,
                 "relation": []},
    "Absent": {"id": "absent", "type": "relation", "relation": [{"id": DS}]},
    "Select": {"id": "select", "type": "select", "select": None},
    "Number": {"id": "number", "type": "number", "number": None},
    "Formula": {"id": "formula", "type": "formula",
                "formula": {"type": "string", "string": "calculated"}},
    "People": {"id": "people", "type": "people", "people": [dict(
        USER, type="person", name="Person", avatar_url="https://notion.test/avatar", person={"email": "person@test.invalid"})]},
    "Rollup": {"id": "rollup", "type": "rollup", "rollup": {
        "type": "array", "function": "show_original", "array": [
            {"type": "number", "number": None},
            {"type": "relation", "relation": [], "has_more": True}]}},
    "Future": {"id": "future", "type": "future_value", "future_value": {"opaque": 42}},
}
PAGE_BODY = dict(BASE, object="page", id=PAGE, in_trash=False,
                 parent={"type": "data_source_id", "data_source_id": DS}, properties=PROPS)
SCHEMA = {"Name": {"id": "title", "name": "Name", "type": "title", "title": {}},
          "Files": {"id": "files", "name": "Files", "type": "files", "files": {}},
          "Number": {"id": "number", "name": "Number", "type": "number", "number": {"format": "number"}}}
DS_BODY = dict(BASE, object="data_source", id=DS, title=[], description=[],
               parent={"type": "database_id", "database_id": DB}, properties=SCHEMA)
requests = []
fail_append = None
fail_create = False
mixed = False
append_count = 0


class API(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, data, status=200):
        body = json.dumps(data).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        requests.append(("GET", self.path, None))
        if self.path == "/v1/data_sources/" + DS:
            self.send(DS_BODY)
        elif self.path == "/v1/databases/" + DB:
            self.send(dict(BASE, object="database", id=DB, title=[], description=[],
                           parent={"type": "page_id", "page_id": PAGE},
                           data_sources=[{"id": DS, "name": "Scratch"}], in_trash=False))
        elif self.path == "/v1/pages/" + PAGE:
            self.send(PAGE_BODY)
        elif self.path.startswith("/v1/blocks/" + PAGE + "/children"):
            self.send({"object": "list", "results": [], "has_more": False, "next_cursor": None})
        else:
            self.send({"object": "error", "status": 404, "code": "object_not_found", "message": self.path}, 404)

    def do_POST(self):
        if self.headers.get("Transfer-Encoding") == "chunked":
            chunks = []
            while True:
                size = int(self.rfile.readline().split(b";", 1)[0], 16)
                if size == 0:
                    self.rfile.readline()
                    break
                chunks.append(self.rfile.read(size))
                self.rfile.read(2)
            raw = b"".join(chunks)
        else:
            raw = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        body = {"multipart": True} if "/send" in self.path else json.loads(raw or b"{}")
        requests.append(("POST", self.path, body))
        if self.path.startswith("/v1/file_uploads"):
            self.send(dict(BASE, object="file_upload", id=DB, status="uploaded" if "/complete" in self.path else "pending",
                           in_trash=False, created_by={"id": DS, "type": "bot"}))
        elif self.path == "/v1/pages":
            if fail_create:
                self.send({"object": "error", "status": 400, "code": "validation_error", "message": "create rejected"}, 400)
            else:
                self.send(PAGE_BODY)
        elif self.path == "/v1/data_sources/" + DS + "/query":
            rows = [PAGE_BODY]
            if mixed:
                rows += [{"object": "page", "id": DB}, DS_BODY,
                         {"object": "data_source", "id": PAGE, "properties": {}},
                         {"object": "future_object", "opaque": 42}]
            self.send({"object": "list", "results": rows, "has_more": False,
                       "next_cursor": None, "request_status": {"type": "complete"}})
        else:
            self.send({"object": "error", "status": 400, "code": "validation_error", "message": self.path}, 400)

    def do_PATCH(self):
        global append_count
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        requests.append(("PATCH", self.path, body))
        assert self.path == "/v1/blocks/" + PAGE + "/children"
        append_count += 1
        if append_count == fail_append:
            self.send({"object": "error", "status": 400, "code": "validation_error", "message": "late append rejected"}, 400)
        else:
            self.send({"object": "list", "results": [], "has_more": False, "next_cursor": None})


with tempfile.TemporaryDirectory(prefix="ntn-response-probe-") as tmp:
    server = ThreadingHTTPServer(("127.0.0.1", 0), API)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        config = Path(tmp) / "config.kdl"
        config.write_text(f'workspace "probe" {{\n token "fixture-token"\n base-url "http://127.0.0.1:{server.server_port}/v1"\n}}\n')
        env = dict(os.environ, NTN_CONFIG=str(config), NTN_DATA=str(Path(tmp) / "data"))

        def run(*flags, override_env=None):
            global append_count
            requests.clear()
            append_count = 0
            return subprocess.run([EXE, "-w", "probe", *flags], env=override_env or env,
                                  cwd=tmp, text=True, capture_output=True, timeout=20)

        def success(result):
            assert result.returncode == 0, result.stderr
            return json.loads(result.stdout)

        if MODE in ["all", "metadata"]:
            props = success(run("page", "props", PAGE, "--json"))
            assert props == PROPS, (props, PROPS)
            page = success(run("page", "get", PAGE, "--json"))
            assert set(page) == {"page", "blocks"} and page["blocks"] == []
            assert page["page"]["properties"] == PROPS
            for flags in [[], ["--sort", "created_time:asc"], ["--limit", "1"]]:
                rows = success(run("datasource", "query", DS, "--json", *flags))
                assert rows[0]["properties"] == PROPS
            mixed = True
            rows = success(run("datasource", "query", DS, "--json", "--limit", "5"))
            assert len(rows) == 5 and rows[0]["properties"] == PROPS
            assert rows[1] == {"object": "page", "id": DB, "partial": True}
            assert rows[2]["object"] == "data_source" and rows[2]["properties"] == SCHEMA
            assert rows[3] == {"object": "data_source", "id": PAGE, "properties": {}, "partial": True}
            assert rows[4] == {"object": "future_object", "opaque": 42}
            mixed = False
            print("Response metadata: props/get/query shapes, true/false/absent relation flags, read-only/unknown/nested values, and mixed results passed.")

        if MODE in ["all", "create"]:
            for n in [0, 100, 101, 201]:
                markdown = Path(tmp) / f"{n}.md"
                markdown.write_text("\n\n".join(f"Block {i}" for i in range(n)))
                for alias_flags in [[], ["--alias", "explicit"], ["--auto-alias"], ["--alias", "preferred", "--auto-alias"]]:
                    result = run("page", "create", "--data-source", DS, "--title", "JSON probe",
                                 "--markdown", str(markdown), "--prop", "Number=42", "--json", *alias_flags)
                    page = success(result)
                    assert page["id"] == PAGE and page["url"] == PAGE_BODY["url"] and page["properties"] == PROPS
                    assert result.stderr == "", result.stderr
                    creates = [b for m, p, b in requests if p == "/v1/pages" and m == "POST"]
                    appends = [b for m, _, b in requests if m == "PATCH"]
                    assert len(creates) == 1
                    sent_props = creates[0]["properties"]
                    assert sent_props["Number"] == {"number": 42}, sent_props
                    assert all(not ({"id", "type", "has_more"} & p.keys()) for p in sent_props.values())
                    sizes = [len(creates[0].get("children", []))] + [len(b["children"]) for b in appends]
                    assert sizes == {0: [0], 100: [100], 101: [100, 1], 201: [100, 100, 1]}[n], sizes
                    texts = [c["paragraph"]["rich_text"][0]["text"]["content"] for b in [creates[0], *appends] for c in b.get("children", [])]
                    assert texts == [f"Block {i}" for i in range(n)], texts
                    if alias_flags:
                        key = "preferred" if "preferred" in alias_flags else "explicit" if "explicit" in alias_flags else "json-probe"
                        alias_result = run("page", "props", key, "--json")
                        assert success(alias_result) == PROPS

            for parent_flag, parent_id in [("--page", PAGE), ("--database", DB), ("--data-source", DS)]:
                result = run("page", "create", parent_flag, parent_id, "--title", "Plain", "--json")
                assert success(result)["id"] == PAGE

            upload = Path(tmp) / "upload.txt"
            upload.write_text("fixture file")
            result = run("page", "create", "--data-source", DS, "--title", "File upload", "--file", "Files=" + str(upload), "--json")
            assert success(result)["id"] == PAGE and result.stderr == ""
            assert len([r for r in requests if r[1].startswith("/v1/file_uploads")]) == 3

            result = run("page", "create", "--data-source", DS, "--title", "Human", "--prop", "Number=42", "--alias", "human")
            assert result.returncode == 0 and result.stderr == ""
            assert result.stdout == f"Created page: {PAGE_BODY['url']}\nPage ID: {PAGE}\n  Set \x1b[1mNumber\x1b[0m\nAlias \x1b[1m'human'\x1b[0m created.\n", repr(result.stdout)
            result = run("page", "create", "--page", PAGE, "--title", "Human chunks", "--markdown", str(markdown))
            assert result.returncode == 0 and result.stderr == ""
            assert result.stdout == f"Created page: {PAGE_BODY['url']}\nPage ID: {PAGE}\nAppended 201 blocks across 3 batches.\n", repr(result.stdout)
            result = run("page", "create", "--data-source", DS, "--title", "Human upload", "--file", "Files=" + str(upload))
            assert result.returncode == 0 and result.stderr == ""
            assert result.stdout == f"Uploading upload.txt...\nCreated page: {PAGE_BODY['url']}\nPage ID: {PAGE}\n  Set \x1b[1mFiles\x1b[0m\n", repr(result.stdout)
            result = run("page", "create", "--page", PAGE, "--title", "Raw", "--markdown-raw", str(markdown), "--json")
            assert success(result)["id"] == PAGE and "deprecated" in result.stderr

            for batch in [1, 2]:
                fail_append = batch
                result = run("page", "create", "--page", PAGE, "--title", "Failed", "--markdown", str(markdown), "--auto-alias", "--json")
                assert result.returncode == 1 and result.stdout == "", (result.returncode, result.stdout, result.stderr)
                assert PAGE in result.stderr and PAGE_BODY["url"] in result.stderr and "partial content" in result.stderr
                assert append_count == batch and len([r for r in requests if r[1] == "/v1/pages"]) == 1
                assert run("alias", "list").stdout.find("failed") == -1
            fail_append = None
            fail_create = True
            result = run("page", "create", "--page", PAGE, "--title", "Failed", "--json")
            assert result.returncode == 1 and result.stdout == "" and "create rejected" in result.stderr
            fail_create = False

            bad_dir = Path(tmp) / "not-a-directory"
            bad_dir.write_text("file")
            result = run("page", "create", "--page", PAGE, "--title", "Alias failure", "--alias", "bad", "--json",
                         override_env=dict(env, NTN_DATA=str(bad_dir)))
            assert result.returncode != 0 and result.stdout == "", (result.stdout, result.stderr)
            assert PAGE in result.stderr and PAGE_BODY["url"] in result.stderr, result.stderr
            print("Page-create streams: plain/property, parent variants, explicit/automatic aliases, 0/100/101/201 blocks, request encoding, human output, and create/append/alias failures passed.")
    finally:
        server.shutdown()
        server.server_close()
