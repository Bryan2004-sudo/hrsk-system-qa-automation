import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hrsk_mobile/main.dart';
void main(){
 testWidgets('Portal selection displays student and parent options',(tester) async {
  await tester.binding.setSurfaceSize(const Size(1280,900));
  addTearDown(()=>tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(const MyApp()); await tester.pumpAndSettle();
  expect(find.text('Active Student'),findsOneWidget); expect(find.text('Parent Portal'),findsOneWidget);
 });
 testWidgets('Empty login shows both field errors',(tester) async {
  await tester.binding.setSurfaceSize(const Size(1280,900)); addTearDown(()=>tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(const MyApp()); await tester.pumpAndSettle();
  await tester.tap(find.text('Active Student')); await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('LOGIN')); await tester.tap(find.text('LOGIN')); await tester.pumpAndSettle();
  expect(find.text('Enter your email'),findsOneWidget); expect(find.text('Enter your password'),findsOneWidget);
 });
}
