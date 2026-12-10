<?php
require __DIR__.'/db.php'; post_only(); $u=actor(); require_teacher($u); $id=id_input($_POST,'assignment_id');
$a=one('SELECT a.teacher_email,a.sy_id,s.id,s.grade_level FROM assignments a JOIN subjects s ON s.id=a.subject_id WHERE a.id=?',[$id]); if(!$a) fail('Assignment not found'); if(!same($a['teacher_email'],$u['email'])||!subject_allowed($u,$a,(int)$a['sy_id'])) fail('Forbidden',403);
query('DELETE FROM assignments WHERE id=? AND teacher_email=?',[$id,$u['email']]); ok();
