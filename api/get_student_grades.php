<?php
require __DIR__.'/db.php'; get_only(); $u=actor(); $email=email_input($_GET,'student_email'); $subject=subject_by_name(text_input($_GET,'subject_name',100)); $s=one('SELECT grade_level,parent_email FROM students WHERE email=?',[$email]);
if(!$s||(int)$s['grade_level']!==(int)$subject['grade_level']) fail('Unknown student or subject');
$allowed=admin($u)||($u['role']==='Student/Parent'&&same($u['email'],$email))||($u['role']==='Parent'&&same($u['email'],$s['parent_email']))||subject_allowed($u,$subject);
if(!$allowed) fail('Forbidden',403);
$grades=one('SELECT * FROM student_grades WHERE student_email=? AND subject_id=?',[$email,$subject['id']]); ok(['data'=>$grades?:['q1'=>0,'q2'=>0,'q3'=>0,'q4'=>0]]);
