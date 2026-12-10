<?php
require __DIR__.'/db.php'; get_only(); require_admin(actor()); $s=query("SELECT COUNT(*) FROM users WHERE role='Student/Parent' AND isApproved=1")->fetchColumn();$t=query("SELECT COUNT(*) FROM users WHERE role IN ('Teacher (1-6)','Teacher (7-10)') AND isApproved=1")->fetchColumn();reply(['students'=>(int)$s,'teachers'=>(int)$t]);
