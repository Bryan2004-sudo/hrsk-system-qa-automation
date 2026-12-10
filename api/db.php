<?php
// Isolated QA API bootstrap; never expose PHP errors or database details.
header('Content-Type: application/json; charset=UTF-8');
header('Cache-Control: no-store');
$origin = $_SERVER['HTTP_ORIGIN'] ?? '';
$allowed = array_filter(array_map('trim', explode(',', getenv('HRSK_ALLOWED_ORIGINS') ?: '')));
if ($origin !== '' && in_array($origin, $allowed, true)) {
    header('Access-Control-Allow-Origin: ' . $origin);
    header('Vary: Origin');
}
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization');
if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') { http_response_code(204); exit; }
function reply($data, int $code=200): never { http_response_code($code); echo json_encode($data, JSON_INVALID_UTF8_SUBSTITUTE); exit; }
function fail(string $message, int $code=400): never { reply(['status'=>'error','message'=>$message], $code); }
function ok(array $data=[]): never { reply(['status'=>'success'] + $data); }
set_exception_handler(function(Throwable $e) { error_log('HRSK internal error: ' . get_class($e)); fail('Server error',500); });
$qa_id=$_SERVER['HTTP_X_QA_REQUEST_ID']??'';
$qa_t0=hrtime(true); $qa_db_connect=0; $qa_query_ns=0; $qa_queries=0;
if(preg_match('/^[a-f0-9]{32}$/D',$qa_id)) register_shutdown_function(function() use ($qa_id,$qa_t0,&$qa_db_connect,&$qa_query_ns,&$qa_queries){error_log(sprintf('hrsk_pdo id=%s php_ms=%.3f connect_ms=%.3f query_ms=%.3f query_count=%d',$qa_id,(hrtime(true)-$qa_t0)/1e6,$qa_db_connect/1e6,$qa_query_ns/1e6,$qa_queries));});
$qa_connect_start=hrtime(true);
try {
    $conn = new PDO('mysql:host='.getenv('HRSK_DB_HOST').';dbname='.getenv('HRSK_DB_NAME').';charset=utf8mb4',getenv('HRSK_DB_USER'),getenv('HRSK_DB_PASSWORD'),[PDO::ATTR_ERRMODE=>PDO::ERRMODE_EXCEPTION,PDO::ATTR_DEFAULT_FETCH_MODE=>PDO::FETCH_ASSOC,PDO::ATTR_EMULATE_PREPARES=>false]);
} catch (PDOException $e) { $qa_db_connect=hrtime(true)-$qa_connect_start; fail('Database unavailable',503); } finally { $qa_db_connect=hrtime(true)-$qa_connect_start; }
function query(string $sql,array $params=[]): PDOStatement { global $conn,$qa_query_ns,$qa_queries; $start=hrtime(true); try { $s=$conn->prepare($sql); $s->execute($params); return $s; } finally { $qa_query_ns+=hrtime(true)-$start; $qa_queries++; } }
function one(string $sql,array $params=[]): array|false { return query($sql,$params)->fetch(); }
function text_input(array $src,string $key,int $max=255,bool $required=true): string { $v=$src[$key]??''; if(!is_string($v) && !is_int($v)) fail('Invalid '.$key); $v=trim((string)$v); if(($required && $v==='') || strlen($v)>$max) fail('Invalid '.$key); return $v; }
function email_input(array $src,string $key='email',int $max=255): string { $v=strtolower(text_input($src,$key,$max)); if(!filter_var($v,FILTER_VALIDATE_EMAIL)) fail('Invalid email'); return $v; }
function password_input(array $src,string $key='password'): string { $v=$src[$key]??''; if(!is_string($v)||strlen($v)<12||strlen($v)>72||str_contains($v,"\0")) fail('Password must be 12–72 bytes'); return $v; }
function hash_password(string $v): string { return password_hash($v,PASSWORD_BCRYPT,['cost'=>12]); }
function id_input(array $src,string $key): int { $v=filter_var($src[$key]??null,FILTER_VALIDATE_INT,['options'=>['min_range'=>1]]); if($v===false) fail('Invalid '.$key); return $v; }
function post_only(): void { if($_SERVER['REQUEST_METHOD']!=='POST') fail('Method not allowed',405); }
function get_only(): void { if($_SERVER['REQUEST_METHOD']!=='GET') fail('Method not allowed',405); }
function bearer_hash(): string { $header=$_SERVER['HTTP_AUTHORIZATION']??''; if(!preg_match('/^Bearer ([a-f0-9]{64})$/D',$header,$m)) fail('Authentication required',401); return hash('sha256',$m[1]); }
function actor(): array { $u=one('SELECT u.* FROM auth_sessions s JOIN users u ON u.id=s.user_id WHERE s.token_hash=? AND s.expires_at>UTC_TIMESTAMP() AND u.isApproved=1',[bearer_hash()]); if(!$u) fail('Authentication required',401); return $u; }
function admin(array $u): bool { return in_array($u['role'],['Admin','SuperAdmin'],true); }
function teacher(array $u): bool { return in_array($u['role'],['Teacher (1-6)','Teacher (7-10)'],true); }
function require_admin(array $u): void { if(!admin($u)) fail('Forbidden',403); }
function require_teacher(array $u): void { if(!teacher($u)) fail('Forbidden',403); }
function same(string $a,string $b): bool { return strcasecmp($a,$b)===0; }
function own_email(array $u,string $email): void { if(!admin($u)&&!same($u['email'],$email)) fail('Forbidden',403); }
function teacher_range(array $u): array { return $u['role']==='Teacher (1-6)'?[1,6]:[7,10]; }
function subject_allowed(array $u,array $subject,?int $sy=null): bool { if(!teacher($u)) return false; [$lo,$hi]=teacher_range($u); if((int)$subject['grade_level']<$lo||(int)$subject['grade_level']>$hi) return false; $sql='SELECT 1 FROM teacher_subjects WHERE teacher_email=? AND subject_id=?'; $p=[$u['email'],$subject['id']]; if($sy!==null){$sql.=' AND sy_id=?';$p[]=$sy;} return (bool)one($sql,$p); }
function subject_by_name(string $name): array { $rows=query('SELECT id,subject_name,grade_level FROM subjects WHERE subject_name=? LIMIT 2',[$name])->fetchAll(); if(count($rows)!==1) fail('Unknown or ambiguous subject'); return $rows[0]; }
function issue_session(array $u): never { if((int)$u['isApproved']!==1) fail('Account not approved',403); $token=bin2hex(random_bytes(32)); query('DELETE FROM auth_sessions WHERE expires_at<=UTC_TIMESTAMP()'); query('INSERT INTO auth_sessions(token_hash,user_id,expires_at) VALUES(?,?,DATE_ADD(UTC_TIMESTAMP(), INTERVAL 1 HOUR))',[hash('sha256',$token),$u['id']]); $subjects=teacher($u)?query('SELECT DISTINCT s.subject_name FROM subjects s JOIN teacher_subjects t ON t.subject_id=s.id WHERE t.teacher_email=? ORDER BY s.subject_name',[$u['email']])->fetchAll(PDO::FETCH_COLUMN):[]; ok(['access_token'=>$token,'token_type'=>'Bearer','expires_in'=>3600,'user'=>['name'=>$u['name'],'email'=>$u['email'],'role'=>$u['role'],'assigned_grades'=>$u['assigned_grades']??'N/A','subjects'=>$subjects,'grade_level'=>$u['grade_level']??'','isApproved'=>1]]); }
function limit_attempt(string $kind): void { $key=hash('sha256',$kind.'|'.($_SERVER['REMOTE_ADDR']??'unknown')); $bucket=intdiv(time(),300); query('INSERT INTO auth_attempts(bucket_key,time_bucket,attempts) VALUES(?,?,1) ON DUPLICATE KEY UPDATE attempts=attempts+1',[$key,$bucket]); $n=one('SELECT attempts FROM auth_attempts WHERE bucket_key=? AND time_bucket=?',[$key,$bucket]); if((int)$n['attempts']>30){header('Retry-After: 300');fail('Too many requests',429);} query('DELETE FROM auth_attempts WHERE time_bucket<?',[$bucket-12]); }
