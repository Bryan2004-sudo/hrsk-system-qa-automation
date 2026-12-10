<?php
require __DIR__.'/db.php'; require __DIR__.'/google_common.php'; post_only(); google_client_id(); limit_attempt('google-challenge');
$nonce=bin2hex(random_bytes(32)); query('DELETE FROM google_challenges WHERE expires_at<=UTC_TIMESTAMP()'); query('INSERT INTO google_challenges(nonce_hash,expires_at) VALUES(?,DATE_ADD(UTC_TIMESTAMP(),INTERVAL 5 MINUTE))',[hash('sha256',$nonce)]); ok(['nonce'=>$nonce]);
