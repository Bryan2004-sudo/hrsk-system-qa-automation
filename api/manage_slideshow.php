<?php
require __DIR__.'/db.php'; $u=actor(); $action=text_input($_POST+$_GET,'action',20,false)?:'get';
if($action==='get'){get_only();reply(query('SELECT * FROM slideshow ORDER BY id DESC')->fetchAll());}
post_only(); require_admin($u); if($action!=='delete')fail('Invalid action');$id=id_input($_POST,'id');$slide=one('SELECT image_url FROM slideshow WHERE id=?',[$id]);if(!$slide)fail('Slide not found');query('DELETE FROM slideshow WHERE id=?',[$id]);if(preg_match('#^uploads/\d+_[a-f0-9]{8}\.(png|jpg|webp)$#D',$slide['image_url'])){@unlink(__DIR__.'/'.$slide['image_url']);}ok();
