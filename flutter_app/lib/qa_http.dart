import 'package:http/http.dart' as raw;
export 'package:http/http.dart' show MultipartRequest, MultipartFile;
const baseUrl = String.fromEnvironment('HRSK_API_BASE', defaultValue:'http://127.0.0.1:8085/hrsk_api');
String? token;
Map<String,String> authHeaders() => token == null ? {} : {'Authorization':'Bearer $token'};
Map<String,String> headersFor(Uri uri, Map<String,String>? headers) {
  final base=Uri.parse(baseUrl);
  if (uri.origin!=base.origin || !uri.path.startsWith('${base.path}/')) throw ArgumentError('Unexpected API origin');
  return {...?headers,...authHeaders()};
}
Future<raw.Response> get(Uri uri,{Map<String,String>? headers}) => raw.get(uri,headers:headersFor(uri,headers)).timeout(const Duration(seconds:15));
Future<raw.Response> post(Uri uri,{Map<String,String>? headers,Object? body}) => raw.post(uri,headers:headersFor(uri,headers),body:body).timeout(const Duration(seconds:15));
Future<void> logout() async {try {if(token!=null) await post(Uri.parse('$baseUrl/logout.php'));} catch (_) { /* Local session still cleared when server unavailable. */ } finally {token=null;}}
