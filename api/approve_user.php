<?php
require __DIR__.'/db.php'; post_only(); require_admin(actor()); $id=id_input($_POST,'id');
if(query("UPDATE users SET isApproved=1 WHERE id=? AND isApproved=0 AND role IN ('Teacher (1-6)','Teacher (7-10)','Student/Parent','Parent')",[$id])->rowCount()!==1) fail('No pending eligible account'); ok();
