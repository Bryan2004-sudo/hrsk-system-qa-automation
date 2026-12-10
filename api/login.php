<?php
require __DIR__.'/db.php'; post_only(); limit_attempt('password');
$email=email_input($_POST); $password=$_POST['password']??'';
if(!is_string($password)||$password===''||strlen($password)>72||str_contains($password,"\0")) fail('Invalid credentials',401);
$user=one('SELECT * FROM users WHERE email=?',[$email]);
// Verify a dummy hash for unknown accounts; plaintext legacy values never authenticate.
$hash=$user['password']??'$2y$12$ct8pdBjiago3kfrNsWbPf.Le7eBLvDyyrOP5g.YG4CMwcz/sv7K4u';
if(!password_verify($password,$hash)||!$user) fail('Invalid credentials',401);
issue_session($user);
