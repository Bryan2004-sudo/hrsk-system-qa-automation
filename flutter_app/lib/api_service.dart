import 'dart:convert';
import 'qa_http.dart' as http;
class ApiConfig {static String get baseUrl => http.baseUrl;}
class ApiService {
  static Future<dynamic> get(String endpoint) async => jsonDecode((await http.get(Uri.parse('${ApiConfig.baseUrl}/$endpoint'))).body);
  static Future<dynamic> post(String endpoint, Map<String,dynamic> body) async => jsonDecode((await http.post(Uri.parse('${ApiConfig.baseUrl}/$endpoint'),body:body)).body);
}
