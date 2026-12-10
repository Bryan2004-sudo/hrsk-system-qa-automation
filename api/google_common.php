<?php
function google_client_id(): string { $id=getenv('HRSK_GOOGLE_CLIENT_ID')?:''; if($id==='') fail('Google sign-in is not configured',503); return $id; }
function verified_google(): array {
    $client=google_client_id(); $token=text_input($_POST,'id_token',8192); $nonce=text_input($_POST,'nonce',64);
    if(!preg_match('/^[a-f0-9]{64}$/D',$nonce)) fail('Invalid Google challenge',401);
    if(!one('SELECT nonce_hash FROM google_challenges WHERE nonce_hash=? AND expires_at>UTC_TIMESTAMP()',[hash('sha256',$nonce)])) fail('Invalid Google challenge',401);
    require_once '/opt/hrsk/vendor/autoload.php';
    try { $claims=(new Google\Auth\AccessToken())->verify($token,['audience'=>$client]); } catch(Throwable $e) { fail('Google token verification failed',401); }
    if(!is_array($claims)||!in_array($claims['iss']??'', ['accounts.google.com','https://accounts.google.com'],true)||($claims['aud']??null)!==$client|| (isset($claims['azp']) && $claims['azp']!==$client)||!is_numeric($claims['exp']??null)||(int)$claims['exp']<=time()||!in_array($claims['email_verified']??false,[true,'true'],true)||!is_string($claims['sub']??null)||$claims['sub']===''||strlen($claims['sub'])>255||!is_string($claims['email']??null)||!filter_var($claims['email'],FILTER_VALIDATE_EMAIL)||!is_string($claims['nonce']??null)||!hash_equals($nonce,$claims['nonce'])) fail('Invalid Google identity',401);
    if(query('DELETE FROM google_challenges WHERE nonce_hash=? AND expires_at>UTC_TIMESTAMP()',[hash('sha256',$nonce)])->rowCount()!==1) fail('Google challenge already used',401);
    return $claims;
}
