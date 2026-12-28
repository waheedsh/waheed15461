import 'package:flutter/material.dart';

import '../../models/payment_methods_config.dart';
import '../../services/hall_service.dart';

class OwnerPaymentSettingsScreen extends StatefulWidget {
  const OwnerPaymentSettingsScreen({super.key});

  @override
  State<OwnerPaymentSettingsScreen> createState() =>
      _OwnerPaymentSettingsScreenState();
}

class _OwnerPaymentSettingsScreenState
    extends State<OwnerPaymentSettingsScreen> {
  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _purple = Color(0xFF542080);
  static const Color _gold = Color(0xFFE7C46A);

  final HallService _hallService = HallService();
  final TextEditingController _whatsappController = TextEditingController();
  final Map<String, TextEditingController> _paymentControllers = {};
  final Map<String, bool> _paymentEnabled = {};
  bool _isLoading = true;
  bool _isSaving = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _loadNumber();
  }

  @override
  void dispose() {
    _whatsappController.dispose();
    for (final controller in _paymentControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadNumber() async {
    try {
      final number = await _hallService.getOwnerWhatsapp();
      final config = await _hallService.getOwnerPaymentMethods();
      if (!mounted) return;
      _whatsappController.text = number;
      _initializePaymentMethods(config);
      setState(() {
        _isLoading = false;
        _loadError = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Could not load your WhatsApp number: $error';
      });
    }
  }

  void _initializePaymentMethods(PaymentMethodsConfig config) {
    for (final method in config.methods) {
      _paymentEnabled[method.id] = method.enabled;
      _paymentControllers['${method.id}_accountHolder'] =
          TextEditingController(text: method.accountHolder);
      _paymentControllers['${method.id}_accountNumber'] =
          TextEditingController(text: method.accountNumber);
      _paymentControllers['${method.id}_bankName'] =
          TextEditingController(text: method.bankName);
      _paymentControllers['${method.id}_branchName'] =
          TextEditingController(text: method.branchName);
      _paymentControllers['${method.id}_instructions'] =
          TextEditingController(text: method.instructions);
    }
  }

  TextEditingController _paymentController(String methodId, String field) =>
      _paymentControllers['${methodId}_$field']!;

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? const Color(0xFFB63A4A) : _deepPurple,
      ),
    );
  }

  Future<void> _save() async {
    if (_isSaving) return;
    final methods = PaymentMethodsConfig.defaults.methods.map((method) {
      return PaymentMethodDetails(
        id: method.id,
        name: method.name,
        enabled: _paymentEnabled[method.id] ?? false,
        accountHolder:
            _paymentController(method.id, 'accountHolder').text.trim(),
        accountNumber:
            _paymentController(method.id, 'accountNumber').text.trim(),
        bankName: _paymentController(method.id, 'bankName').text.trim(),
        branchName: _paymentController(method.id, 'branchName').text.trim(),
        instructions: _paymentController(method.id, 'instructions').text.trim(),
      );
    }).toList();
    for (final method in methods) {
      if (method.enabled && !method.isConfigured) {
        _showMessage(
          'Complete the required account details before enabling ${method.name}.',
          isError: true,
        );
        return;
      }
    }

    String? normalizedWhatsapp;
    final whatsapp = _whatsappController.text.trim();
    if (whatsapp.isNotEmpty) {
      try {
        normalizedWhatsapp = HallService.normalizeWhatsappNumber(whatsapp);
      } on ArgumentError catch (error) {
        _showMessage(error.message.toString(), isError: true);
        return;
      }
    }

    setState(() => _isSaving = true);
    var saveStage = 'owner payment methods';
    try {
      await _hallService.saveOwnerPaymentMethods(
        PaymentMethodsConfig(
          easypaisa: methods.firstWhere((method) => method.id == 'easypaisa'),
          jazzcash: methods.firstWhere((method) => method.id == 'jazzcash'),
          bankTransfer:
              methods.firstWhere((method) => method.id == 'bank_transfer'),
        ),
      );
      if (normalizedWhatsapp != null) {
        saveStage = 'WhatsApp contact';
        await _hallService.saveOwnerWhatsapp(normalizedWhatsapp);
      }
      if (mounted) {
        if (normalizedWhatsapp != null) {
          _whatsappController.text = normalizedWhatsapp;
        }
        _showMessage('Owner payment accounts saved.');
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Could not save $saveStage: $error', isError: true);
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _paymentMethodCard(PaymentMethodDetails method) {
    final enabled = _paymentEnabled[method.id] ?? false;
    final isBank = method.id == 'bank_transfer';
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(method.name),
              subtitle: const Text('Show this account to customers paying you'),
              value: enabled,
              onChanged: _isSaving
                  ? null
                  : (value) =>
                      setState(() => _paymentEnabled[method.id] = value),
            ),
            if (enabled) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _paymentController(method.id, 'accountHolder'),
                enabled: !_isSaving,
                decoration: const InputDecoration(
                  labelText: 'Account holder name',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _paymentController(method.id, 'accountNumber'),
                enabled: !_isSaving,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: isBank ? 'Account number / IBAN' : 'Mobile number',
                ),
              ),
              if (isBank) ...[
                const SizedBox(height: 8),
                TextField(
                  controller: _paymentController(method.id, 'bankName'),
                  enabled: !_isSaving,
                  decoration: const InputDecoration(labelText: 'Bank name'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _paymentController(method.id, 'branchName'),
                  enabled: !_isSaving,
                  decoration:
                      const InputDecoration(labelText: 'Branch (optional)'),
                ),
              ],
              const SizedBox(height: 8),
              TextField(
                controller: _paymentController(method.id, 'instructions'),
                enabled: !_isSaving,
                maxLines: 2,
                decoration:
                    const InputDecoration(labelText: 'Payment instructions'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F6FA),
      appBar: AppBar(
        backgroundColor: _deepPurple,
        foregroundColor: Colors.white,
        title: const Text(
          'Payment Settings',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_deepPurple, _purple],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _gold, width: 1.2),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.chat_rounded,
                      color: _gold,
                      size: 35,
                    ),
                    SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'WhatsApp payment contact',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          SizedBox(height: 5),
                          Text(
                            'Customers will see this number after submitting payment details. It is shared on your hall listings for payment follow-up.',
                            style: TextStyle(
                              color: Colors.white70,
                              height: 1.45,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Card(
                elevation: 2,
                shadowColor: _deepPurple.withValues(alpha: 0.1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: _isLoading
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(24),
                            child: CircularProgressIndicator(color: _purple),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Owner WhatsApp Number',
                              style: TextStyle(
                                color: _deepPurple,
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _whatsappController,
                              keyboardType: TextInputType.phone,
                              enabled: !_isSaving,
                              decoration: InputDecoration(
                                hintText: '0333 9674325 or +971 50 123 4567',
                                prefixIcon: const Icon(
                                  Icons.phone_android_rounded,
                                  color: _purple,
                                ),
                                filled: true,
                                fillColor: const Color(0xFFFAF9FC),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(13),
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Include your country code for international numbers. Pakistani 03XXXXXXXXX numbers are also accepted.',
                              style: TextStyle(
                                color: Color(0xFF777080),
                                fontSize: 12,
                              ),
                            ),
                            if (_loadError != null) ...[
                              const SizedBox(height: 12),
                              Text(
                                _loadError!,
                                style: const TextStyle(
                                  color: Color(0xFFB63A4A),
                                  fontSize: 12,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () {
                                  setState(() {
                                    _isLoading = true;
                                    _loadError = null;
                                  });
                                  _loadNumber();
                                },
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Try again'),
                              ),
                            ],
                            const SizedBox(height: 16),
                            const Text(
                              'Customer Payment Accounts',
                              style: TextStyle(
                                color: _deepPurple,
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'These accounts are separate from the Admin accounts used for platform commission settlements.',
                              style: TextStyle(
                                color: Color(0xFF777080),
                                fontSize: 12,
                                height: 1.4,
                              ),
                            ),
                            const SizedBox(height: 10),
                            for (final method
                                in PaymentMethodsConfig.defaults.methods)
                              _paymentMethodCard(method),
                            const SizedBox(height: 8),
                            SizedBox(
                              width: double.infinity,
                              child: ElevatedButton.icon(
                                onPressed:
                                    _isLoading || _isSaving ? null : _save,
                                icon: _isSaving
                                    ? const SizedBox(
                                        height: 17,
                                        width: 17,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: _deepPurple,
                                        ),
                                      )
                                    : const Icon(Icons.save_rounded),
                                label: Text(
                                  _isSaving
                                      ? 'Saving...'
                                      : 'Save Payment Settings',
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: _gold,
                                  foregroundColor: _deepPurple,
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 14),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
