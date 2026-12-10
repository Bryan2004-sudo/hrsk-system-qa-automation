import base64
import pytest
from .helpers import *

@case('ASN-01','get_assignments.php; subjects.grade_level','Student assignment feed contains only exact grade-level assignments')
@pytest.mark.legacy
@pytest.mark.parametrize('email,expected',[(STUDENT,{201}),('s10@example.test',{210}),('absent@example.test',set()),('',set())],ids=['grade-one','grade-ten','unknown','empty'])
def test_asn_01_student_filter(call,email,expected):
    rows=payload(call('get_assignments.php',as_user=email if email in (STUDENT,'s10@example.test') else ADMIN,params={'email':email}))
    assert isinstance(rows,list)
    assert {int(r['id']) for r in rows} == expected

@case('ASN-02','get_teacher_assignments.php','Teacher assignment lookup matches requested email and resolves subject name')
@pytest.mark.legacy
@pytest.mark.parametrize('email,expected',[(TEACHER,{201:'QA Math 1'}),('teacher10@example.test',{210:'QA Math 10'}),('absent@example.test',{}),('',{})],ids=['lower','upper','unknown','empty'])
def test_asn_02_teacher_filter(call,email,expected):
    rows=payload(call('get_teacher_assignments.php',as_user=email if email in (TEACHER,'teacher10@example.test') else ADMIN,params={'email':email}))
    assert isinstance(rows,list)
    assert {int(r['id']):r['subject_name'] for r in rows} == expected

@case('ASN-03','add_assignment.php; assignments.sy_id NOT NULL','A valid assignment is created with a valid school year and subject')
@pytest.mark.legacy
def test_asn_03_create(call,sql):
    success(call('add_assignment.php','POST',as_user=TEACHER,data={'teacher_email':TEACHER,'subject_name':SUBJECT,'title':'QA New Assignment','description':'QA description','sy_id':'101'}))
    assert sql("SELECT COUNT(*) FROM assignments WHERE title='QA New Assignment' AND subject_id=101 AND sy_id=101;") == '1'

@case('ASN-04','add_assignment.php','Missing required assignment fields or unknown subject are rejected without insertion')
@pytest.mark.legacy
@pytest.mark.parametrize('field',['teacher_email','subject_name','title','unknown-subject'])
def test_asn_04_invalid(call,sql,field):
    data={'teacher_email':TEACHER,'subject_name':SUBJECT,'title':'QA New Assignment','description':'QA description','sy_id':'101'}
    if field=='unknown-subject': data['subject_name']='QA No Such Subject'
    else: data.pop(field)
    rejected(call('add_assignment.php','POST',as_user=TEACHER,data=data))
    assert sql('SELECT COUNT(*) FROM assignments;') == '2'

@case('ASN-05','update_assignment.php','Existing assignment edit is persisted and returned by lookup')
@pytest.mark.legacy
def test_asn_05_update(call,sql):
    success(call('update_assignment.php','POST',as_user=TEACHER,data={'assignment_id':201,'title':'QA Revised','description':'QA Revised body'}))
    assert sql('SELECT CONCAT(title,\':\',description) FROM assignments WHERE id=201;') == 'QA Revised:QA Revised body'
    rows=payload(call('get_teacher_assignments.php',as_user=TEACHER,params={'email':TEACHER}))
    assert any(int(r['id'])==201 and r['title']=='QA Revised' for r in rows)

@case('ASN-06','update_assignment.php','Missing ID, title or nonexistent assignment is rejected')
@pytest.mark.legacy
@pytest.mark.parametrize('data',[{'title':'QA Revised'},{'assignment_id':201},{'assignment_id':999999,'title':'QA Revised'}],ids=['missing-id','missing-title','unknown-id'])
def test_asn_06_invalid_update(call,sql,data):
    rejected(call('update_assignment.php','POST',as_user=TEACHER,data=data))
    assert sql('SELECT title FROM assignments WHERE id=201;') == 'QA Grade 1 Assignment'

@case('ASN-07','delete_assignment.php','Deleting existing assignment removes it and repeat deletion reports not found')
@pytest.mark.legacy
def test_asn_07_delete(call,sql):
    success(call('delete_assignment.php','POST',as_user=TEACHER,data={'assignment_id':201}))
    assert sql('SELECT COUNT(*) FROM assignments WHERE id=201;') == '0'
    rejected(call('delete_assignment.php','POST',as_user=TEACHER,data={'assignment_id':201}))

@case('ASN-08','delete_assignment.php','Missing assignment ID is rejected without mutation')
@pytest.mark.legacy
def test_asn_08_missing_delete(call,sql):
    rejected(call('delete_assignment.php','POST',as_user=TEACHER,data={}))
    assert sql('SELECT COUNT(*) FROM assignments;') == '2'

@case('ANN-01','manage_announcements.php','Announcement add, list and delete round trip preserves title/content and removes record')
@pytest.mark.legacy
def test_ann_01_crud(call,sql):
    success(call('manage_announcements.php','POST',as_user=ADMIN,data={'action':'add','title':'QA New Announcement','content':'QA New Content'}))
    rows=payload(call('manage_announcements.php',as_user=ADMIN,params={'action':'get'}))
    match=[r for r in rows if r['title']=='QA New Announcement']
    assert len(match)==1 and match[0]['content']=='QA New Content' and match[0]['target_portal']=='All'
    success(call('manage_announcements.php','POST',as_user=ADMIN,data={'action':'delete','id':match[0]['id']}))
    assert sql("SELECT COUNT(*) FROM announcements WHERE title='QA New Announcement';") == '0'

@case('ANN-02','Proposed content validation; manage_announcements.php','Empty title or content must be rejected')
@pytest.mark.policy
@pytest.mark.legacy
@pytest.mark.parametrize('title,content',[('','QA content'),('QA title','')],ids=['empty-title','empty-content'])
def test_ann_02_invalid(call,sql,title,content):
    response=call('manage_announcements.php','POST',as_user=ADMIN,data={'action':'add','title':title,'content':content})
    assert sql('SELECT COUNT(*) FROM announcements;') == '1', 'Empty announcement persisted'
    rejected(response)

@case('SLD-01','manage_slideshow.php','Slideshow list returns relative paths; delete removes selected row')
@pytest.mark.legacy
def test_sld_01_list_delete(call,sql):
    rows=payload(call('manage_slideshow.php',as_user=ADMIN,params={'action':'get'}))
    assert any(int(r['id'])==401 and r['image_url']=='uploads/qa-placeholder.png' for r in rows)
    success(call('manage_slideshow.php','POST',as_user=ADMIN,data={'action':'delete','id':401}))
    assert sql('SELECT COUNT(*) FROM slideshow WHERE id=401;') == '0'

@case('SLD-02','upload_slideshow.php','Valid PNG upload is recorded and retrievable from the local API')
@pytest.mark.legacy
def test_sld_02_upload(call,upload):
    # Valid 1x1 PNG; generated QA fixture, not a real school image.
    image=base64.b64decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGNgYGAAAAAEAAH2FzhVAAAAAElFTkSuQmCC')
    path=success(upload('qa.png',image,'image/png'))['url']
    assert path.startswith('uploads/') and path.endswith('.png')
    assert any(r['image_url']==path for r in payload(call('manage_slideshow.php',as_user=ADMIN,params={'action':'get'})))
    response=call(path)
    assert response.status_code==200 and response.content==image

@case('SLD-03','Proposed image-only validation; upload_slideshow.php','Harmless text file is rejected without creating a slideshow row')
@pytest.mark.security
@pytest.mark.legacy
def test_sld_03_non_image(upload,sql):
    response=upload('qa.txt',b'QA harmless text fixture','text/plain')
    assert sql('SELECT COUNT(*) FROM slideshow;') == '1', 'Non-image registered as slide'
    rejected(response)

@case('SLD-04','Proposed input validation; upload_slideshow.php','Missing image returns explicit error instead of empty success response')
@pytest.mark.policy
@pytest.mark.legacy
def test_sld_04_missing(call,sql):
    response=call('upload_slideshow.php','POST',as_user=ADMIN,data={})
    assert sql('SELECT COUNT(*) FROM slideshow;') == '1'
    rejected(response)
