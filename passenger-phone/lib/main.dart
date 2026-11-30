import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const configuredApiUrl = String.fromEnvironment('API_URL');
String get apiBaseUrl => configuredApiUrl.isNotEmpty ? configuredApiUrl : (kIsWeb ? 'http://localhost:5000' : 'http://10.0.2.2:5000');

class Api {
  static Future<Map<String, dynamic>> request(String method, String path, {Map<String, dynamic>? body, String? token}) async {
    final headers = {'Content-Type': 'application/json', if (token != null) 'Authorization': 'Bearer $token'};
    final uri = Uri.parse('$apiBaseUrl$path');
    final response = switch (method) {
      'GET' => await http.get(uri, headers: headers),
      'DELETE' => await http.delete(uri, headers: headers),
      _ => await http.post(uri, headers: headers, body: jsonEncode(body ?? {})),
    };
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) throw Exception(data['message'] ?? 'Request failed');
    return data;
  }
}

void main() => runApp(const PassengerApp());
class PassengerApp extends StatelessWidget {
  const PassengerApp({super.key});
  @override Widget build(BuildContext context) => MaterialApp(debugShowCheckedModeBanner: false, title: 'DiDa Passenger', theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true), home: const PassengerHome());
}
class PassengerHome extends StatefulWidget { const PassengerHome({super.key}); @override State<PassengerHome> createState() => _PassengerHomeState(); }
class _PassengerHomeState extends State<PassengerHome> {
  String? token; Map<String, dynamic>? user; bool loading = true;
  @override void initState() { super.initState(); _restore(); }
  Future<void> _restore() async { final p = await SharedPreferences.getInstance(); setState(() { token = p.getString('token'); user = p.getString('user') == null ? null : jsonDecode(p.getString('user')!); loading = false; }); }
  Future<void> _auth(String path, Map<String, dynamic> body) async { final result = await Api.request('POST', path, body: body); final p = await SharedPreferences.getInstance(); await p.setString('token', result['data']['token']); await p.setString('user', jsonEncode(result['data']['user'])); setState(() { token = result['data']['token']; user = result['data']['user']; }); }
  Future<void> _logout() async { final p = await SharedPreferences.getInstance(); await p.clear(); setState(() { token = null; user = null; }); }
  @override Widget build(BuildContext context) { if (loading) return const Scaffold(body: Center(child: CircularProgressIndicator())); return token == null ? AuthPage(onAuth: _auth) : PassengerDashboard(token: token!, user: user!, onLogout: _logout); }
}
class AuthPage extends StatefulWidget { final Future<void> Function(String, Map<String, dynamic>) onAuth; const AuthPage({super.key, required this.onAuth}); @override State<AuthPage> createState() => _AuthPageState(); }
class _AuthPageState extends State<AuthPage> {
  final name = TextEditingController(); final email = TextEditingController(text: 'passenger@dida.com'); final password = TextEditingController(text: 'password123'); bool register = false; bool busy = false;
  Future<void> submit() async { setState(() => busy = true); try { await widget.onAuth(register ? '/api/passenger/register' : '/api/passenger/login', register ? {'fullName': name.text.trim(), 'email': email.text.trim(), 'password': password.text} : {'email': email.text.trim(), 'password': password.text}); } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); } finally { if (mounted) setState(() => busy = false); } }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(register ? 'Create passenger account' : 'Passenger sign in')), body: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [if (register) TextField(controller: name, decoration: const InputDecoration(labelText: 'Full name')), TextField(controller: email, decoration: const InputDecoration(labelText: 'Email')), TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Password')), const SizedBox(height: 24), FilledButton(onPressed: busy ? null : submit, child: Text(busy ? 'Please wait...' : register ? 'Register' : 'Sign in')), TextButton(onPressed: () => setState(() => register = !register), child: Text(register ? 'Already have an account? Sign in' : 'Create an account'))])));
}
class PassengerDashboard extends StatefulWidget { final String token; final Map<String, dynamic> user; final VoidCallback onLogout; const PassengerDashboard({super.key, required this.token, required this.user, required this.onLogout}); @override State<PassengerDashboard> createState() => _PassengerDashboardState(); }
class _PassengerDashboardState extends State<PassengerDashboard> {
  int tab = 0; double balance = 0; List<dynamic> cards = []; List<dynamic> trips = []; List<dynamic> transactions = []; final uid = TextEditingController(); final nickname = TextEditingController(); final amount = TextEditingController();
  @override void initState() { super.initState(); _load(); }
  Future<void> _load() async { try { final results = await Future.wait([Api.request('GET', '/api/passenger/wallet/balance', token: widget.token), Api.request('GET', '/api/passenger/cards', token: widget.token), Api.request('GET', '/api/passenger/trips/history', token: widget.token), Api.request('GET', '/api/passenger/wallet/transactions', token: widget.token)]); setState(() { balance = (results[0]['data']['balance'] as num).toDouble(); cards = results[1]['data']; trips = results[2]['data']; transactions = results[3]['data']; }); } catch (e) { _message(e); } }
  void _message(Object e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString()))); }
  Future<void> _topUp() async { final value = double.tryParse(amount.text); if (value == null || value <= 0) { _message('Enter a valid amount'); return; } try { await Api.request('POST', '/api/passenger/wallet/topup', token: widget.token, body: {'amount': value}); amount.clear(); await _load(); } catch (e) { _message(e); } }
  Future<void> _addCard() async { if (uid.text.trim().isEmpty) return; try { await Api.request('POST', '/api/passenger/cards/register', token: widget.token, body: {'cardUID': uid.text.trim(), 'nickname': nickname.text.trim()}); uid.clear(); nickname.clear(); await _load(); } catch (e) { _message(e); } }
  Future<void> _deleteCard(String id) async { try { await Api.request('DELETE', '/api/passenger/cards/$id', token: widget.token); await _load(); } catch (e) { _message(e); } }
  @override Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(['Wallet', 'Cards', 'Trips', 'Profile'][tab]), actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))]), body: RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.all(16), children: [_body()])), bottomNavigationBar: NavigationBar(selectedIndex: tab, onDestinationSelected: (value) => setState(() => tab = value), destinations: const [NavigationDestination(icon: Icon(Icons.account_balance_wallet), label: 'Wallet'), NavigationDestination(icon: Icon(Icons.credit_card), label: 'Cards'), NavigationDestination(icon: Icon(Icons.history), label: 'Trips'), NavigationDestination(icon: Icon(Icons.person), label: 'Profile')]));
  Widget _body() { if (tab == 1) return _cards(); if (tab == 2) return _trips(); if (tab == 3) return _profile(); return _wallet(); }
  Widget _wallet() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Hello, ${widget.user['fullName']}', style: Theme.of(context).textTheme.headlineSmall), const SizedBox(height: 16), Card(child: ListTile(title: const Text('Available balance'), subtitle: Text('\$${balance.toStringAsFixed(2)}', style: Theme.of(context).textTheme.headlineMedium)),), const SizedBox(height: 16), TextField(controller: amount, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Top-up amount', prefixText: '\$', border: OutlineInputBorder())), const SizedBox(height: 8), FilledButton.icon(onPressed: _topUp, icon: const Icon(Icons.add), label: const Text('Top up wallet')), const SizedBox(height: 24), const Text('Recent wallet activity', style: TextStyle(fontWeight: FontWeight.bold)), ...transactions.take(10).map((tx) => ListTile(title: Text('\$${tx['amount']}'), subtitle: Text(tx['description'] ?? ''), trailing: Text(tx['type'] ?? '')))]);
  Widget _cards() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Register NFC card', style: Theme.of(context).textTheme.titleLarge), TextField(controller: uid, decoration: const InputDecoration(labelText: 'Card UID', hintText: '04:A3:B2:C1:D0:E5:F6')), TextField(controller: nickname, decoration: const InputDecoration(labelText: 'Nickname')), const SizedBox(height: 8), FilledButton.icon(onPressed: _addCard, icon: const Icon(Icons.add_card), label: const Text('Add card')), const SizedBox(height: 20), ...cards.map((card) => Card(child: ListTile(leading: const Icon(Icons.nfc), title: Text(card['nickname']?.isEmpty == false ? card['nickname'] : 'NFC card'), subtitle: Text(card['cardUID']), trailing: IconButton(onPressed: () => _deleteCard(card['_id']), icon: const Icon(Icons.delete_outline)))))]);
  Widget _trips() => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Trip history', style: Theme.of(context).textTheme.titleLarge), ...trips.map((trip) => ListTile(leading: const Icon(Icons.directions_bus), title: Text(trip['routeId']?['routeName'] ?? 'Trip'), subtitle: Text(trip['createdAt'] ?? ''), trailing: Text('\$${trip['fareAmount']}')))]);
  Widget _profile() => Column(children: [ListTile(leading: const Icon(Icons.person), title: Text(widget.user['fullName'] ?? ''), subtitle: Text(widget.user['email'] ?? '')), const SizedBox(height: 12), OutlinedButton.icon(onPressed: widget.onLogout, icon: const Icon(Icons.logout), label: const Text('Sign out'))]);
}
