"""Test isolation: fixed localhost target and separate disposable Compose project."""
from pathlib import Path
import subprocess
import re
import json
import pytest
import requests

ROOT = Path(__file__).resolve().parents[1]
BASE = 'http://127.0.0.1:8085/hrsk_api/'
PROJECT = 'hrsk-qa-final'
COMPOSE = ['docker', 'compose', '-f', str(ROOT / 'compose.yaml'), '-p', PROJECT]
SEED = (ROOT / 'tests' / 'seed.sql').read_text(encoding='utf-8')


def run(args, data=None):
    result = subprocess.run(args, input=data, text=True, encoding='utf-8', capture_output=True, cwd=ROOT, timeout=60)
    if result.returncode:
        pytest.fail(f'QA container command failed ({result.returncode}): {result.stderr[-1500:]}', pytrace=False)
    return result.stdout.strip()


def db(sql):
    return run(COMPOSE + ['exec', '-T', 'db', 'sh', '-c',
        'MYSQL_PWD="$MARIADB_PASSWORD" mariadb --user="$MARIADB_USER" --database="$MARIADB_DATABASE" --batch --raw --skip-column-names'], sql)


def pytest_addoption(parser):
    parser.addoption('--run-final', action='store_true', help='Allow synthetic fixture resets in the disposable Final QA database')
    parser.addoption('--allow-outage', action='store_true', help='Explicitly allow a controlled stop/start of the Final QA DB')


def pytest_collection_modifyitems(config, items):
    if not config.getoption('--allow-outage'):
        for item in items:
            if item.get_closest_marker('outage'):
                item.add_marker(pytest.mark.skip(reason='Controlled outage requires --allow-outage'))


@pytest.fixture(scope='session')
def http(request):
    if not request.config.getoption('--run-final'):
        pytest.exit('Explicit --run-final is required; this suite resets its disposable database.')
    with requests.Session() as session:
        session.trust_env = False
        config = json.loads(run(COMPOSE + ['config', '--format', 'json']))
        services = config['services']
        assert config['name'] == PROJECT
        assert services['db']['environment']['MARIADB_DATABASE'] == 'hrsk_final_db'
        assert services['api']['environment']['HRSK_DB_NAME'] == 'hrsk_final_db'
        assert any(str(p.get('published')) == '8085' and p.get('host_ip') == '127.0.0.1' for p in services['api']['ports'])
        assert config['volumes']['qa_data']['name'] == PROJECT + '_qa_data'
        assert not config['volumes']['qa_data'].get('external', False)
        assert services['api']['environment']['HRSK_DB_HOST'] == 'db'
        assert run(COMPOSE + ['port', 'api', '80']) == '127.0.0.1:8085'
        assert db('SELECT DATABASE();') == 'hrsk_final_db'
        response = session.get(BASE + 'test.php', timeout=10)
        assert response.status_code == 200 and 'APACHE IS READING THIS FOLDER' in response.text
        yield session


@pytest.fixture(autouse=True)
def isolate(http):
    # Reset only this dedicated test database; never point it at real data.
    http.cookies.clear()
    db(SEED)
    try:
        yield
    finally:
        http.cookies.clear()
        db(SEED)


@pytest.fixture
def sql(http):
    return db


@pytest.fixture
def call(http):
    # Explicit per-request roles; never implicitly authorize negative tests.
    tokens = {}
    def send(endpoint, method='GET', *, as_user=None, **kwargs):
        headers = dict(kwargs.pop('headers', {}))
        if as_user is not None:
            if as_user not in tokens:
                r = http.post(BASE+'login.php', data={'email':as_user,'password':'QA-only-password-123'}, timeout=15)
                assert r.status_code == 200, f'Fixture login failed for {as_user}: {r.status_code}'
                body=r.json()
                assert body.get('status')=='success' and body.get('access_token'), 'Fixture login did not issue a token'
                tokens[as_user]=body['access_token']
            headers['Authorization']='Bearer '+tokens[as_user]
        return http.request(method, BASE + endpoint, timeout=15, allow_redirects=False, headers=headers, **kwargs)
    return send


@pytest.fixture
def upload(call):
    files = []
    def send(filename, content, mime):
        r = call('upload_slideshow.php', 'POST', as_user='admin@example.test', files={'image': (filename, content, mime)})
        try:
            path = r.json().get('url', '')
        except (ValueError, AttributeError):
            path = ''
        if re.fullmatch(r'uploads/\d+_[0-9a-f]{8}\.(png|jpg|webp)', path):
            files.append(path)
        return r
    yield send
    for path in files:
        run(COMPOSE + ['exec', '-T', 'api', 'rm', '-f', '/var/www/html/hrsk_api/' + path])
