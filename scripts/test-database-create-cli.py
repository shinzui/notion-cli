#!/usr/bin/env python3
"""Exercise database create output streams and aliases against a local Notion fixture."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

EXE = str(Path(sys.argv[1]).resolve())
DB = '11111111-2222-3333-4444-555555555555'
DS = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
PAGE = '99999999-8888-7777-6666-555555555555'
REF = {'object': 'user', 'id': DS}
DATABASE = {'object': 'database', 'id': DB, 'title': [], 'description': [],
            'created_time': '2026-10-12T00:00:00.000Z',
            'last_edited_time': '2026-10-12T00:00:00.000Z',
            'created_by': REF, 'last_edited_by': REF, 'url': 'https://notion.so/' + DB,
            'parent': {'type': 'page_id', 'page_id': PAGE},
            'data_sources': [{'id': DS, 'name': 'Scratch'}], 'properties': {}, 'in_trash': False}
creates = []


class API(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self):
        body = json.dumps(DATABASE).encode()
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        assert self.path == '/v1/databases/' + DB, self.path
        self.send()

    def do_POST(self):
        self.rfile.read(int(self.headers['Content-Length']))
        assert self.path == '/v1/databases', self.path
        creates.append(self.path)
        self.send()


with tempfile.TemporaryDirectory(prefix='ntn-database-create-probe-') as tmp:
    server = ThreadingHTTPServer(('127.0.0.1', 0), API)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        config = Path(tmp) / 'config.kdl'
        config.write_text(f'workspace "probe" {{\n token "fixture-token"\n base-url "http://127.0.0.1:{server.server_port}/v1"\n}}\n')
        data = Path(tmp) / 'data'
        env = dict(os.environ, NTN_CONFIG=str(config), NTN_DATA=str(data))

        def run(*args, env=env):
            return subprocess.run([EXE, '-w', 'probe', *args], env=env, cwd=tmp, text=True,
                                  capture_output=True, timeout=20)

        def create(*flags, env=env):
            return run('database', 'create', '--page', PAGE, '--title', 'Scratch Tracker', *flags, env=env)

        def assert_alias(key):
            result = run('database', 'get', key, '--json')
            assert result.returncode == 0, f'alias {key!r} did not resolve: {result.stderr}'
            assert json.loads(result.stdout)['id'] == DB, result.stdout

        # JSON output: exactly one object on stdout, nothing on stderr, and the alias exists.
        for flags, key in [(['--alias', 'explicit'], 'explicit'),
                           (['--auto-alias'], 'scratch-tracker'),
                           (['--alias', 'preferred', '--auto-alias'], 'preferred')]:
            result = create('--json', *flags)
            assert result.returncode == 0, result.stderr
            assert result.stderr == '', result.stderr
            printed = json.loads(result.stdout)
            assert printed['id'] == DB, printed
            assert printed['data_sources'] == [{'id': DS, 'name': 'Scratch'}], printed
            assert_alias(key)

        # JSON output without an alias flag keeps its shape and creates no alias.
        result = create('--json')
        assert result.returncode == 0 and json.loads(result.stdout)['id'] == DB, result.stderr

        # Human output is unchanged, in order.
        result = create('--alias', 'human')
        assert result.returncode == 0, result.stderr
        lines = [line for line in result.stdout.splitlines()]
        assert len(lines) == 4, lines
        assert 'Created database: ' in lines[0] and 'Scratch Tracker' in lines[0], lines
        assert lines[1] == 'Database ID: ' + DB, lines
        assert lines[2] == 'Data source ID: ' + DS, lines
        assert 'Alias ' in lines[3] and 'human' in lines[3] and lines[3].endswith(' created.'), lines
        assert_alias('human')

        # A failed alias write leaves JSON stdout empty, exits nonzero, and names the created database.
        blocked = Path(tmp) / 'blocked'
        blocked.write_text('not a directory\n')
        blocked_env = dict(env, NTN_DATA=str(blocked))
        for flags in [['--json', '--alias', 'bad'], ['--alias', 'bad']]:
            before = len(creates)
            result = create(*flags, env=blocked_env)
            assert result.returncode != 0, (flags, result.stdout)
            assert len(creates) == before + 1, 'the create request should have been sent'
            assert DB in result.stderr and 'do not repeat' in result.stderr, result.stderr
            if '--json' in flags:
                assert result.stdout == '', result.stdout

        print('Database-create streams: JSON and human output, explicit/automatic/preferred aliases, and alias failure passed.')
    finally:
        server.shutdown()
        server.server_close()
