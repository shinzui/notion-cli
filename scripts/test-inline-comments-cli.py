#!/usr/bin/env python3
"""Exercise recursive comment listing against HTTP fixtures, without live writes.

Usage: python3 scripts/test-inline-comments-cli.py PATH_TO_NTN
"""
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
PAGE, TOP, TOGGLE, NESTED, EMPTY, CHILD_PAGE = [f'{n:08d}-1111-2222-3333-444444444444' for n in range(1, 7)]
TIME = '2026-11-02T00:00:00.000Z'
USER = {'object': 'user', 'id': PAGE}
requests = []
mode = 'normal'


def comment(target, thread, text):
    kind = 'page_id' if target == PAGE else 'block_id'
    return {'object': 'comment', 'id': target, 'parent': {'type': kind, kind: target},
            'discussion_id': thread, 'created_time': TIME, 'last_edited_time': TIME,
            'created_by': USER, 'display_name': {'type': 'user', 'resolved_name': 'Fixture Author'},
            'rich_text': [{'type': 'text', 'text': {'content': text}, 'plain_text': text,
                           'annotations': {'bold': False, 'italic': False, 'strikethrough': False,
                                           'underline': False, 'code': False, 'color': 'default'}, 'href': None}]}


def block(bid, parent, kind='paragraph', children=False):
    return {'object': 'block', 'id': bid, 'parent': {'type': 'block_id', 'block_id': parent},
            'created_time': TIME, 'last_edited_time': TIME, 'created_by': USER, 'last_edited_by': USER,
            'has_children': children, 'type': kind,
            kind: {'title': 'Linked child'} if kind == 'child_page' else {'rich_text': [], 'color': 'default'}}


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

    def listing(self, items, cursor=None):
        self.send({'object': 'list', 'results': items, 'has_more': cursor is not None, 'next_cursor': cursor})

    def do_GET(self):
        url = urlparse(self.path)
        query = parse_qs(url.query)
        requests.append((url.path, query))
        assert self.headers['Authorization'] == 'Bearer fixture-token'
        if url.path == '/v1/comments':
            target = query['block_id'][0]
            assert query['page_size'] == ['100']
            if mode == 'empty':
                self.listing([])
            elif target == PAGE:
                if 'start_cursor' not in query:
                    self.listing([comment(PAGE, PAGE, 'page first')], 'page-comments-next')
                else:
                    assert query['start_cursor'] == ['page-comments-next']
                    self.listing([comment(PAGE, PAGE, 'page reply')])
            elif target == TOP:
                if 'start_cursor' not in query:
                    self.listing([comment(TOP, TOP, 'inline first'), comment(TOP, EMPTY, 'other thread')], 'block-comments-next')
                else:
                    assert query['start_cursor'] == ['block-comments-next']
                    self.listing([comment(TOP, TOP, 'inline reply')])
            elif target == NESTED:
                self.listing([comment(NESTED, NESTED, 'nested comment')])
            else:
                assert target in (TOGGLE, EMPTY, CHILD_PAGE), target
                self.listing([])
        elif url.path == f'/v1/blocks/{PAGE}/children':
            assert query['page_size'] == ['100']
            if 'start_cursor' not in query:
                self.listing([block(TOP, PAGE), block(TOGGLE, PAGE, 'toggle', True)], 'children-next')
            else:
                assert query['start_cursor'] == ['children-next']
                self.listing([block(EMPTY, PAGE), block(CHILD_PAGE, PAGE, 'child_page', True)])
        elif url.path == f'/v1/blocks/{TOGGLE}/children':
            if mode == 'error':
                self.send({'object': 'error', 'status': 403, 'code': 'restricted_resource', 'message': 'Fixture denied'}, 403)
            else:
                self.listing([block(NESTED, TOGGLE)])
        else:
            self.send({'object': 'error', 'status': 404, 'code': 'object_not_found', 'message': url.path}, 404)


with tempfile.TemporaryDirectory(prefix='ntn-inline-comments-') as tmp:
    server = ThreadingHTTPServer(('127.0.0.1', 0), API)
    worker = threading.Thread(target=server.serve_forever, daemon=True)
    worker.start()
    try:
        config = Path(tmp) / 'config.kdl'
        config.write_text(f'workspace "probe" {{\n token "fixture-token"\n base-url "http://127.0.0.1:{server.server_port}/v1"\n}}\n')
        env = dict(os.environ, NTN_CONFIG=str(config), NTN_DATA=str(Path(tmp) / 'data'))

        def run(*flags):
            requests.clear()
            return subprocess.run([EXE, '-w', 'probe', 'comment', 'list', PAGE, *flags],
                                  env=env, cwd=tmp, text=True, capture_output=True, timeout=30)

        def success(*flags):
            result = run(*flags)
            assert result.returncode == 0, result.stderr
            return result.stdout

        comments = json.loads(success('--json'))['comments']
        assert [c['text'] for c in comments] == ['page first', 'page reply', 'inline first', 'other thread', 'inline reply', 'nested comment']
        assert [c['parent'] for c in comments] == [comment(target, target, '')['parent'] for target in (PAGE, PAGE, TOP, TOP, TOP, NESTED)]
        assert [c['discussion_id'] for c in comments] == [PAGE, PAGE, TOP, EMPTY, TOP, NESTED]
        targets = [q['block_id'][0] for path, q in requests if path == '/v1/comments']
        assert targets == [PAGE, PAGE, TOP, TOP, TOGGLE, NESTED, EMPTY, CHILD_PAGE], targets
        assert not any('/users' in path for path, _ in requests)
        text = success()
        for target, kind, thread in [(PAGE, 'Page', PAGE), (TOP, 'Block', TOP), (TOP, 'Block', EMPTY), (NESTED, 'Block', NESTED)]:
            assert text.count(f'{kind} {target} — discussion {thread}') == 1, text
        assert text.index('inline first') < text.index('inline reply') < text.index('other thread'), text
        for item in comments:
            assert text.count(item['text']) == 1, text
        isolated = json.loads(success('--block', NESTED, '--json'))['comments']
        assert [c['text'] for c in isolated] == ['nested comment']
        assert requests == [('/v1/comments', {'block_id': [NESTED], 'page_size': ['100']})], requests
        assert 'nested comment' in success('--block', NESTED)
        assert len(requests) == 1
        mode = 'empty'
        assert success().strip() == 'No comments found.'
        assert json.loads(success('--json')) == {'comments': []}
        mode = 'error'
        for flags in [(), ('--json',)]:
            result = run(*flags)
            assert result.returncode != 0 and result.stdout == '', result
            assert 'restricted_resource' in result.stderr, result.stderr
        print('All 8 inline-comment CLI scenarios passed (pagination, grouping, JSON, block isolation, empty results, failures).')
    finally:
        server.shutdown()
        server.server_close()
        worker.join()
