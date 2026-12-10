<?php
require __DIR__.'/db.php'; get_only(); require_admin(actor()); reply(query('SELECT id,name,email,role,grade_level,assigned_grades,isApproved FROM users WHERE isApproved=0 ORDER BY id')->fetchAll());
