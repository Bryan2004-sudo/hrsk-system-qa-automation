<?php
require __DIR__.'/db.php'; get_only(); $u=actor(); if(!admin($u)) require_teacher($u); $email=text_input($_GET,'email',255,false); own_email($u,$email); if($email==='') reply([]);
if(admin($u)) reply(query('SELECT a.*,s.subject_name FROM assignments a JOIN subjects s ON s.id=a.subject_id WHERE a.teacher_email=? ORDER BY a.id DESC',[$email])->fetchAll());
[$lo,$hi]=teacher_range($u);
reply(query('SELECT a.*,s.subject_name FROM assignments a JOIN subjects s ON s.id=a.subject_id WHERE a.teacher_email=? AND s.grade_level BETWEEN ? AND ? AND EXISTS(SELECT 1 FROM teacher_subjects t WHERE t.teacher_email=a.teacher_email AND t.subject_id=a.subject_id AND t.sy_id=a.sy_id) ORDER BY a.id DESC',[$u['email'],$lo,$hi])->fetchAll());
