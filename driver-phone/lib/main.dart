import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const apiBaseUrl = String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:5000');

class Api {
  static Future<Map<String, dynamic>> request(String method, String path, {Map<String, dynamic>? body, String? token}) async {
    final headers = {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'};
    final uri = Uri.parse('$apiBaseUrl$path');
    final response = method == 'GET'
        ? await http.get(uri, headers: headers)
        : await http.post(uri, headers: headers, body: jsonEncode(body ?? {}));
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) throw Exception(data['message'] ?? 'Request failed');
    return data;
  }
}

void main() => runApp(const DriverApp());

class DriverApp extends StatelessWidget {
  const DriverApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'DiDa Driver',
        theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
        home: const DriverHome(),
      );
}

class DriverHome extends StatefulWidget {
  const DriverHome({super.key});
  @override
  State<DriverHome> createState() => _DriverHomeState();
}

class _DriverHomeState extends State<DriverHome> {
  String? token;
  Map<String, dynamic>? user;
  bool loading = true;
  @override
  void initState() { super.initState(); _restore(); }
  Future<void> _restore() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() { token = prefs.getString('token'); user = prefs.getString('user') == null ? null : jsonDecode(prefs.getString('user')!); loading = false; });
  }
  Future<void> _login(String email, String password) async {
    final result = await Api.request('POST', '/api/driver/login', body: {'email': email, 'password': password});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', result['data']['token']);
    await prefs.setString('user', jsonEncode(result['data']['user']));
    setState(() { token = result['data']['token']; user = result['data']['user']; });
  }
  Future<void> _logout() async { final prefs = await SharedPreferences.getInstance(); await prefs.clear(); setState(() { token = null; user = null; }); }
  @override
  Widget build(BuildContext context) {
    if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    return token == null ? LoginPage(onLogin: _login) : Dashboard(token: token!, user: user!, onLogout: _logout);
  }
}

class LoginPage extends StatefulWidget {
  final Future<void> Function(String, String) onLogin;
  const LoginPage({super.key, required this.onLogin});
  @override State<LoginPage> createState() => _LoginPageState();
}
class _LoginPageState extends State<LoginPage> {
  final email = TextEditingController(text: 'john.driver@dida.com');
  final password = TextEditingController(text: 'password123');
  bool busy = false;
  Future<void> submit() async { setState(() => busy = true); try { await widget.onLogin(email.text.trim(), password.text); } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); } finally { if (mounted) setState(() => busy = false); } }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Driver sign in')), body: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')), TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Password')), const SizedBox(height: 24), FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Signing in...' : 'Sign in'))])));
}

class Dashboard extends StatefulWidget {
  final String token; final Map<String, dynamic> user; final VoidCallback onLogout;
  const Dashboard({super.key, required this.token, required this.user, required this.onLogout});
  @override State<Dashboard> createState() => _DashboardState();
}
class _DashboardState extends State<Dashboard> {
  Map<String, dynamic>? assignment; Map<String, dynamic>? summary; bool online = false; bool busy = false;
  final card = TextEditingController();
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async { try { final a = await Api.request('GET', '/api/driver/assigned-route', token: widget.token); final s = await Api.request('GET', '/api/driver/trip-summary', token: widget.token); setState(() { assignment = a['data']; summary = s['data']; }); } catch (e) { _message(e); } }
  Future<void> _status() async { setState(() => busy = true); try { await Api.request('POST', online ? '/api/driver/go-offline' : '/api/driver/go-online', token: widget.token); setState(() => online = !online); } catch (e) { _message(e); } finally { setState(() => busy = false); } }
  Future<void> _verify() async { final bus = assignment?['assignedBusId']; final route = bus?['assignedRouteId']; if (route == null) { _message('No route is assigned to this driver'); return; } try { final result = await Api.request('POST', '/api/driver/verify-card', token: widget.token, body: {'cardUID': card.text.trim(), 'routeId': route['_id'] ?? route}); _message(result['valid'] == true ? 'Fare accepted. Remaining balance: ${result['remainingBalance']}' : result['reason'] ?? 'Card rejected'); if (result['valid'] == true) _load(); } catch (e) { _message(e); } }
  void _message(Object e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  @override Widget build(BuildContext context) { final bus = assignment?['assignedBusId']; final route = bus?['assignedRouteId']; return Scaffold(appBar: AppBar(title: const Text('Driver dashboard'), actions: [IconButton(onPressed: widget.onLogout, icon: const Icon(Icons.logout))]), body: RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(16), children: [Text('Welcome, ${widget.user['fullName']}', style: Theme.of(context).textTheme.headlineSmall), const SizedBox(height: 16), Card(child: ListTile(leading: Icon(online ? Icons.wifi : Icons.wifi_off), title: Text(online ? 'Online' : 'Offline'), trailing: Switch(value: online, onChanged: busy ? null : (_) => _status()))), Card(child: ListTile(title: Text(route?['routeName'] ?? 'No assigned route'), subtitle: Text(bus?['plateNumber'] ?? 'No assigned bus'), leading: const Icon(Icons.directions_bus))), Row(children: [Expanded(child: Card(child: ListTile(title: Text('${summary?['totalTrips'] ?? 0}'), subtitle: const Text('Trips')))), Expanded(child: Card(child: ListTile(title: Text('\$${summary?['totalRevenue'] ?? 0}'), subtitle: const Text('Revenue'))))]), const SizedBox(height: 12), TextField(controller: card, decoration: const InputDecoration(labelText: 'NFC card UID', hintText: '04:A3:B2:C1:D0:E5:F6', border: OutlineInputBorder())), const SizedBox(height: 12), FilledButton.icon(onPressed: _verify, icon: const Icon(Icons.nfc), label: const Text('Verify card'))]))); }
}
