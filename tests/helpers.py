import pytest

PASSWORD = 'QA-only-password-123'
ADMIN = 'admin@example.test'
TEACHER = 'approved@example.test'
STUDENT = 's1@example.test'
SUBJECT = 'QA Math 1'


def case(req, basis, expected):
    return pytest.mark.case(req, basis, expected)


def payload(response):
    assert response.status_code == 200, f'Expected HTTP 200, got {response.status_code}'
    try:
        value = response.json()
    except ValueError:
        pytest.fail('Expected valid JSON response')
    assert not (isinstance(value, dict) and value.get('message') == 'Database Connection Failed'), 'Database connection failed'
    return value


def success(response):
    data = payload(response)
    assert isinstance(data, dict) and data.get('status') == 'success', data
    return data


def rejected(response, allow_auth=False):
    allowed = (400, 409, 422) + ((401, 403) if allow_auth else ())
    if response.status_code in allowed:
        try:
            data = response.json()
        except ValueError:
            pytest.fail('Expected JSON error body')
    else:
        data = payload(response)
    assert isinstance(data, dict) and data.get('status') == 'error', data
    assert data.get('message') != 'Database Connection Failed', 'Database connection failed'


def denied(response):
    assert response.status_code in (401, 403), f'Expected explicit HTTP 401/403; got {response.status_code}'
    data=response.json()
    assert data.get('status') == 'error' and set(data) == {'status','message'}, 'Denied response leaked unexpected fields'


def grade_data(**overrides):
    return dict(student_email=STUDENT, subject_name=SUBJECT, q1=80, q2=90, q3=85, q4=95) | overrides


def registration(**overrides):
    return dict(name='QA New Teacher', email='new@example.test', password=PASSWORD, role='Teacher (1-6)') | overrides


def enlistment(**overrides):
    return dict(student_no='QA-NEW', name='QA New Student', grade_level='1', gender='Male', email='newstudent@example.test', password=PASSWORD, parent_email='newparent@example.test', parent_name='QA New Parent', parent_password='QA-distinct-parent-password-123') | overrides
