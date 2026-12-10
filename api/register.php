<?php
require __DIR__.'/db.php'; post_only(); limit_attempt('register');
$name=text_input($_POST,'name'); $email=email_input($_POST); $password=password_input($_POST); $role=text_input($_POST,'role',50);
$ranges=['Teacher (1-6)'=>'1-6','Teacher (7-10)'=>'7-10']; if(!isset($ranges[$role])) fail('Unsupported role');
try { query('INSERT INTO users(name,email,password,role,assigned_grades,isApproved) VALUES(?,?,?,?,?,0)',[$name,$email,hash_password($password),$role,$ranges[$role]]); } catch(PDOException $e){ if($e->getCode()==='23000') fail('Email already registered',409); throw $e; }
ok(['message'=>'Account created. Pending approval.']);
