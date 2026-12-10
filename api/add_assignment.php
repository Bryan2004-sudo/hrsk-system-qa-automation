<?php
require __DIR__.'/db.php'; post_only(); $u=actor(); require_teacher($u);
$email=email_input($_POST,'teacher_email'); own_email($u,$email); $subject=subject_by_name(text_input($_POST,'subject_name',100)); $title=text_input($_POST,'title'); $desc=text_input($_POST,'description',100000,false); $sy=id_input($_POST,'sy_id');
if(!subject_allowed($u,$subject,$sy)) fail('Forbidden subject or school year',403);
query('INSERT INTO assignments(subject_id,teacher_email,sy_id,title,description) VALUES(?,?,?,?,?)',[$subject['id'],$u['email'],$sy,$title,$desc]); ok();
