<?php
require __DIR__.'/db.php'; get_only(); $u=actor(); if(!admin($u)) require_teacher($u);
$r=text_input($_GET,'range',12,false); if($r==='') $r='1-10'; if(!preg_match('/^(\d+)-(\d+)$/D',$r,$m)||$m[1]<1||$m[2]>10||$m[1]>$m[2]) fail('Invalid grade range'); $lo=(int)$m[1];$hi=(int)$m[2];
if(!admin($u)){[$a,$b]=teacher_range($u);$lo=max($lo,$a);$hi=min($hi,$b);}
reply(query('SELECT name,email,grade_level,student_no FROM students WHERE grade_level BETWEEN ? AND ? ORDER BY grade_level,name',[$lo,$hi])->fetchAll());
