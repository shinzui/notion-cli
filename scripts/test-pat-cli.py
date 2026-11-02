#!/usr/bin/env python3
"""Verify PAT reads, owner output, and comment preference wiring without live credentials.

Usage: python3 scripts/test-pat-cli.py PATH_TO_NTN
"""
import json
import os
import re
from pathlib import Path
import sqlite3
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse

EXE = str(Path(sys.argv[1]).resolve())
PAGE = 'aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee'
BOT = '11111111-2222-3333-4444-555555555555'
OWNER = '22222222-2222-3333-4444-555555555555'
THREAD = '33333333-2222-3333-4444-555555555555'
REF = {'object': 'user', 'id': BOT}
DISPLAY = {'type': 'user', 'resolved_name': 'Resolved Author'}
COMMENT = {'object': 'comment', 'id': PAGE, 'parent': {'type': 'page_id', 'page_id': PAGE},
           'discussion_id': THREAD, 'created_time': '2026-10-20T00:00:00.000Z',
           'last_edited_time': '2026-10-20T00:00:00.000Z', 'created_by': REF, 'rich_text': []}
requests = []
labels = True
directory_code = 'restricted_resource'


class API(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, body, status=200):
        data = json.dumps(body).encode()
        self.send_response(status)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def do_GET(self):
        assert self.headers["Authorization"] == "Bearer fixture-token"
        path = urlparse(self.path).path
        requests.append(('GET', path, None))
        if path == '/v1/users/me':
            self.send({'object': 'user', 'id': BOT, 'name': 'Token Bot', 'type': 'bot',
                       'bot': {'workspace_name': 'Fixture', 'owner': {'type': 'user', 'user': {'id': OWNER}}}})
        elif path == '/v1/users':
            status = 403 if directory_code == 'restricted_resource' else 401
            self.send({'object': 'error', 'status': status, 'code': directory_code,
                       'message': 'Directory unavailable'}, status)
        elif path == '/v1/pages/' + PAGE:
            self.send({'object': 'page', 'id': PAGE, 'parent': {'type': 'page_id', 'page_id': PAGE},
                       'created_time': COMMENT['created_time'], 'last_edited_time': COMMENT['last_edited_time'],
                       'created_by': REF, 'last_edited_by': REF, 'url': 'https://notion.test/' + PAGE,
                       'properties': {'Owners': {'id': 'owners', 'type': 'people', 'people': [REF, REF]}},
                       'in_trash': False})
        elif path == '/v1/blocks/' + PAGE + '/children':
            self.send({'object': 'list', 'results': [], 'has_more': False, 'next_cursor': None})
        elif path == '/v1/comments':
            comment = dict(COMMENT, display_name=DISPLAY) if labels else COMMENT
            self.send({'object': 'list', 'results': [comment, comment], 'has_more': False, 'next_cursor': None})
        else:
            self.send({'object': 'error', 'status': 404, 'code': 'object_not_found', 'message': path}, 404)

    def do_POST(self):
        assert self.headers["Authorization"] == "Bearer fixture-token"
        body = json.loads(self.rfile.read(int(self.headers['Content-Length'])))
        requests.append(('POST', self.path, body))
        assert self.path == '/v1/comments', self.path
        self.send(dict(COMMENT, display_name=DISPLAY))


with tempfile.TemporaryDirectory(prefix='ntn-pat-probe-') as tmp:
    server = ThreadingHTTPServer(('127.0.0.1', 0), API)
    worker = threading.Thread(target=server.serve_forever, daemon=True)
    worker.start()
    try:
        config = Path(tmp) / 'config.kdl'
        data_dir = Path(tmp) / 'data'
        env = dict(os.environ, NTN_CONFIG=str(config), NTN_DATA=str(data_dir), NOTION_TOKEN='env-must-not-win')

        def preference(mode):
            field = f'comment-display-as "{mode}"\n' if mode else ''
            config.write_text(f'workspace "probe" {{\n token "fixture-token"\n base-url "http://127.0.0.1:{server.server_port}/v1"\n {field}}}\n')

        def run(*args, stdin=None):
            requests.clear()
            result = subprocess.run([EXE, '-w', 'probe', *args], cwd=tmp, env=env,
                                    input=stdin, text=True, capture_output=True, timeout=20)
            return result

        def success(result):
            assert result.returncode == 0, result.stderr
            return re.sub(r"\x1b\[[0-9;]*m", "", result.stdout)

        def directory_calls():
            return sum(path == '/v1/users' for _, path, _ in requests)

        preference(None)
        identity = json.loads(success(run('user', 'me', '--json')))
        assert identity == {'id': BOT, 'name': 'Token Bot', 'type': 'bot', 'workspace_name': 'Fixture',
                            'owner': {'type': 'user', 'user': {'id': OWNER}}}
        assert directory_calls() == 0
        assert f'Owner user ID: {OWNER}' in success(run('user', 'me'))
        assert directory_calls() == 0
        count = 2
        for configured, flag, expected in [(None, None, None), ('user', None, 'user'),
                                           ('integration', None, 'integration'),
                                           ('user', 'integration', 'integration'),
                                           ('integration', 'user', 'user')]:
            preference(configured)
            shown = success(run('config', 'show'))
            assert (configured or 'Notion default (unset)') in shown
            for extra in [[], ['--markdown'], ['--discussion', THREAD], ['--block', PAGE], ['--stdin']]:
                args = ['comment', 'add', PAGE]
                args += [] if '--stdin' in extra else ['**body**']
                args += extra + ['--json']
                if flag:
                    args += ['--display-as', flag]
                result = json.loads(success(run(*args, stdin='**body**' if '--stdin' in extra else None)))
                assert result['created_by'] == BOT and result['display_name'] == DISPLAY
                assert len(requests) == 1, requests
                payload = requests[0][2]
                assert payload.get('display_name') == ({'type': expected} if expected else None), payload
                if expected is None:
                    assert 'display_name' not in payload
                if '--discussion' in extra:
                    assert payload['discussion_id'] == THREAD and 'parent' not in payload
                if '--block' in extra:
                    assert payload['parent'] == {'block_id': PAGE, 'type': 'block_id'}, payload
                count += 1
        labels = True
        assert 'Resolved Author' in success(run('comment', 'list', PAGE))
        assert directory_calls() == 0
        labels = False
        assert BOT in success(run('comment', 'list', PAGE))
        assert directory_calls() == 1  # Two authors, one rejected request.
        assert BOT in success(run('page', 'props', PAGE))
        assert directory_calls() == 1
        directory_code = 'unauthorized'
        rejected = run('comment', 'list', PAGE)
        assert rejected.returncode == 1 and 'unauthorized' in rejected.stderr
        directory_code = 'restricted_resource'
        with sqlite3.connect(data_dir / 'users.db') as conn:
            conn.execute('INSERT INTO user_names (user_id, workspace, name) VALUES (?, ?, ?)', (BOT, 'probe', 'Cached Author'))
        assert 'Cached Author' in success(run('comment', 'list', PAGE))
        assert directory_calls() == 0
        with sqlite3.connect(data_dir / 'users.db') as conn:
            assert conn.execute('SELECT name FROM user_names WHERE workspace = ?', ('probe',)).fetchall() == [('Cached Author',)]
        denied = run('user', 'list', '--json')
        assert denied.returncode == 1 and 'restricted_resource' in denied.stderr and denied.stdout == ''
        count += 6
        print(f'All {count} PAT CLI scenarios passed (no live credentials or writes).')
    finally:
        server.shutdown()
        server.server_close()
        worker.join()
