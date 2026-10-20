#!/usr/bin/env python3
"""Exercise the built ntn against a local Notion HTTP fixture; no credentials required."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

EXE = str(Path(sys.argv[1]).resolve())
UID = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
OTHER = '11111111-2222-3333-4444-555555555555'
PAGE = '22222222-2222-3333-4444-555555555555'
DS = '33333333-2222-3333-4444-555555555555'
REF = {'object': 'user', 'id': UID}
BASE = {'created_time': '2026-10-12T00:00:00.000Z',
        'last_edited_time': '2026-10-12T00:00:00.000Z',
        'created_by': REF, 'last_edited_by': REF, 'url': 'https://notion.so/' + PAGE}
SCHEMA = {name: {'id': name, 'name': name, 'type': 'people', 'people': {}}
          for name in ['Stakeholders', 'Reviewers']}
SCHEMA['Files'] = {'id': 'files', 'name': 'Files', 'type': 'files', 'files': {}}
SCHEMA['Related'] = {'id': 'rel', 'name': 'Related', 'type': 'relation',
                     'relation': {'data_source_id': DS, 'type': 'single_property', 'single_property': {}}}
PERSON = {'object': 'user', 'id': UID, 'type': 'person', 'person': {'email': 'alice@example.com'}}
state = {}


def reset(**overrides):
    state.clear()
    state.update(users=[], writes=[], reject=None, ambiguous=False, directory_error=None)
    state.update(overrides)


class API(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, data, status=200):
        body = json.dumps(data).encode()
        self.send_response(status)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(body)))
        self.send_header('set-cookie', 'COOKIE-SECRET')
        self.send_header('x-probe', 'HEADER-MARKER')
        self.end_headers()
        self.wfile.write(body)

    def reject(self):
        self.send({'object': 'error', 'status': 400, 'code': 'validation_error',
                   'message': 'fixture rejected\r\nrequest', 'request_id': 'probe-request'}, 400)

    def page(self):
        self.send(dict(BASE, object='page', id=PAGE, parent={'type': 'data_source_id', 'data_source_id': DS},
                       properties={}, in_trash=False))

    def do_GET(self):
        parsed = urlparse(self.path)
        path = parsed.path
        if state['reject'] == 'retrieve':
            return self.reject()
        if path == '/v1/users':
            query = parse_qs(parsed.query)
            assert query['page_size'] == ['100']
            cursor = query.get('start_cursor', [None])[0]
            state['users'].append(cursor)
            if state['directory_error']:
                code = state['directory_error']
                status = 403 if code == 'restricted_resource' else 401
                return self.send({'object': 'error', 'status': status, 'code': code,
                                  'message': 'Personal access tokens cannot list users.'}, status)
            people = [] if cursor is None else [PERSON]
            if state['ambiguous'] and cursor:
                people.append(dict(PERSON, id=OTHER))
            self.send({'object': 'list', 'results': people, 'has_more': cursor is None,
                       'next_cursor': 'second' if cursor is None else None})
        elif path == '/v1/data_sources/' + DS:
            self.send(dict(BASE, object='data_source', id=DS, title=[], description=[],
                           parent={'type': 'database_id', 'database_id': DS}, properties=SCHEMA))
        elif path == '/v1/pages/' + PAGE + '/markdown':
            self.send({'object': 'page', 'id': PAGE, 'markdown': 'Original', 'truncated': False,
                       'unknown_block_ids': []})
        elif path == '/v1/pages/' + PAGE:
            self.page()
        else:
            raise AssertionError(path)

    def write(self):
        body = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
        state['writes'].append((self.command, self.path, body))
        if state['reject'] == 'update':
            return self.reject()
        self.page()

    do_POST = write
    do_PATCH = write


def run(*args):
    result = subprocess.run([EXE, '-w', 'probe', *args], env=env, cwd=tmp,
                            text=True, capture_output=True, timeout=20)
    return result


def command(kind, value, *extra):
    args = ['page', 'set', PAGE] if kind == 'set' else ['page', 'create', '--data-source', DS, '--title', 'Probe']
    return run(*args, '--prop', 'Stakeholders=' + value, *extra)


def success(result):
    assert result.returncode == 0, result.stderr


with tempfile.TemporaryDirectory(prefix='ntn-people-probe-') as tmp:
    server = ThreadingHTTPServer(('127.0.0.1', 0), API)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        config = Path(tmp) / 'config.kdl'
        config.write_text(f'workspace "probe" {{\n token "fixture-token"\n base-url "http://127.0.0.1:{server.server_port}/v1"\n}}\n')
        env = dict(os.environ, NTN_CONFIG=str(config), NTN_DATA=str(Path(tmp) / 'data'))
        attachment = Path(tmp) / 'probe.pdf'
        attachment.write_bytes(b'%PDF-1.4 fixture attachment')
        count = 0
        for kind in ['create', 'set']:
            for value, expected, directory in [
                (' ALICE@EXAMPLE.COM , ' + OTHER, [UID, OTHER], [None, 'second']),
                ('AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE', [UID], []),
                ('AAAAAAAABBBBCCCCDDDDEEEEEEEEEEEE', [UID], []),
                ('', [], []), ('  ', [], []),
            ]:
                reset()
                success(command(kind, value))
                assert state['users'] == directory, state
                people = state['writes'][0][2]['properties']['Stakeholders']['people']
                assert [p['id'] for p in people] == expected, people
                assert len(state['writes']) == 1
                count += 1
            for value, expected in [(UID, [UID]), ('', [])]:
                reset(directory_error='restricted_resource')
                success(command(kind, value))
                assert state['users'] == []
                assert [p['id'] for p in state['writes'][0][2]['properties']['Stakeholders']['people']] == expected
                count += 1
            for code in ['restricted_resource', 'unauthorized']:
                reset(directory_error=code)
                result = command(kind, 'alice@example.com', '--file', 'Files=' + str(attachment))
                assert result.returncode == 1, result
                assert state['users'] == [None], state
                assert state['writes'] == [], state  # No page write or upload.
                if code == 'restricted_resource':
                    assert 'Stakeholders' in result.stderr and 'alice@example.com' in result.stderr
                    assert 'cannot access the users directory' in result.stderr
                    assert 'known user UUID' in result.stderr
                    assert 'user list' not in result.stderr
                else:
                    assert 'unauthorized' in result.stderr
                count += 1
            reset()
            success(command(kind, 'alice@example.com', '--prop', 'Reviewers=ALICE@example.com'))
            assert state['users'] == [None, 'second']
            assert state['writes'][0][2]['properties']['Reviewers']['people'][0]['id'] == UID
            count += 1
            for value, ambiguous in [('missing@example.invalid', False), ('alice@example.com', True),
                                     ('not-a-uuid', False), ('alice@example.com,', False)]:
                reset(ambiguous=ambiguous)
                result = command(kind, value, '--file', 'Files=' + str(attachment))
                assert result.returncode == 1, result
                assert result.stdout == ''
                assert len(result.stderr.splitlines()) == 1, result.stderr
                assert 'Stakeholders' in result.stderr and value.strip(',') in result.stderr, result.stderr
                assert state['writes'] == [], state
                count += 1
        reset()
        success(run('page', 'set', PAGE, '--prop', 'Related+=' + OTHER))
        assert state['users'] == []
        assert state['writes'][0][2]['properties']['Related']['relation'] == [{'id': OTHER}]
        count += 1
        for rejection in ['retrieve', 'update']:
            reset(reject=rejection)
            result = run('page', 'get', PAGE, '--json') if rejection == 'retrieve' else command('set', UID)
            assert result.returncode == 1
            assert result.stdout == ''
            assert result.stderr == 'Error: ntn: validation_error: fixture rejected  request (request id: probe-request)\n', result.stderr
            for marker in ['set-cookie', 'COOKIE-SECRET', 'HEADER-MARKER', 'Uncaught exception', 'HasCallStack']:
                assert marker not in result.stderr
            count += 1
        reset()
        usage = run('page', 'edit', PAGE, '--replace', 'Original')
        assert usage.returncode == 2, usage
        assert state['writes'] == []
        count += 1
        reset(reject='update')
        mismatch = run('page', 'edit', PAGE, '--replace', 'Original', '--with', 'Changed')
        assert mismatch.returncode == 3, mismatch
        assert mismatch.stderr.count('validation_error') == 1, mismatch.stderr
        count += 1
        print(f'All {count} CLI fixture scenarios passed (no credentials).')
    finally:
        server.shutdown()
        server.server_close()
        thread.join()
