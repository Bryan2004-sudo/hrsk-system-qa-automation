-- ONLY for the disposable hrsk_final_db database. No production records.
START TRANSACTION;
DELETE FROM auth_sessions;
DELETE FROM auth_attempts;
DELETE FROM google_challenges;
DELETE FROM grades;
DELETE FROM teacher_subjects;
DELETE FROM student_grades;
DELETE FROM assignments;
DELETE FROM students;
DELETE FROM subjects;
DELETE FROM school_years;
DELETE FROM announcements;
DELETE FROM slideshow;
DELETE FROM users;
INSERT INTO users (email,name,password,role,grade_level,assigned_grades,isApproved) VALUES
('approved@example.test','QA Approved Teacher','$2y$12$ct8pdBjiago3kfrNsWbPf.Le7eBLvDyyrOP5g.YG4CMwcz/sv7K4u','Teacher (1-6)',NULL,'1-6',1),
('pending@example.test','QA Pending Teacher','$2y$12$ct8pdBjiago3kfrNsWbPf.Le7eBLvDyyrOP5g.YG4CMwcz/sv7K4u','Teacher (1-6)',NULL,'1-6',0),
('teacher10@example.test','QA Upper Teacher','$2y$12$ct8pdBjiago3kfrNsWbPf.Le7eBLvDyyrOP5g.YG4CMwcz/sv7K4u','Teacher (7-10)',NULL,'7-10',1),
('s1@example.test','QA Student One','$2y$12$ct8pdBjiago3kfrNsWbPf.Le7eBLvDyyrOP5g.YG4CMwcz/sv7K4u','Student/Parent','1',NULL,1),
('s10@example.test','QA Student Ten','$2y$12$ct8pdBjiago3kfrNsWbPf.Le7eBLvDyyrOP5g.YG4CMwcz/sv7K4u','Student/Parent','10',NULL,1),
('parent1@example.test','QA Parent One','$2y$12$ct8pdBjiago3kfrNsWbPf.Le7eBLvDyyrOP5g.YG4CMwcz/sv7K4u','Parent',NULL,NULL,1),
('admin@example.test','QA Administrator','$2y$12$ct8pdBjiago3kfrNsWbPf.Le7eBLvDyyrOP5g.YG4CMwcz/sv7K4u','SuperAdmin',NULL,NULL,1),
('parent10@example.test','QA Parent Ten','$2y$12$ct8pdBjiago3kfrNsWbPf.Le7eBLvDyyrOP5g.YG4CMwcz/sv7K4u','Parent',NULL,NULL,1);
INSERT INTO school_years (id,year_label) VALUES (101,'QA-2026');
INSERT INTO subjects (id,subject_name,grade_level) VALUES (101,'QA Math 1',1),(102,'QA Science 1',1),(110,'QA Math 10',10);
INSERT INTO students (id,student_no,name,grade_level,gender,email,password,parent_email) VALUES
(101,'QA-S1','QA Student One',1,'Male','s1@example.test',NULL,'parent1@example.test'),
(110,'QA-S10','QA Student Ten',10,'Female','s10@example.test',NULL,'parent10@example.test');
INSERT INTO teacher_subjects (teacher_email,subject_id,sy_id) VALUES ('approved@example.test',101,101),('teacher10@example.test',110,101);
INSERT INTO student_grades (student_email,subject_id,q1,q2,q3,q4) VALUES ('s1@example.test',101,80,90,85,95),('s10@example.test',110,70,80,90,100);
INSERT INTO assignments (id,subject_id,teacher_email,sy_id,title,description) VALUES
(201,101,'approved@example.test',101,'QA Grade 1 Assignment','QA description'),(210,110,'teacher10@example.test',101,'QA Grade 10 Assignment','QA description');
INSERT INTO announcements (id,title,content,target_portal) VALUES (301,'QA Announcement','QA Content','All');
INSERT INTO slideshow (id,image_url,caption,is_active) VALUES (401,'uploads/qa-placeholder.png','QA slide',1);
COMMIT;
