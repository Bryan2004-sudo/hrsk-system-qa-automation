<?php
require __DIR__.'/db.php'; post_only(); actor(); query('DELETE FROM auth_sessions WHERE token_hash=?',[bearer_hash()]); ok();
