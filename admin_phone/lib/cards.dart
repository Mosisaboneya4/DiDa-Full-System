import 'dart:async';
import 'dart:math';

import 'package:dida_ui/dida_ui.dart';
import 'package:flutter/material.dart';
import 'package:nfc_manager/nfc_manager.dart';

import 'api.dart';
import 'nfc.dart';

String _randomPrintNumber() {
  final random = Random.secure();
  final bytes = List<int>.generate(6, (_) => random.nextInt(256));
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join()
      .toUpperCase();
  return 'NFC-$hex';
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
  bool _scanning = false;
  bool _manual = false;
  String? _scannedUid;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Scanning is the primary path: start the reader as soon as the dialog
    // opens instead of asking the admin to type a UID first.
    WidgetsBinding.instance.addPostFrameCallback((_) => _startScan());
  }

  @override
  void dispose() {
    unawaited(stopNfcSession());
    _cardUIDController.dispose();
    _printNumberController.dispose();
    _nicknameController.dispose();
    super.dispose();
  }

  Future<void> _startScan() async {
    if (_saving) return;

    final availability = await checkNfcAvailability();
    if (!mounted) return;

    if (availability != NfcAvailability.enabled) {
      setState(() {
        _scanning = false;
        _manual = true;
        _error = availability == NfcAvailability.disabled
            ? 'NFC is turned off. Turn it on in Android settings, then scan '
                  'again or enter the card UID manually.'
            : 'This phone does not support NFC. Enter the card UID manually.';
      });
      return;
    }

    setState(() {
      _scanning = true;
      _manual = false;
      _scannedUid = null;
      _cardUIDController.clear();
      _error = null;
    });

    try {
      await startNfcSession(
        onDiscovered: (cardUID) async {
          await stopNfcSession();
          if (!mounted) return;
          setState(() {
            _scannedUid = cardUID;
            _cardUIDController.text = cardUID;
            _scanning = false;
          });
        },
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _scanning = false;
        _error = 'Could not start the NFC reader. Try again.';
      });
    }
  }

  Future<void> _showManualForm() async {
    await stopNfcSession();
    if (!mounted) return;
    setState(() {
      _manual = true;
      _scanning = false;
      _error = null;
    });
  }

  void _generatePrintNumber() {
    setState(() => _printNumberController.text = _randomPrintNumber());
  }

  Future<void> _submit() async {
    final cardUID = _cardUIDController.text.trim().toUpperCase();
    if (cardUID.isEmpty) {
      setState(() => _error = 'Card UID is required.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await Api.createNfcCard(widget.token, {
        'cardUID': cardUID,
        if (_printNumberController.text.trim().isNotEmpty)
          'printNumber': _printNumberController.text.trim(),
        'nickname': _nicknameController.text.trim(),
      });
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final showForm = _scannedUid != null || _manual;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: AppCard(
        padding: const EdgeInsets.all(22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: DidaColors.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      DidaIcons.nfc,
                      size: 23,
                      color: DidaColors.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Add NFC card',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Scan first, then give it a print number',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (!showForm) ...[
                Center(
                  child: NfcPulseRing(
                    icon: DidaIcons.nfc,
                    size: 210,
                    active: _scanning,
                    iconSize: 46,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _scanning ? 'Scanning for a card' : 'Scanner paused',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 5),
                Text(
                  'Hold the physical card against the back of the phone. '
                  'The reader starts automatically.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  _CardErrorNote(_error!),
                ],
                const SizedBox(height: 18),
                PrimaryButton(
                  label: _scanning ? 'Scanning…' : 'Start scanning',
                  icon: DidaIcons.nfc,
                  loading: _scanning,
                  onPressed: _scanning ? null : _startScan,
                ),
                const SizedBox(height: 4),
                TextButton.icon(
                  onPressed: _showManualForm,
                  icon: const Icon(DidaIcons.edit, size: 18),
                  label: const Text('Enter card details manually'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel'),
                ),
              ] else ...[
                if (_scannedUid != null)
                  _ScannedCardBanner(
                    uid: _scannedUid!,
                    onScanAgain: _startScan,
                  )
                else ...[
                  TextField(
                    controller: _cardUIDController,
                    autocorrect: false,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Card UID',
                      hintText: '04:A3:B2:C1:D0:E5:F6',
                      prefixIcon: Icon(DidaIcons.nfc),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _scanning ? null : _startScan,
                      icon: const Icon(DidaIcons.scan, size: 17),
                      label: const Text('Use the NFC scanner instead'),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: _printNumberController,
                  autocorrect: false,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Print number',
                    hintText: 'Leave blank to auto-generate',
                    prefixIcon: Icon(DidaIcons.identification),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: _saving ? null : _generatePrintNumber,
                    icon: const Icon(DidaIcons.sparkle, size: 17),
                    label: const Text('Generate random number'),
                  ),
                ),
                const SizedBox(height: 2),
                TextField(
                  controller: _nicknameController,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _saving ? null : _submit(),
                  decoration: const InputDecoration(
                    labelText: 'Nickname',
                    hintText: 'Optional label',
                    prefixIcon: Icon(DidaIcons.edit),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  _CardErrorNote(_error!),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    const Spacer(),
                    SizedBox(
                      width: 170,
                      child: PrimaryButton(
                        label: 'Register card',
                        icon: DidaIcons.check,
                        loading: _saving,
                        onPressed: _submit,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ScannedCardBanner extends StatelessWidget {
  const _ScannedCardBanner({required this.uid, required this.onScanAgain});

  final String uid;
  final VoidCallback onScanAgain;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: DidaColors.accent.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DidaColors.accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const Icon(DidaIcons.checkCircle, size: 22, color: DidaColors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Card read',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: DidaColors.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  uid,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onScanAgain,
            child: const Text('Scan again'),
          ),
        ],
      ),
    );
  }
}

class EditCardDialog extends StatefulWidget {
  const EditCardDialog({super.key, required this.token, required this.card});

  final String token;
  final Map<String, dynamic> card;

  @override
  State<EditCardDialog> createState() => _EditCardDialogState();
}

class _EditCardDialogState extends State<EditCardDialog> {
  late final TextEditingController _printNumberController = TextEditingController(
    text: widget.card['printNumber']?.toString() ?? '',
  );
  late final TextEditingController _nicknameController = TextEditingController(
    text: widget.card['nickname']?.toString() ?? '',
  );
  late bool _active = widget.card['isActive'] != false;
  bool _saving = false;
  bool _deleting = false;
  String? _error;

  String get _uid => widget.card['cardUID']?.toString() ?? 'Unknown UID';

  String? get _cardId {
    final id = widget.card['_id'] ?? widget.card['id'];
    final value = id?.toString().trim() ?? '';
    return value.isEmpty ? null : value;
  }

  @override
  void dispose() {
    _printNumberController.dispose();
    _nicknameController.dispose();
    super.dispose();
  }

  void _generatePrintNumber() {
    setState(() => _printNumberController.text = _randomPrintNumber());
  }

  Future<void> _save() async {
    final id = _cardId;
    if (id == null) {
      setState(() => _error = 'This card is missing its id. Refresh and retry.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await Api.updateNfcCard(widget.token, id, {
        'printNumber': _printNumberController.text.trim(),
        'nickname': _nicknameController.text.trim(),
        'isActive': _active,
      });
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final id = _cardId;
    if (id == null) {
      setState(() => _error = 'This card is missing its id. Refresh and retry.');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this card?'),
        content: Text(
          '$_uid will be removed from the database. The physical card can be '
          'registered again later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: DidaColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() {
      _deleting = true;
      _error = null;
    });
    try {
      await Api.deleteNfcCard(widget.token, id);
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _saving || _deleting;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 24),
      child: AppCard(
        padding: const EdgeInsets.all(22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: DidaColors.accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      DidaIcons.card,
                      size: 23,
                      color: DidaColors.accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Card details',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _uid,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  PillBadge(
                    label: _active ? 'ACTIVE' : 'INACTIVE',
                    color: _active
                        ? DidaColors.accent
                        : DidaColors.textSecondary,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _printNumberController,
                autocorrect: false,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Print number',
                  hintText: 'Leave blank to generate a new one',
                  prefixIcon: Icon(DidaIcons.identification),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: busy ? null : _generatePrintNumber,
                  icon: const Icon(DidaIcons.sparkle, size: 17),
                  label: const Text('Generate random number'),
                ),
              ),
              const SizedBox(height: 2),
              TextField(
                controller: _nicknameController,
                decoration: const InputDecoration(
                  labelText: 'Nickname',
                  hintText: 'Optional label',
                  prefixIcon: Icon(DidaIcons.edit),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
                decoration: BoxDecoration(
                  color: DidaColors.surface2,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: DidaColors.border),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Active card',
                            style: Theme.of(context).textTheme.labelLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _active
                                ? 'The driver app accepts this card.'
                                : 'The driver app rejects this card.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: _active,
                      activeThumbColor: DidaColors.accent,
                      onChanged: busy
                          ? null
                          : (value) => setState(() => _active = value),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 14),
                _CardErrorNote(_error!),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: busy ? null : _delete,
                    icon: const Icon(DidaIcons.trash, size: 18),
                    label: const Text('Delete'),
                    style: TextButton.styleFrom(
                      foregroundColor: DidaColors.error,
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: 130,
                    child: PrimaryButton(
                      label: 'Save',
                      icon: DidaIcons.check,
                      loading: _saving,
                      onPressed: busy ? null : _save,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardErrorNote extends StatelessWidget {
  const _CardErrorNote(this.message);

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: DidaColors.error.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: DidaColors.error.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(DidaIcons.warning, size: 19, color: DidaColors.error),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              message,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: DidaColors.error),
            ),
          ),
        ],
      ),
    );
  }
}
