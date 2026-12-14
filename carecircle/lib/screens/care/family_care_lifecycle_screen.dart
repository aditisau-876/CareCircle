import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../features/care/data/care_request_service.dart';
import '../../core/network/api_client.dart';

class FamilyCareLifecycleScreen extends StatefulWidget {
  final int requestId;

  const FamilyCareLifecycleScreen({
    super.key,
    required this.requestId,
  });

  @override
  State<FamilyCareLifecycleScreen> createState() =>
      _FamilyCareLifecycleScreenState();
}

class _FamilyCareLifecycleScreenState extends State<FamilyCareLifecycleScreen> {
  Map<String, dynamic>? _tracking;
  Map<String, dynamic>? _arrivalCode;
  bool _loading = true;
  bool _working = false;
  String? _error;
  Timer? _poller;

  Map<String, dynamic> get _request =>
      (_tracking?['request'] as Map?)?.cast<String, dynamic>() ??
      <String, dynamic>{};

  String get _status => (_request['status'] as String? ?? 'pending');

  @override
  void initState() {
    super.initState();
    _refresh();
    _poller = Timer.periodic(const Duration(seconds: 8), (_) {
      if (!_working) _refresh(silent: true);
    });
  }

  @override
  void dispose() {
    _poller?.cancel();
    super.dispose();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent && mounted) setState(() { _loading = true; _error = null; });
    try {
      final value = await CareRequestService.getTracking(widget.requestId);
      if (!mounted) return;
      setState(() {
        _tracking = value;
        _loading = false;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() { _loading = false; _error = e.message; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _loading = false; _error = 'Could not refresh care tracking.'; });
    }
  }

  Future<void> _generatePin() async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final value = await CareRequestService.issueArrivalCode(widget.requestId);
      if (!mounted) return;
      setState(() => _arrivalCode = value);
      _message('Arrival PIN generated. Share it with the helper in person.');
      await _refresh(silent: true);
    } on ApiException catch (e) {
      _message(e.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _confirmCompletion() async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await CareRequestService.confirmCompletion(widget.requestId);
      if (!mounted) return;
      _message('Care completion confirmed. Thank you.');
      await _refresh(silent: true);
    } on ApiException catch (e) {
      _message(e.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value), behavior: SnackBarBehavior.floating),
    );
  }

  String _pretty(String value) => value.replaceAll('_', ' ').toUpperCase();

  @override
  Widget build(BuildContext context) {
    final history = (_tracking?['history'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: Text('Request #${widget.requestId} tracking'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading && _tracking == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _tracking == null
              ? Center(child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 14),
                    ElevatedButton(onPressed: _refresh, child: const Text('Try again')),
                  ]),
                ))
              : RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    padding: const EdgeInsets.all(20),
                    children: [
                      _panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_request['service']?.toString() ?? 'Care request',
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                            const SizedBox(height: 6),
                            Text('For ${_request['elderly_name'] ?? 'care recipient'}'),
                            const SizedBox(height: 12),
                            _statusChip(_pretty(_status)),
                            const SizedBox(height: 12),
                            Text(_request['address']?.toString() ?? ''),
                            const SizedBox(height: 8),
                            Text('Request #${widget.requestId}',
                                style: const TextStyle(color: CareCircleColors.textSecondary)),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _panel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Assigned helper', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 10),
                            Text((_tracking?['helper'] as Map?)?['full_name']?.toString()
                                ?? (_status == 'pending' || _status == 'offered'
                                    ? 'Waiting for a verified helper to accept.'
                                    : 'Helper details are not available.')),
                          ],
                        ),
                      ),
                      if (_status == 'arrival_requested') ...[
                        const SizedBox(height: 14),
                        _panel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Arrival verification', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 8),
                              const Text('The helper has requested arrival verification. Generate a one-time PIN and share it with the helper in person.'),
                              const SizedBox(height: 14),
                              if (_arrivalCode != null) ...[
                                Center(child: Text(
                                  _arrivalCode!['code']?.toString() ?? '------',
                                  style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: 8, color: CareCircleColors.primary),
                                )),
                                const SizedBox(height: 6),
                                Text('Expires: ${_arrivalCode!['expires_at'] ?? ''}',
                                    style: const TextStyle(fontSize: 12, color: CareCircleColors.textSecondary)),
                                const SizedBox(height: 10),
                              ],
                              SizedBox(width: double.infinity, child: ElevatedButton(
                                onPressed: _working ? null : _generatePin,
                                child: Text(_arrivalCode == null ? 'Generate arrival PIN' : 'Generate a new PIN'),
                              )),
                            ],
                          ),
                        ),
                      ],
                      if (_status == 'completed') ...[
                        const SizedBox(height: 14),
                        _panel(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Completion report', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                              const SizedBox(height: 10),
                              Text('Purchase/service amount: ₹${_request['purchase_amount'] ?? '0.00'}'),
                              const SizedBox(height: 8),
                              Text(_request['completion_notes']?.toString().isNotEmpty == true
                                  ? _request['completion_notes'].toString()
                                  : 'No additional notes provided.'),
                              const SizedBox(height: 8),
                              Text(_request['receipt_added'] == true ? 'Receipt marked as added.' : 'No receipt was marked as added.'),
                              const SizedBox(height: 14),
                              if (_request['family_confirmed_at'] == null)
                                SizedBox(width: double.infinity, child: ElevatedButton(
                                  onPressed: _working ? null : _confirmCompletion,
                                  child: const Text('Confirm care completion'),
                                ))
                              else
                                const Text('You have confirmed this care request.', style: TextStyle(color: CareCircleColors.success, fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      const Text('Status history', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 10),
                      if (history.isEmpty)
                        const Text('No status events have been recorded yet.')
                      else
                        ...history.map((event) => ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.check_circle_outline, color: CareCircleColors.primary),
                          title: Text(_pretty(event['status']?.toString() ?? 'updated')),
                          subtitle: Text(event['note']?.toString() ?? ''),
                          trailing: Text((event['created_at']?.toString() ?? '').replaceFirst('T', '\n').split('.').first,
                              textAlign: TextAlign.end, style: const TextStyle(fontSize: 10)),
                        )),
                      if (_error != null) Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(_error!, style: const TextStyle(color: Colors.red)),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _panel({required Widget child}) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: CareCircleColors.border),
    ),
    child: child,
  );

  Widget _statusChip(String value) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
    decoration: BoxDecoration(
      color: CareCircleColors.primaryLight,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(value, style: const TextStyle(color: CareCircleColors.primaryDark, fontWeight: FontWeight.w800)),
  );
}
