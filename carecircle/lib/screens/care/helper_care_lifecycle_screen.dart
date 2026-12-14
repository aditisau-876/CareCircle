import 'package:flutter/material.dart';

import '../../core/network/api_client.dart';
import '../../core/theme/app_theme.dart';
import '../../features/helper/data/helper_service.dart';

class HelperCareLifecycleScreen extends StatefulWidget {
  final Map<String, dynamic> initialRequest;

  const HelperCareLifecycleScreen({
    super.key,
    required this.initialRequest,
  });

  @override
  State<HelperCareLifecycleScreen> createState() =>
      _HelperCareLifecycleScreenState();
}

class _HelperCareLifecycleScreenState extends State<HelperCareLifecycleScreen> {
  late Map<String, dynamic> _request;
  final _pinController = TextEditingController();
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();
  bool _receiptAdded = false;
  bool _working = false;

  int get _requestId => (_request['id'] as num).toInt();
  String get _status => _request['status']?.toString() ?? 'assigned';

  @override
  void initState() {
    super.initState();
    _request = Map<String, dynamic>.from(widget.initialRequest);
    _amountController.text = _request['purchase_amount']?.toString() ?? '';
    _notesController.text = _request['completion_notes']?.toString() ?? '';
    _receiptAdded = _request['receipt_added'] == true;
  }

  @override
  void dispose() {
    _pinController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _message(String value) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _update(String next) async {
    if (_working) return;
    double? amount;
    if (next == 'completed') {
      amount = double.tryParse(_amountController.text.trim());
      if (amount == null || amount < 0) {
        _message('Enter a valid purchase/service amount.');
        return;
      }
    }
    setState(() => _working = true);
    try {
      final result = await HelperService.updateRequestStatus(
        requestId: _requestId,
        status: next,
        completionNotes: _notesController.text.trim(),
        purchaseAmount: amount,
        receiptAdded: _receiptAdded,
      );
      if (!mounted) return;
      setState(() => _request = result);
      _message('Request updated to ${next.replaceAll('_', ' ')}.');
    } on ApiException catch (e) {
      _message(e.message);
    } catch (_) {
      _message('Could not update this request.');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _verifyArrival() async {
    final code = _pinController.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      _message('Enter the six-digit PIN shared by the family.');
      return;
    }
    setState(() => _working = true);
    try {
      final result = await HelperService.verifyArrival(
        requestId: _requestId,
        code: code,
      );
      if (!mounted) return;
      setState(() => _request = result);
      _pinController.clear();
      _message('Arrival verified. You can now start the care task.');
    } on ApiException catch (e) {
      _message(e.message);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    final nextAction = switch (status) {
      'assigned' => ('on_the_way', 'Mark as on the way'),
      'on_the_way' => ('arrival_requested', 'I have arrived — request PIN'),
      'arrived' => ('in_progress', 'Start care task'),
      'in_progress' => ('completed', 'Complete care task'),
      _ => (null, null),
    };

    return Scaffold(
      appBar: AppBar(title: Text('Care request #$_requestId')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: CareCircleColors.primaryLight,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_request['service']?.toString() ?? 'Care service',
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text('For ${_request['elderly_name'] ?? 'care recipient'}'),
                const SizedBox(height: 8),
                Text(_request['address']?.toString() ?? ''),
                const SizedBox(height: 12),
                Text('STATUS: ${status.replaceAll('_', ' ').toUpperCase()}',
                    style: const TextStyle(color: CareCircleColors.primaryDark, fontWeight: FontWeight.w900)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (status == 'arrival_requested') ...[
            const Text('Arrival verification', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('Ask the family for the one-time six-digit PIN. It is generated in the family app and expires after 10 minutes.'),
            const SizedBox(height: 12),
            TextField(
              controller: _pinController,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: 'Family arrival PIN', border: OutlineInputBorder()),
            ),
            SizedBox(width: double.infinity, child: ElevatedButton(
              onPressed: _working ? null : _verifyArrival,
              child: const Text('Verify arrival'),
            )),
          ],
          if (status == 'in_progress') ...[
            const Text('Complete the care report', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Purchase/service amount (₹)', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              minLines: 3,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Care notes for family', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _receiptAdded,
              onChanged: (v) => setState(() => _receiptAdded = v ?? false),
              title: const Text('Receipt has been added/shared'),
            ),
          ],
          if (nextAction.$1 != null) ...[
            const SizedBox(height: 12),
            SizedBox(width: double.infinity, child: ElevatedButton(
              onPressed: _working ? null : () => _update(nextAction.$1!),
              child: _working
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(nextAction.$2!),
            )),
          ],
          if (status == 'completed') ...[
            const Icon(Icons.check_circle, color: CareCircleColors.success, size: 54),
            const Text('This request is completed. The family can review and confirm your report.'),
          ],
        ],
      ),
    );
  }
}
