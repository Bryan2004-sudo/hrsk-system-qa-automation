<?php
require __DIR__.'/db.php'; require __DIR__.'/google_common.php'; post_only(); google_client_id(); limit_attempt('google-login');
$c=verified_google(); $u=one('SELECT * FROM users WHERE google_sub=?',[$c['sub']]);
if(!$u||!same($u['email'],$c['email'])) fail('Google account not linked',403);
issue_session($u);
