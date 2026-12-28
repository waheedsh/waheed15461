import 'package:flutter/material.dart';

import '../../models/payment_methods_config.dart';
import '../../services/payment_service.dart';

class PaymentMethodsSettingsScreen extends StatefulWidget {
  const PaymentMethodsSettingsScreen({super.key});

  @override
  State<PaymentMethodsSettingsScreen> createState() =>
      _PaymentMethodsSettingsScreenState();
}

class _PaymentMethodsSettingsScreenState
    extends State<PaymentMethodsSettingsScreen> {
  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _purple = Color(0xFF542080);
  static const Color _gold = Color(0xFFE7C46A);
  static const Color _background = Color(0xFFF8F6FA);

  final PaymentService _paymentService = PaymentService();
  final _formKey = GlobalKey<FormState>();
  late Future<PaymentMethodsConfig> _configFuture;
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, bool> _enabled = {};
  bool _isSaving = false;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _configFuture = _paymentService.getPaymentMethodsConfig();
  }

  void _initializeFields(PaymentMethodsConfig config) {
    if (_initialized) return;
    for (final method in config.methods) {
      _enabled[method.id] = method.enabled;
      _controllers['${method.id}_accountHolder'] =
          TextEditingController(text: method.accountHolder);
      _controllers['${method.id}_accountNumber'] =
          TextEditingController(text: method.accountNumber);
      _controllers['${method.id}_bankName'] =
          TextEditingController(text: method.bankName);
      _controllers['${method.id}_branchName'] =
          TextEditingController(text: method.branchName);
      _controllers['${method.id}_instructions'] =
          TextEditingController(text: method.instructions);
    }
    _initialized = true;
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(String methodId, String field) =>
      _controllers['${methodId}_$field']!;

  Future<void> _save() async {
    if (_isSaving || !(_formKey.currentState?.validate() ?? false)) return;
    final methods = PaymentMethodsConfig.defaults.methods.map((method) {
      return PaymentMethodDetails(
        id: method.id,
        name: method.name,
        enabled: _enabled[method.id] ?? false,
        accountHolder: _controller(method.id, 'accountHolder').text.trim(),
        accountNumber: _controller(method.id, 'accountNumber').text.trim(),
        bankName: _controller(method.id, 'bankName').text.trim(),
        branchName: _controller(method.id, 'branchName').text.trim(),
        instructions: _controller(method.id, 'instructions').text.trim(),
      );
    }).toList();

    for (final method in methods) {
      if (_enabled[method.id] == true && !method.isConfigured) {
        _showMessage(
          'Complete the required account details before enabling ${method.name}.',
          isError: true,
        );
        return;
      }
    }

    setState(() => _isSaving = true);
    try {
      await _paymentService.savePaymentMethodsConfig(
        PaymentMethodsConfig(
          easypaisa: methods.firstWhere((method) => method.id == 'easypaisa'),
          jazzcash: methods.firstWhere((method) => method.id == 'jazzcash'),
          bankTransfer:
              methods.firstWhere((method) => method.id == 'bank_transfer'),
        ),
      );
      if (!mounted) return;
      _showMessage('Payment methods saved.');
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not save payment methods: $error', isError: true);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? Colors.red.shade700 : _purple,
        ),
      );
  }

  InputDecoration _decoration(String label, IconData icon) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide(color: _purple.withValues(alpha: 0.18)),
    );
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: _purple),
      filled: true,
      fillColor: Colors.white,
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: _purple, width: 1.5),
      ),
    );
  }

  String? _requiredIfEnabled(String methodId, String? value, String label) {
    if (_enabled[methodId] == true && (value?.trim().isEmpty ?? true)) {
      return '$label is required while this method is enabled.';
    }
    return null;
  }

  Widget _methodCard(PaymentMethodDetails method) {
    final isBank = method.id == 'bank_transfer';
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _gold.withValues(alpha: 0.55)),
        boxShadow: [
          BoxShadow(
            color: _deepPurple.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: const Color(0xFFF2EAF8),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(
                  method.id == 'easypaisa'
                      ? 'E'
                      : method.id == 'jazzcash'
                          ? 'J'
                          : 'B',
                  style: const TextStyle(
                    color: _purple,
                    fontSize: 23,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  method.name,
                  style: const TextStyle(
                    color: _deepPurple,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
              Switch.adaptive(
                value: _enabled[method.id] ?? false,
                activeThumbColor: _purple,
                onChanged: (value) => setState(() {
                  _enabled[method.id] = value;
                }),
              ),
            ],
          ),
          const SizedBox(height: 15),
          TextFormField(
            controller: _controller(method.id, 'accountHolder'),
            textCapitalization: TextCapitalization.words,
            decoration: _decoration(
              'Account holder name',
              Icons.person_outline_rounded,
            ),
            validator: (value) =>
                _requiredIfEnabled(method.id, value, 'Account holder name'),
          ),
          const SizedBox(height: 12),
          if (isBank) ...[
            TextFormField(
              controller: _controller(method.id, 'bankName'),
              decoration: _decoration('Bank name', Icons.account_balance),
              validator: (value) =>
                  _requiredIfEnabled(method.id, value, 'Bank name'),
            ),
            const SizedBox(height: 12),
          ],
          TextFormField(
            controller: _controller(method.id, 'accountNumber'),
            keyboardType: TextInputType.text,
            decoration: _decoration(
              isBank
                  ? 'Account number / IBAN'
                  : '${method.name} account number',
              Icons.credit_card_rounded,
            ),
            validator: (value) => _requiredIfEnabled(
              method.id,
              value,
              isBank ? 'Account number / IBAN' : 'Account number',
            ),
          ),
          if (isBank) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _controller(method.id, 'branchName'),
              decoration: _decoration(
                'Branch name (optional)',
                Icons.location_on_outlined,
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextFormField(
            controller: _controller(method.id, 'instructions'),
            maxLines: 3,
            maxLength: 500,
            decoration: _decoration(
              'Payment instructions (optional)',
              Icons.info_outline_rounded,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Payment Methods'),
        backgroundColor: _deepPurple,
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<PaymentMethodsConfig>(
        future: _configFuture,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Unable to load payment settings.'),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _initialized = false;
                        _controllers.clear();
                        _enabled.clear();
                        _configFuture =
                            _paymentService.getPaymentMethodsConfig();
                      }),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(color: _purple),
            );
          }

          _initializeFields(snapshot.data!);
          return LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 850),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(17),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [_purple, _deepPurple],
                              ),
                              borderRadius: BorderRadius.circular(19),
                              border: Border.all(color: _gold),
                            ),
                            child: const Text(
                              'Set the receiving accounts shown to customers during manual payment. '
                              'Only enabled methods with complete details will be available.',
                              style: TextStyle(
                                color: Colors.white,
                                height: 1.45,
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          for (final method in snapshot.data!.methods)
                            _methodCard(method),
                          SizedBox(
                            height: 52,
                            child: FilledButton.icon(
                              onPressed: _isSaving ? null : _save,
                              icon: _isSaving
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Icon(Icons.save_rounded),
                              label: Text(
                                _isSaving
                                    ? 'Saving...'
                                    : 'Save Payment Settings',
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: _purple,
                                foregroundColor: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
