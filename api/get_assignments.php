<?php
require __DIR__.'/db.php'; get_only(); $u=actor(); if(!admin($u)&&$u['role']!=='Student/Parent') fail('Forbidden',403);
$email=text_input($_GET,'email',255,false); own_email($u,$email); if($email==='') reply([]);
$s=one('SELECT grade_level FROM students WHERE email=?',[$email]); if(!$s) reply([]);
reply(query('SELECT a.id,a.title,a.description,a.subject_id,a.teacher_email,a.created_at,s.subject_name,u.name AS teacher_name FROM assignments a JOIN subjects s ON s.id=a.subject_id LEFT JOIN users u ON u.email=a.teacher_email WHERE s.grade_level=? ORDER BY a.created_at DESC',[$s['grade_level']])->fetchAll());
