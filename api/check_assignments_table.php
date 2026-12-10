<?php
require __DIR__.'/db.php'; get_only(); require_admin(actor()); reply(query('DESCRIBE assignments')->fetchAll());
