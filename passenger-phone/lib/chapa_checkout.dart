import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'l10n.dart';

/// Hosts Chapa's checkout page and stays on the backend's return page when
/// Chapa redirects back. The return URL is not treated as proof of payment:
/// the user leaves manually and the caller polls the backend for the verified
/// status.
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
  bool _reachedReturn = false;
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
              _markReturn();
              return NavigationDecision.navigate;
            }
            return NavigationDecision.navigate;
          },
          onUrlChange: (change) {
            if (change.url != null && _isReturnUrl(change.url!)) {
              _markReturn();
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
              _markReturn();
            }
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (error) {
            if (!mounted || error.isForMainFrame == false) return;
            if (_reachedReturn) {
              setState(() => _loading = false);
              return;
            }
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

  void _markReturn() {
    if (_reachedReturn || !mounted) return;
    setState(() {
      _reachedReturn = true;
      _loading = false;
      _error = null;
    });
  }

  void _complete(bool paid) {
    if (_finished) return;
    _finished = true;
    if (!mounted) return;
    Navigator.of(context).pop(paid);
  }

  Future<void> _requestClose() async {
    if (_finished) return;
    if (_reachedReturn) {
      _complete(true);
      return;
    }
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
            icon: Icon(_reachedReturn ? Icons.arrow_back : Icons.close),
            tooltip: _reachedReturn ? tr('backToTopUp') : tr('close'),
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
            if (_reachedReturn)
              SafeArea(
                top: false,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    border: Border(
                      top: BorderSide(color: Theme.of(context).dividerColor),
                    ),
                  ),
                  child: FilledButton.icon(
                    onPressed: () => _complete(true),
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text(tr('backToTopUp')),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
