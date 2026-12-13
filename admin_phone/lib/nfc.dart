import 'package:flutter/foundation.dart';
import 'package:nfc_manager/nfc_manager.dart';
import 'package:nfc_manager/nfc_manager_android.dart';

Future<NfcAvailability> checkNfcAvailability() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    return NfcAvailability.unsupported;
  }
  try {
    return await NfcManager.instance.checkAvailability();
  } catch (_) {
    return NfcAvailability.unsupported;
  }
}

String formatNfcUid(Uint8List bytes) {
  final hex = bytes
      .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
      .join()
      .toUpperCase();
  final parts = <String>[];
  for (var index = 0; index < hex.length; index += 2) {
    parts.add(
      hex.substring(index, index + 2 <= hex.length ? index + 2 : hex.length),
    );
  }
  return parts.join(':');
}

Future<void> stopNfcSession() async {
  try {
    await NfcManager.instance.stopSession();
  } catch (_) {
    // The session may already be stopped.
  }
}

/// Starts an NFC session and calls [onDiscovered] with the formatted card
/// UID as soon as a tag is found.
Future<void> startNfcSession({required void Function(String cardUID) onDiscovered}) async {
  await NfcManager.instance.startSession(
    pollingOptions: {NfcPollingOption.iso14443},
    onDiscovered: (tag) {
      final androidTag = NfcTagAndroid.from(tag);
      if (androidTag != null && androidTag.id.isNotEmpty) {
        onDiscovered(formatNfcUid(androidTag.id));
      }
    },
  );
}
