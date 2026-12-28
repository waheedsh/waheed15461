import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/payment_methods_config.dart';
import '../../services/commission_management_service.dart';
import '../../services/payment_service.dart';

class CommissionPaymentScreen extends StatefulWidget {
  const CommissionPaymentScreen({
    super.key,
    required this.commissionId,
    required this.commission,
    required this.amountDuePaise,
  });

  final String commissionId;
  final Map<String, dynamic> commission;
  final int amountDuePaise;

  @override
  State<CommissionPaymentScreen> createState() =>
      _CommissionPaymentScreenState();
}

class _CommissionPaymentScreenState extends State<CommissionPaymentScreen> {
  static const _purple = Color(0xFF542080);
  static const _deepPurple = Color(0xFF2D084B);

  final _paymentService = PaymentService();
  final _commissionService = CommissionManagementService();
  final _senderController = TextEditingController();
  final _referenceController = TextEditingController();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  String? _selectedMethodId;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _amountController.text = (widget.amountDuePaise / 100).toStringAsFixed(2);
  }

  @override
  void dispose() {
    _senderController.dispose();
    _referenceController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  String _moneyPaise(int paise) {
    final rupees = paise / 100;
    return 'Rs. ${rupees.toStringAsFixed(rupees.truncateToDouble() == rupees ? 0 : 2)}';
  }

  String _paymentMethodName(String id) {
    switch (id) {
      case 'easypaisa':
        return 'Easypaisa';
      case 'jazzcash':
        return 'JazzCash';
      case 'bank_transfer':
        return 'Bank Transfer';
      default:
        return '';
    }
  }

  int? _parseAmountPaise(String value) {
    final normalized = value.trim().replaceAll(',', '');
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(normalized)) return null;
    final parts = normalized.split('.');
    final rupees = int.tryParse(parts.first);
    if (rupees == null) return null;
    final fraction = parts.length == 1
        ? 0
        : int.parse(parts[1].padRight(2, '0'));
    return rupees * 100 + fraction;
  }

  Future<void> _submit(PaymentMethodDetails method) async {
    if (_isSubmitting) return;
    final sender = _senderController.text.trim();
    final reference = _referenceController.text.trim();
    final amountPaise = _parseAmountPaise(_amountController.text);
    final note = _noteController.text.trim();
    if (sender.isEmpty || reference.isEmpty || amountPaise == null) {
      _showMessage('Enter the sender account, reference, and a valid amount.');
      return;
    }
    if (sender.length < 8 ||
        sender.length > 40 ||
        reference.length > 120 ||
        note.length > 500) {
      _showMessage('Check the sender account, reference, and note lengths.');
      return;
    }
    if (amountPaise <= 0 || amountPaise > widget.amountDuePaise) {
      _showMessage('Amount must be positive and no greater than the amount due.');
      return;
    }

    final ownerId = FirebaseAuth.instance.currentUser?.uid;
    if (ownerId == null) {
      _showMessage('Please log in again.');
      return;
    }

    setState(() => _isSubmitting = true);
    final settlementId =
        FirebaseFirestore.instance.collection('settlements').doc().id;
    try {
      await _commissionService.submitSettlement(
        commissionId: widget.commissionId,
        settlementId: settlementId,
        amountPaise: amountPaise,
        paymentMethod: _paymentMethodName(method.id),
        senderAccount: sender,
        transactionReference: reference,
        paymentNote: note,
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) _showMessage('Could not submit commission payment: $error');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _accountDetails(PaymentMethodDetails method) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${method.name} Admin Account',
              style: const TextStyle(
                color: _deepPurple,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            Text('Account holder: ${method.accountHolder}'),
            if (method.bankName.isNotEmpty) Text('Bank: ${method.bankName}'),
            Text('Account number: ${method.accountNumber}'),
            if (method.branchName.isNotEmpty)
              Text('Branch: ${method.branchName}'),
            if (method.instructions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Instructions: ${method.instructions}'),
            ],
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(
                  ClipboardData(text: method.accountNumber),
                );
                if (mounted) _showMessage('Account number copied.');
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy Account Number'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _paymentForm(PaymentMethodsConfig config) {
    final methods =
        config.methods.where((method) => method.isAvailable).toList();
    final selectedMethodId = methods.any(
      (method) => method.id == _selectedMethodId,
    )
        ? _selectedMethodId
        : methods.isEmpty
            ? null
            : methods.first.id;
    final selected = methods.where((m) => m.id == selectedMethodId);
    final method = selected.isEmpty ? null : selected.first;

    if (methods.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'No Admin receiving account is currently configured. Please contact the administrator.',
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          initialValue: selectedMethodId,
          decoration: const InputDecoration(labelText: 'Payment method'),
          items: methods
              .map((item) => DropdownMenuItem(
                    value: item.id,
                    child: Text(item.name),
                  ))
              .toList(),
          onChanged: _isSubmitting
              ? null
              : (value) => setState(() => _selectedMethodId = value),
        ),
        const SizedBox(height: 12),
        if (method != null) _accountDetails(method),
        TextField(
          controller: _senderController,
          enabled: !_isSubmitting,
          decoration: const InputDecoration(
            labelText: 'Sender account / mobile number',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _amountController,
          enabled: !_isSubmitting,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: 'Commission amount',
            helperText:
                'Outstanding: ${_moneyPaise(widget.amountDuePaise)}',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _referenceController,
          enabled: !_isSubmitting,
          decoration: const InputDecoration(
            labelText: 'Transaction ID / reference',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _noteController,
          enabled: !_isSubmitting,
          maxLength: 500,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Payment note (optional)',
          ),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text(
            'No screenshot is uploaded. An administrator must verify the transfer and transaction reference before it is marked received.',
            style: TextStyle(color: Colors.black54, fontSize: 12, height: 1.4),
          ),
        ),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed:
              method == null || _isSubmitting ? null : () => _submit(method),
          icon: _isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.send_rounded),
          label: Text(
            _isSubmitting ? 'Submitting...' : 'Submit for Verification',
          ),
          style: FilledButton.styleFrom(
            backgroundColor: _purple,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F6FA),
      appBar: AppBar(
        title: const Text('Pay Commission to Admin'),
        backgroundColor: _deepPurple,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<PaymentMethodsConfig>(
        stream: _paymentService.paymentMethodsConfigStream(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                  'Unable to load Admin payment accounts: ${snapshot.error}'),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _moneyPaise(widget.amountDuePaise),
                        style: const TextStyle(
                          color: _deepPurple,
                          fontSize: 25,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text('Commission amount due'),
                      const Divider(height: 24),
                      Text(
                          'Booking ID: ${widget.commission['bookingId'] ?? '-'}'),
                      Text('Hall: ${widget.commission['hallName'] ?? '-'}'),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _paymentForm(snapshot.data!),
            ],
          );
        },
      ),
    );
  }
}
