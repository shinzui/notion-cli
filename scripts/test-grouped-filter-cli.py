#!/usr/bin/env python3
"""Exercise grouped queries and network-free preflight against a local Notion fixture."""
import itertools
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

EXE = str(Path(sys.argv[1]).resolve())
DS = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
DB = '11111111-2222-3333-4444-555555555555'
REF = {'object': 'user', 'id': DS}
BASE = {'created_time': '2026-10-12T00:00:00.000Z',
        'last_edited_time': '2026-10-12T00:00:00.000Z',
        'created_by': REF, 'last_edited_by': REF, 'url': 'https://notion.so/' + DS}
ROWS = [dict(id=f'{i:08d}-bbbb-cccc-dddd-eeeeeeeeeeee', Status=status, A=a, B=b)
        for i, (status, a, b) in enumerate(itertools.product(['Proposed', 'Other'], [False, True], [False, True]), 1)]
FILTER = {'and': [{'property': 'Status', 'status': {'equals': 'Proposed'}},
                  {'or': [{'property': p, 'checkbox': {'equals': True}} for p in ['A', 'B']]}]}
requests = []
incomplete = False


def matches(row, f):
    if 'and' in f:
        return all(matches(row, c) for c in f['and'])
    if 'or' in f:
        return any(matches(row, c) for c in f['or'])
    if 'timestamp' in f:
        return True
    value = row[f['property']]
    condition = f.get('status', f.get('checkbox', f.get('select')))
    return value == condition['equals']


class API(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, data):
        body = json.dumps(data).encode()
        self.send_response(200)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        requests.append(('GET', self.path, None))
        if self.path == '/v1/data_sources/' + DB:
            body = json.dumps({'object': 'error', 'status': 404, 'code': 'object_not_found', 'message': 'database ID'}).encode()
            self.send_response(404)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            self.wfile.write(body)
        elif self.path == '/v1/databases/' + DB:
            self.send(dict(BASE, object='database', id=DB, title=[], description=[],
                           parent={'type': 'page_id', 'page_id': DS},
                           data_sources=[{'id': DS, 'name': 'Scratch'}], in_trash=False))
        else:
            assert self.path == '/v1/data_sources/' + DS
            properties = {p: {'id': p, 'name': p, 'type': 'checkbox', 'checkbox': {}} for p in ['A', 'B']}
            properties['Status'] = {'id': 'status', 'name': 'Status', 'type': 'status', 'status': {'options': [], 'groups': []}}
            self.send(dict(BASE, object='data_source', id=DS, title=[], description=[],
                           parent={'type': 'database_id', 'database_id': DB}, properties=properties))

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
        requests.append(('POST', self.path, body))
        assert self.path == '/v1/data_sources/' + DS + '/query'
        rows = [row for row in ROWS if matches(row, body['filter'])]
        if body.get('sorts', [{}])[0].get('direction') == 'descending':
            rows.reverse()
        offset = int(body.get('start_cursor', 0))
        size = min(1, body.get('page_size', 100))
        chunk = rows[offset:offset + size]
        next_offset = offset + len(chunk)
        more = next_offset < len(rows)
        self.send({'object': 'list', 'results': [{'object': 'page', 'id': row['id']} for row in chunk],
                   'has_more': more, 'next_cursor': str(next_offset) if more else None,
                   'request_status': {'type': 'incomplete' if incomplete else 'complete'}})


with tempfile.TemporaryDirectory(prefix='ntn-grouped-probe-') as tmp:
    server = ThreadingHTTPServer(('127.0.0.1', 0), API)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        config = Path(tmp) / 'config.kdl'
        config.write_text(f'workspace "probe" {{\n token "fixture-token"\n base-url "http://127.0.0.1:{server.server_port}/v1"\n}}\n')
        env = dict(os.environ, NTN_CONFIG=str(config), NTN_DATA=str(Path(tmp) / 'data'))
        path = Path(tmp) / 'filter.json'
        path.write_text(json.dumps(FILTER))

        def run(*flags, source=DS, stdin=None):
            requests.clear()
            return subprocess.run([EXE, '-w', 'probe', 'datasource', 'query', source, *flags],
                                  input=stdin, env=env, cwd=tmp, text=True, capture_output=True, timeout=20)

        expected = {r['id'] for r in ROWS if r['Status'] == 'Proposed' and (r['A'] or r['B'])}
        for source, flags, stdin in [
            (DS, ['--filter-json', str(path), '--json'], None),
            (DS, ['--filter-json', '-', '--json'], json.dumps(FILTER)),
            (DB, ['--filter-json', str(path), '--json'], None),
        ]:
            result = run(*flags, source=source, stdin=stdin)
            assert result.returncode == 0, result.stderr
            assert {r['id'] for r in json.loads(result.stdout)} == expected, result.stdout
            bodies = [body for method, _, body in requests if method == 'POST']
            assert len(bodies) == 3 and all(b['filter'] == FILTER for b in bodies), bodies
            assert [b.get('start_cursor') for b in bodies] == [None, '1', '2'], bodies

        result = run('--filter-json', str(path), '--sort', 'created_time:desc', '--limit', '2', '--json')
        assert result.returncode == 0, result.stderr
        assert len(json.loads(result.stdout)) == 2
        bodies = [b for method, _, b in requests if method == 'POST']
        assert [b['page_size'] for b in bodies] == [2, 1], bodies
        assert all(b['sorts'] == [{'timestamp': 'created_time', 'direction': 'descending'}] for b in bodies)

        for flags in [['--where', 'A:eq:true'], ['--filter', 'P=X'], ['--filter-status', 'Proposed'],
                      ['--filter-logic', 'and'], ['--filter-logic', 'or']]:
            result = run('--filter-json', '-', *flags, stdin='')
            assert result.returncode == 1 and 'cannot be combined' in result.stderr, result.stderr
            assert not requests and not result.stdout, requests

        for raw in ['{', 'null', '{}', '{"and":[]}', '{"filter":{}}',
                    '{"property":"P","checkbox":{"equals":"true"}}',
                    '{"property":"P","rollup":{"any":{"unsupported":{}}}}',
                    json.dumps({'and': [{'or': [{'and': [FILTER['and'][0]]}]}]})]:
            result = run('--filter-json', '-', stdin=raw)
            assert result.returncode == 1 and '$' in result.stderr, result.stderr
            assert not requests and not result.stdout, requests
        result = run('--filter-json', str(Path(tmp) / 'absent.json'))
        assert result.returncode == 1 and 'Cannot read' in result.stderr and not requests

        result = run('--filter-status', 'Proposed', '--where', 'A:eq:true', '--filter-logic', 'or', '--json')
        assert result.returncode == 0, result.stderr
        old_expected = {r['id'] for r in ROWS if r['Status'] == 'Proposed' or r['A']}
        assert {r['id'] for r in json.loads(result.stdout)} == old_expected
        assert all('or' in b['filter'] for m, _, b in requests if m == 'POST')

        incomplete = True
        for f in [FILTER, {'or': FILTER['and'][1]['or']}]:
            result = run('--filter-json', '-', '--sort', 'created_time:asc', '--json', stdin=json.dumps(f))
            assert result.returncode == 1 and 'incomplete' in result.stderr, result.stderr
            assert not result.stdout
        result = run('--filter-json', '-', '--limit', '1', '--json', stdin=json.dumps(FILTER))
        assert result.returncode == 0 and len(json.loads(result.stdout)) == 1, result.stderr
        print('Grouped-filter CLI: truth table, stdin/file, database resolution, pagination, sort/limit, legacy OR, zero-network rejection, and incompleteness passed.')
    finally:
        server.shutdown()
        server.server_close()
