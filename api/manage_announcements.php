<?php
require __DIR__.'/db.php'; $u=actor(); $action=text_input($_POST+$_GET,'action',20,false)?:'get';
if($action==='get'){get_only();reply(query('SELECT * FROM announcements ORDER BY created_at DESC')->fetchAll());}
post_only(); require_admin($u);
if($action==='add'){query("INSERT INTO announcements(title,content,target_portal,author_name) VALUES(?,?,'All',?)",[text_input($_POST,'title'),text_input($_POST,'content',60000),$u['name']]);ok();}
if($action==='delete'){if(query('DELETE FROM announcements WHERE id=?',[id_input($_POST,'id')])->rowCount()!==1)fail('Announcement not found');ok();}fail('Invalid action');
