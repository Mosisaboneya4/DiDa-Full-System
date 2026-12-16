import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'l10n.dart';

/// Hosts Chapa's checkout page and closes as soon as Chapa redirects back to
/// the backend's return URL. The return URL itself is never treated as proof
/// of payment; the caller polls the backend for the verified status.
class ChapaCheckoutPage extends StatefulWidget {
  const ChapaCheckoutPage({
    super.key,
    required this.checkoutUrl,
    required this.returnUrl,
  });

  final String checkoutUrl;
  final String returnUrl;

  @override
  State<ChapaCheckoutPage> createState() => _ChapaCheckoutPageState();
}

class _ChapaCheckoutPageState extends State<ChapaCheckoutPage> {
  late final WebViewController _controller;
  bool _finished = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            if (_isReturnUrl(request.url)) {
              _complete(true);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          onUrlChange: (change) {
            if (change.url != null && _isReturnUrl(change.url!)) {
              _complete(true);
            }
          },
          onPageStarted: (_) {
            if (mounted) {
              setState(() {
                _loading = true;
                _error = null;
              });
            }
          },
          onPageFinished: (url) {
            if (_isReturnUrl(url)) {
              _complete(true);
              return;
            }
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (error) {
            if (!mounted || error.isForMainFrame == false) return;
            setState(() {
              _loading = false;
              _error = tr('paymentPageError');
            });
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.checkoutUrl));
  }

  bool _isReturnUrl(String url) {
    final target = Uri.tryParse(widget.returnUrl);
    final current = Uri.tryParse(url);
    if (target == null || current == null) return false;
    return current.scheme == target.scheme &&
        current.host == target.host &&
        current.path == target.path;
  }

  void _complete(bool paid) {
    if (_finished) return;
    _finished = true;
    if (!mounted) return;
    Navigator.of(context).pop(paid);
  }

  Future<void> _requestClose() async {
    if (_finished) return;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('paymentCancelTitle')),
        content: Text(tr('paymentCancelBody')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(tr('continuePayment')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(tr('leavePayment')),
          ),
        ],
      ),
    );
    if (leave == true) _complete(false);
  }

  void _retry() {
    setState(() {
      _error = null;
      _loading = true;
    });
    _controller.reload();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _requestClose();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('secureCheckout')),
          leading: IconButton(
            icon: const Icon(Icons.close),
            tooltip: tr('close'),
            onPressed: _requestClose,
          ),
        ),
        body: Column(
          children: [
            if (_loading) const LinearProgressIndicator(minHeight: 2),
            Expanded(
              child: _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                            const SizedBox(height: 18),
                            FilledButton(
                              onPressed: _retry,
                              child: Text(tr('tryAgain')),
                            ),
                            TextButton(
                              onPressed: () => _complete(false),
                              child: Text(tr('close')),
                            ),
                          ],
                        ),
                      ),
                    )
                  : WebViewWidget(controller: _controller),
            ),
          ],
        ),
      ),
    );
  }
}
