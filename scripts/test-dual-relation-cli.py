#!/usr/bin/env python3
"""Check relation schema writes and preflight against a credential-free HTTP fixture."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

EXE = str(Path(sys.argv[1]).resolve())
LEFT = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
RIGHT = '11111111-2222-3333-4444-555555555555'
requests = []
reject = False


class API(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, data, status=200):
        body = json.dumps(data).encode()
        self.send_response(status)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def schema(self, properties=None):
        self.send({'object': 'data_source', 'id': LEFT, 'title': [], 'description': [],
                   'created_time': '2026-10-12T00:00:00.000Z',
                   'last_edited_time': '2026-10-12T00:00:00.000Z',
                   'created_by': {'object': 'user', 'id': LEFT},
                   'last_edited_by': {'object': 'user', 'id': LEFT},
                   'url': 'https://notion.so/' + LEFT,
                   'parent': {'type': 'database_id', 'database_id': LEFT},
                   'properties': properties or {}})

    def do_GET(self):
        requests.append(('GET', self.path, None))
        assert self.path == '/v1/data_sources/' + LEFT, self.path
        self.schema()

    def do_PATCH(self):
        body = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
        requests.append(('PATCH', self.path, body))
        assert self.path == '/v1/data_sources/' + LEFT, self.path
        if reject:
            self.send({'object': 'error', 'status': 404, 'code': 'object_not_found',
                       'message': 'Related data source is not accessible.', 'request_id': 'probe'}, 404)
        else:
            self.schema(body['properties'])


with tempfile.TemporaryDirectory(prefix='ntn-dual-probe-') as tmp:
    server = ThreadingHTTPServer(('127.0.0.1', 0), API)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        config = Path(tmp) / 'config.kdl'
        config.write_text(f'workspace "probe" {{\n token "fixture-token"\n base-url "http://127.0.0.1:{server.server_port}/v1"\n}}\n')
        env = dict(os.environ, NTN_CONFIG=str(config), NTN_DATA=str(Path(tmp) / 'data'))

        def run(*args):
            requests.clear()
            return subprocess.run([EXE, '-w', 'probe', 'datasource', 'add-prop', LEFT,
                                   '--name', 'Area', *args], cwd=tmp, env=env,
                                  text=True, capture_output=True, timeout=20)

        for flags, message in [
            (['--type', 'relation', '--related-ds', RIGHT, '--dual', ''], 'nonblank'),
            (['--type', 'relation', '--related-ds', RIGHT, '--dual', ' \t\n'], 'nonblank'),
            (['--type', 'checkbox', '--dual', 'Commitments'], 'only valid for --type relation'),
            (['--type', 'relation', '--dual', 'Commitments'], 'requires --related-ds'),
        ]:
            result = run(*flags)
            assert result.returncode == 1, (result.returncode, result.stderr)
            assert message in result.stderr, result.stderr
            assert not result.stdout, result.stdout
            assert requests == [], requests

        for dual, expected in [
            ([], {'data_source_id': RIGHT, 'type': 'single_property', 'single_property': {}}),
            (['--dual', 'Related Commitments'], {'data_source_id': RIGHT, 'type': 'dual_property',
             'dual_property': {'synced_property_name': 'Related Commitments'}}),
        ]:
            result = run('--type', 'relation', '--related-ds', RIGHT, *dual)
            assert result.returncode == 0, result.stderr
            assert [r[0] for r in requests] == ['GET', 'PATCH'], requests
            assert requests[1][2] == {'properties': {'Area': {'name': '', 'type': 'relation', 'relation': expected}}}, requests
            assert 'added' in result.stdout, result.stdout

        reject = True
        result = run('--type', 'relation', '--related-ds', RIGHT, '--dual', 'Commitments')
        assert result.returncode == 1, result.stderr
        assert 'object_not_found' in result.stderr and 'not accessible' in result.stderr, result.stderr
        assert not result.stdout, result.stdout
        assert [r[0] for r in requests] == ['GET', 'PATCH'], requests
        print('All 7 relation CLI scenarios passed (no credentials).')
    finally:
        server.shutdown()
        server.server_close()
