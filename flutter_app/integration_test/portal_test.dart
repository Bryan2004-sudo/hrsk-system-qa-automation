import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:hrsk_mobile/main.dart';
import 'package:hrsk_mobile/login_screen.dart';
import 'package:hrsk_mobile/student_dashboard.dart';
import 'package:hrsk_mobile/parent_dashboard.dart';
import 'package:hrsk_mobile/teacher_dashboard.dart';
import 'package:hrsk_mobile/super_admin_dashboard.dart';
import 'package:hrsk_mobile/qa_http.dart' as api;
Future<void> until(WidgetTester t, Finder f) async {for(var i=0;i<120;i++){await t.pump(const Duration(milliseconds:250)); if(f.evaluate().isNotEmpty)return;} fail('Timed out: $f');}
Future<void> login(WidgetTester t,String portal,String email,{String password='QA-only-password-123'}) async {
 await t.pumpWidget(MaterialApp(home:LoginScreen(portalType:portal)));await t.pumpAndSettle();
 await t.enterText(find.byType(TextField).at(0),email);await t.enterText(find.byType(TextField).at(1),password);
 await t.ensureVisible(find.text('LOGIN'));await t.tap(find.text('LOGIN'));
}
void main(){IntegrationTestWidgetsFlutterBinding.ensureInitialized();
 setUp((){api.token=null;}); tearDown(() async {await api.logout();});
 testWidgets('Student signs in and sees correct grade assignment',(t) async {
  await t.pumpWidget(const MyApp());await t.pumpAndSettle();await t.tap(find.text('Active Student'));await t.pumpAndSettle();
  await t.enterText(find.byType(TextField).at(0),'s1@example.test');await t.enterText(find.byType(TextField).at(1),'QA-only-password-123');await t.ensureVisible(find.text('LOGIN'));await t.tap(find.text('LOGIN'));
  await until(t,find.byType(StudentDashboard)); await t.pumpAndSettle();
  if(find.text('Assignments').evaluate().isEmpty){await t.tap(find.byTooltip('Open navigation menu'));await t.pumpAndSettle();}
  await t.tap(find.text('Assignments').first); await until(t,find.text('QA Grade 1 Assignment'));expect(find.text('QA Grade 10 Assignment'),findsNothing);
  final previous=api.token!;
  if(find.text('Logout').evaluate().isEmpty){await t.tap(find.byTooltip('Open navigation menu'));await t.pumpAndSettle();}
  await t.tap(find.text('Logout')); await until(t,find.byType(LoginScreen));expect(api.token,isNull);
  final denied=await api.get(Uri.parse('${api.baseUrl}/get_assignments.php?email=s1@example.test'),headers:{'Authorization':'Bearer $previous'});
  expect(denied.statusCode,401);
 });
 testWidgets('Parent sees linked child and correct subject',(t) async {
  await login(t,'Parent','parent1@example.test');await until(t,find.byType(ParentDashboard));expect(api.token,isNotNull);
  await t.pumpAndSettle();
  if(find.text('Progress Monitoring').evaluate().isEmpty){await t.tap(find.byTooltip('Open navigation menu'));await t.pumpAndSettle();}
  await t.tap(find.text('Progress Monitoring').first);await until(t,find.text('Student: QA Student One'));expect(find.text('QA Math 1'),findsOneWidget);expect(find.text('QA Math 10'),findsNothing);
 });
 testWidgets('Teacher login opens teacher dashboard',(t) async {await login(t,'Admin','approved@example.test');await until(t,find.byType(TeacherDashboard));expect(api.token,isNotNull);});
 testWidgets('Approved administrator opens superadmin dashboard',(t) async {await login(t,'Admin','admin@example.test');await until(t,find.byType(SuperAdminDashboard));expect(api.token,isNotNull);});
 testWidgets('Pending account rejected',(t) async {await login(t,'Admin','pending@example.test');await until(t,find.text('Account not approved'));expect(api.token,isNull);});
 testWidgets('Wrong portal rejects student identity',(t) async {await login(t,'Parent','s1@example.test');await until(t,find.text('Invalid account for this portal.'));expect(api.token,isNull);});
}
