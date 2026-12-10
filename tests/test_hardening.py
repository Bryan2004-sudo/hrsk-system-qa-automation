"""Headers must apply to public, unauthorized, preflight, and missing routes."""
import pytest
from .helpers import case

@case('HARD-01','Apache hardening; BUG-019–023','Security headers and minimal server disclosure on multiple response classes')
@pytest.mark.parametrize('endpoint,method,status', [('test.php','GET',200),('get_admin_stats.php','GET',401),('get_admin_stats.php','OPTIONS',204),('qa_missing_route.php','GET',404)],ids=['public','unauthorized','preflight','not-found'])
def test_global_security_headers(call,endpoint,method,status):
    r=call(endpoint,method)
    assert r.status_code==status
    assert r.headers.get('X-Content-Type-Options','').lower()=='nosniff'
    assert r.headers.get('X-Frame-Options','').upper()=='DENY'
    policy=r.headers.get('Content-Security-Policy','')
    assert "default-src 'none'" in policy and "frame-ancestors 'none'" in policy
    assert 'X-Powered-By' not in r.headers
    assert r.headers.get('Server','') in ('','Apache')

@case('HARD-02','Dockerfile; BUG-018','Runtime is PHP 8.4.28 or later in 8.4 and version disclosure is disabled')
def test_runtime_version():
    from .conftest import run,COMPOSE
    version=run(COMPOSE+['exec','-T','api','php','-r','echo PHP_VERSION;'])
    assert version.startswith('8.4.') and int(version.split('.')[2])>=28
    assert run(COMPOSE+['exec','-T','api','php','-r','echo (int) ini_get("expose_php");'])=='0'
