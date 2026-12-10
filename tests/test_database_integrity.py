import pytest
from .helpers import case

@case('DB-01','Original SQL unique indexes; information_schema.STATISTICS','Declared uniqueness constraints exist with exact ordered columns')
@pytest.mark.parametrize('table,columns',[('users','email'),('students','student_no'),('students','email'),('student_grades','student_email,subject_id'),('school_years','year_label')],ids=['user-email','student-number','student-email','grade-pair','year-label'])
def test_db_01_unique_index(sql,table,columns):
    rows=sql(f"SELECT GROUP_CONCAT(COLUMN_NAME ORDER BY SEQ_IN_INDEX) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='{table}' AND NON_UNIQUE=0 GROUP BY INDEX_NAME;")
    assert columns in rows.splitlines()

@case('DB-02','Original SQL foreign keys; information_schema.KEY_COLUMN_USAGE','Declared foreign keys reference expected parent table and column')
@pytest.mark.parametrize('table,column,parent',[('grades','student_id','students'),('teacher_subjects','subject_id','subjects'),('teacher_subjects','sy_id','school_years')],ids=['grade-student','teacher-subject','teacher-year'])
def test_db_02_foreign_key(sql,table,column,parent):
    assert sql(f"SELECT COUNT(*) FROM information_schema.KEY_COLUMN_USAGE WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='{table}' AND COLUMN_NAME='{column}' AND REFERENCED_TABLE_NAME='{parent}' AND REFERENCED_COLUMN_NAME='id';") == '1'
