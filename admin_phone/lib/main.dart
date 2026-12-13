import 'package:flutter/material.dart';
import 'package:nfc_manager/nfc_manager.dart';

import 'api.dart';
import 'nfc.dart';

void main() {
  runApp(const AdminPhoneApp());
}

class AdminPhoneApp extends StatelessWidget {
  const AdminPhoneApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DiDa Admin',
      home: const LoginPage(),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final token = await Api.login(
        _emailController.text.trim(),
        _passwordController.text,
      );
      if (!mounted) return;
      await Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => AdminHome(token: token)),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException ? error.toString() : 'Login failed';
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('DiDa Admin')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextField(
                controller: _emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordController,
                decoration: const InputDecoration(labelText: 'Password'),
                obscureText: true,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _loading ? null : _submit,
                  child: _loading ? const CircularProgressIndicator() : const Text('Log in'),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error ?? '', style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class AdminHome extends StatefulWidget {
  const AdminHome({super.key, required this.token});

  final String token;

  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  List<Map<String, dynamic>> _cards = <Map<String, dynamic>>[];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCards();
  }

  Future<void> _loadCards() async {
    setState(() => _loading = true);
    try {
      final cards = await Api.getNfcCards(widget.token);
      if (!mounted) return;
      setState(() => _cards = cards);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is ApiException ? error.toString() : 'Failed to load cards';
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _openAddCard() async {
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => AddCardDialog(token: widget.token),
    );
    if (result != null) {
      await _loadCards();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('NFC cards')),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddCard,
        tooltip: 'Add card',
        child: const Icon(Icons.add),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error ?? 'Failed to load cards'))
              : _cards.isEmpty
                  ? const Center(child: Text('No NFC cards yet'))
                  : ListView.builder(
                      itemCount: _cards.length,
                      itemBuilder: (context, index) {
                        final card = _cards[index];
                        final printNumber = card['printNumber']?.toString() ?? '—';
                        return ListTile(
                          title: Text(card['cardUID']?.toString() ?? ''),
                          subtitle: Text('Print number: $printNumber'),
                        );
                      },
                    ),
    );
  }
}

class AddCardDialog extends StatefulWidget {
  const AddCardDialog({super.key, required this.token});

  final String token;

  @override
  State<AddCardDialog> createState() => _AddCardDialogState();
}

class _AddCardDialogState extends State<AddCardDialog> {
  final _cardUIDController = TextEditingController();
  final _printNumberController = TextEditingController();
  final _nicknameController = TextEditingController();
  bool _saving = false;

  Future<void> _scan() async {
    final availability = await checkNfcAvailability();
    if (!mounted) return;
    if (availability != NfcAvailability.enabled) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('This phone does not support NFC')),
      );
      return;
    }

    try {
      await startNfcSession(
        onDiscovered: (cardUID) async {
          if (!mounted) return;
          setState(() {
            _cardUIDController.text = cardUID;
          });
          await stopNfcSession();
        },
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not start the NFC reader')),
      );
    }
  }

  Future<void> _submit() async {
    final cardUID = _cardUIDController.text.trim();
    if (cardUID.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Card UID is required')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final payload = <String, String>{
        'cardUID': cardUID,
      };
      final printNumber = _printNumberController.text.trim();
      if (printNumber.isNotEmpty) {
        payload['printNumber'] = printNumber;
      }
      payload['nickname'] = _nicknameController.text.trim();
      final result = await Api.createNfcCard(widget.token, payload);
      if (!mounted) return;
      Navigator.pop(context, result);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error is ApiException ? error.toString() : 'Failed to create the card')),
      );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  void dispose() {
    _cardUIDController.dispose();
    _printNumberController.dispose();
    _nicknameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add NFC card'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _cardUIDController,
            decoration: const InputDecoration(labelText: 'Card UID'),
          ),
          Row(
            children: [
              TextField(
                controller: _printNumberController,
                decoration: const InputDecoration(labelText: 'Print number (optional)'),
              ),
              IconButton(
                onPressed: _scan,
                icon: const Icon(Icons.qr_code),
                tooltip: 'Scan NFC card',
              ),
            ],
          ),
          TextField(
            controller: _nicknameController,
            decoration: const InputDecoration(labelText: 'Nickname (optional)'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: _saving ? const CircularProgressIndicator() : const Text('Create'),
        ),
      ],
    );
  }
}
