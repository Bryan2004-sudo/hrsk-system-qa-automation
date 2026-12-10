<?php
require __DIR__.'/db.php'; post_only(); $u=actor(); require_teacher($u); $id=id_input($_POST,'assignment_id'); $title=text_input($_POST,'title'); $desc=text_input($_POST,'description',100000,false);
$a=one('SELECT a.teacher_email,a.sy_id,s.id,s.grade_level FROM assignments a JOIN subjects s ON s.id=a.subject_id WHERE a.id=?',[$id]); if(!$a) fail('Assignment not found'); if(!same($a['teacher_email'],$u['email'])||!subject_allowed($u,$a,(int)$a['sy_id'])) fail('Forbidden',403);
query('UPDATE assignments SET title=?,description=? WHERE id=? AND teacher_email=?',[$title,$desc,$id,$u['email']]); ok();
