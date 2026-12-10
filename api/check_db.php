<?php
require __DIR__.'/db.php'; get_only(); require_admin(actor()); $out=[];foreach(['subjects','assignments','school_years','students','student_grades'] as $t)$out[$t]=query('DESCRIBE '.$t)->fetchAll();reply($out);
