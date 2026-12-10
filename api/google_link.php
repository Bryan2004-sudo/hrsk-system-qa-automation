<?php
require __DIR__.'/db.php'; require __DIR__.'/google_common.php'; post_only(); $u=actor(); google_client_id(); limit_attempt('google-link');
$password=$_POST['password']??''; if(!is_string($password)||strlen($password)>72||str_contains($password,"\0")||!password_verify($password,$u['password'])) fail('Password confirmation required',401);
$c=verified_google(); if(!same($u['email'],$c['email'])) fail('Google email does not match account',403);
try { $s=query('UPDATE users SET google_sub=? WHERE id=? AND isApproved=1 AND (google_sub IS NULL OR google_sub=?)',[$c['sub'],$u['id'],$c['sub']]); } catch(PDOException $e){if($e->getCode()==='23000') fail('Google identity already linked',409);throw $e;}
$current=one('SELECT google_sub FROM users WHERE id=? AND isApproved=1',[$u['id']]); if(!$current||$current['google_sub']!==$c['sub']) fail('Account already linked or unavailable',409); ok();
