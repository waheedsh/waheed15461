import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/payment_methods_config.dart';
import '../services/commission_service.dart';
import '../services/hall_service.dart';
import '../services/payment_service.dart';
import 'payment_submitted_screen.dart';
import '../utils/hall_image_resolver.dart';
import '../widgets/hall_image.dart';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({
    super.key,
    required this.bookingId,
    required this.ownerId,
    required this.hallName,
    required this.customerName,
    required this.eventDate,
    required this.totalAmount,
    required this.paymentStatus,
    this.hallId = '',
    this.hallImageUrl,
    this.guestCount = 0,
    this.packageName = '',
    this.customerPhone = '',
  });

  final String bookingId;
  final String ownerId;
  final String hallId;
  final String hallName;
  final String customerName;
  final String customerPhone;
  final DateTime eventDate;
  final double totalAmount;
  final String paymentStatus;
  final String? hallImageUrl;
  final int guestCount;
  final String packageName;

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _purple = Color(0xFF542080);
  static const Color _gold = Color(0xFFE7C46A);
  static const Color _background = Color(0xFFF8F6FA);

  final PaymentService _paymentService = PaymentService();
  final HallService _hallService = HallService();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _senderNumberController = TextEditingController();
  final TextEditingController _transactionReferenceController =
      TextEditingController();
  final TextEditingController _paymentNoteController = TextEditingController();

  late final Stream<PaymentMethodsConfig> _methodsStream;
  late final Future<String> _hallImageFuture;
  late final Future<String> _ownerWhatsappFuture;
  String? _selectedMethodId;
  String? _errorMessage;
  bool _showPaymentForm = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _methodsStream =
        _paymentService.ownerPaymentMethodsConfigStream(widget.bookingId);
    _hallImageFuture = _loadHallImage();
    _ownerWhatsappFuture = _loadOwnerWhatsapp();
  }

  @override
  void dispose() {
    _senderNumberController.dispose();
    _transactionReferenceController.dispose();
    _paymentNoteController.dispose();
    super.dispose();
  }

  Future<String> _loadHallImage() async {
    final suppliedImage = resolveHallImage(
      widget.hallName,
      imageUrl: widget.hallImageUrl,
    );
    if (suppliedImage.isNotEmpty) return suppliedImage;
    if (widget.hallId.trim().isEmpty) return '';

    final hall = await _hallService.getHallById(widget.hallId);
    if (hall == null) return '';
    return resolveHallImage(hall.name, imageUrl: hall.imageUrl);
  }

  Future<String> _loadOwnerWhatsapp() async {
    return _hallService.getOwnerWhatsappForBooking(widget.bookingId);
  }

  String _formatAmount(double amount) {
    return 'Rs. ${amount.toStringAsFixed(0).replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match[1]},',
        )}';
  }

  String _formatDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${date.day.toString().padLeft(2, '0')} '
        '${months[date.month - 1]} ${date.year}';
  }

  List<PaymentMethodDetails> _availableMethods(
    PaymentMethodsConfig config,
  ) {
    return config.methods.where((method) => method.isAvailable).toList();
  }

  PaymentMethodDetails? _selectedMethod(PaymentMethodsConfig config) {
    final available = _availableMethods(config);
    if (_selectedMethodId != null) {
      for (final method in available) {
        if (method.id == _selectedMethodId) return method;
      }
    }
    return available.isEmpty ? null : available.first;
  }

  bool get _bookingCanRequestPayment {
    return const {'unpaid', 'pending', 'rejected', 'failed'}
        .contains(widget.paymentStatus.trim().toLowerCase());
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? const Color(0xFFB63A4A) : _deepPurple,
        ),
      );
  }

  Future<void> _copyAccountNumber(String accountNumber) async {
    try {
      await Clipboard.setData(ClipboardData(text: accountNumber));
      if (mounted) _showMessage('Account number copied.');
    } catch (error) {
      if (mounted) {
        _showMessage('Could not copy account number: $error', isError: true);
      }
    }
  }

  Future<void> _submitPaymentRequest(PaymentMethodDetails method) async {
    if (_isSubmitting) return;
    if (!_bookingCanRequestPayment) {
      setState(() {
        _errorMessage =
            'This booking already has an active payment status. Refresh My Bookings to see the latest status.';
      });
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await _paymentService.submitOwnerPaymentRequest(
        bookingId: widget.bookingId,
        ownerId: widget.ownerId,
        paymentMethodId: method.id,
        senderNumber: _senderNumberController.text,
        transactionReference: _transactionReferenceController.text,
        paymentNote: _paymentNoteController.text,
      );
      if (!mounted) return;
      Navigator.pushReplacement<bool, bool>(
        context,
        MaterialPageRoute<bool>(
          builder: (_) => PaymentSubmittedScreen(
            bookingId: widget.bookingId,
            hallName: widget.hallName,
            customerName: widget.customerName,
            eventDate: widget.eventDate,
            paymentAmount: widget.totalAmount,
            paymentMethod: method.name,
            ownerWhatsapp: _ownerWhatsappFuture,
            transactionReference: _transactionReferenceController.text.trim(),
          ),
        ),
        result: true,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'Payment request could not be submitted: $error';
      });
    }
  }

  Widget _card({required Widget child, EdgeInsets? padding}) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _purple.withValues(alpha: 0.10)),
        boxShadow: [
          BoxShadow(
            color: _deepPurple.withValues(alpha: 0.065),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Icon(icon, size: 20, color: _purple),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: _deepPurple,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _detailRow(String label, String value, {bool emphasize = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF777080),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                color: _deepPurple,
                fontSize: emphasize ? 14 : 12,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHero() {
    return FutureBuilder<String>(
      future: _hallImageFuture,
      builder: (context, snapshot) {
        final imageUrl = snapshot.data ?? '';
        return ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: SizedBox(
            height: 245,
            child: Stack(
              fit: StackFit.expand,
              children: [
                HallImage(imageUrl: imageUrl),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x22000000),
                        Color(0xCC2D084B),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: IconButton.filled(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Back',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white.withValues(alpha: 0.92),
                      foregroundColor: _deepPurple,
                    ),
                    icon: const Icon(Icons.arrow_back_rounded),
                  ),
                ),
                Positioned(
                  left: 21,
                  right: 21,
                  bottom: 20,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _gold,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'MANUAL PAYMENT',
                          style: TextStyle(
                            color: _deepPurple,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.hallName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 25,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${_formatDate(widget.eventDate)}  •  ${_formatAmount(widget.totalAmount)}',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBookingSummary() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Booking Information', Icons.receipt_long_rounded),
          _detailRow('Booking ID', widget.bookingId),
          _detailRow('Wedding Hall', widget.hallName),
          _detailRow('Customer', widget.customerName),
          _detailRow('Event Date', _formatDate(widget.eventDate)),
          if (widget.customerPhone.trim().isNotEmpty)
            _detailRow('Phone Number', widget.customerPhone),
          if (widget.guestCount > 0)
            _detailRow('Guests', widget.guestCount.toString()),
          if (widget.packageName.trim().isNotEmpty)
            _detailRow('Package', widget.packageName),
        ],
      ),
    );
  }

  IconData _methodIcon(String id) {
    switch (id) {
      case 'easypaisa':
        return Icons.phone_android_rounded;
      case 'jazzcash':
        return Icons.account_balance_wallet_outlined;
      default:
        return Icons.account_balance_rounded;
    }
  }

  Widget _buildMethodCard(
    PaymentMethodDetails method, {
    required bool selected,
  }) {
    return InkWell(
      onTap: _isSubmitting
          ? null
          : () => setState(() {
                _selectedMethodId = method.id;
                _errorMessage = null;
              }),
      borderRadius: BorderRadius.circular(15),
      child: Container(
        margin: const EdgeInsets.only(bottom: 11),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFFCF3) : Colors.white,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: selected ? _gold : const Color(0xFFE9E3ED),
            width: selected ? 1.7 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: _purple.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(_methodIcon(method.id), color: _purple),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    method.name,
                    style: const TextStyle(
                      color: _deepPurple,
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${method.accountHolder}  •  ${method.accountNumber}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF777080),
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.radio_button_checked_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected ? _purple : const Color(0xFFB7AFC0),
              size: 22,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSelectedAccount(PaymentMethodDetails method) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Payment Account Details', Icons.account_box_rounded),
          _detailRow('Payment Method', method.name, emphasize: true),
          if (method.bankName.trim().isNotEmpty)
            _detailRow('Bank Name', method.bankName),
          _detailRow('Account Holder', method.accountHolder),
          _detailRow(
            'Account Number / IBAN',
            method.accountNumber,
            emphasize: true,
          ),
          if (method.branchName.trim().isNotEmpty)
            _detailRow('Branch Name', method.branchName),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => _copyAccountNumber(method.accountNumber),
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: const Text('Copy Account Number / IBAN'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _purple,
                side: const BorderSide(color: _purple),
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceSummary() {
    final split = CommissionService.calculateSplit(widget.totalAmount);
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Amount to Pay', Icons.payments_rounded),
          _detailRow('Booking amount', _formatAmount(widget.totalAmount)),
          _detailRow(
            'Platform commission (3%)',
            _formatAmount(split['commissionAmount']!),
          ),
          _detailRow(
            'Hall owner share (97%)',
            _formatAmount(split['ownerAmount']!),
          ),
          const Divider(height: 22),
          _detailRow(
            'Total transfer amount',
            _formatAmount(widget.totalAmount),
            emphasize: true,
          ),
          const SizedBox(height: 7),
          Text(
            'Commission figures are a settlement breakdown only. The platform does not automatically receive this amount; settlements must be reconciled against actual transfers.',
            style: TextStyle(
              color: Colors.black.withValues(alpha: 0.57),
              fontSize: 11,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInstructions(PaymentMethodDetails method) {
    final text = method.instructions.trim().isNotEmpty
        ? method.instructions.trim()
        : 'Transfer the total amount to the account above. The hall owner will verify the transaction against their actual account activity. Your booking payment status remains pending until the owner confirms it.';
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Payment Instructions', Icons.info_outline_rounded),
          Text(
            text,
            style: const TextStyle(
              color: Color(0xFF57515F),
              height: 1.5,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: _purple, size: 20),
      filled: true,
      fillColor: const Color(0xFFFAF9FC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Color(0xFFE5DFEA)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: Color(0xFFE5DFEA)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: _purple, width: 1.5),
      ),
    );
  }

  Widget _buildPaymentForm(
    PaymentMethodDetails method,
  ) {
    return _card(
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('Confirm Your Transfer', Icons.fact_check_rounded),
            Text(
              'Payment method: ${method.name}',
              style: const TextStyle(
                color: _deepPurple,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _senderNumberController,
              keyboardType: TextInputType.phone,
              maxLength: 25,
              decoration: _inputDecoration(
                'Sender account / mobile number',
                Icons.phone_android_rounded,
              ).copyWith(counterText: ''),
              validator: (value) {
                final digits = (value ?? '').replaceAll(RegExp(r'\D'), '');
                if (digits.length < 8 || digits.length > 15) {
                  return 'Enter a valid sender number.';
                }
                return null;
              },
            ),
            const SizedBox(height: 13),
            TextFormField(
              controller: _transactionReferenceController,
              maxLength: 120,
              decoration: _inputDecoration(
                'Transaction reference',
                Icons.tag_rounded,
              ).copyWith(counterText: ''),
              validator: (value) {
                final reference = (value ?? '').trim();
                if (reference.isEmpty) {
                  return 'Enter the transaction reference.';
                }
                if (reference.length > 120) {
                  return 'Transaction reference is too long.';
                }
                return null;
              },
            ),
            const SizedBox(height: 13),
            TextFormField(
              controller: _paymentNoteController,
              maxLength: 500,
              maxLines: 3,
              decoration: _inputDecoration(
                'Payment note (optional)',
                Icons.notes_rounded,
              ).copyWith(alignLabelWithHint: true),
            ),
            const SizedBox(height: 8),
            const Text(
              'The hall owner verifies the transfer against their actual account activity. A screenshot is not used as payment confirmation.',
              style: TextStyle(
                color: Color(0xFF777080),
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 13),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed:
                    _isSubmitting ? null : () => _submitPaymentRequest(method),
                icon: _isSubmitting
                    ? const SizedBox(
                        width: 17,
                        height: 17,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: _deepPurple,
                        ),
                      )
                    : const Icon(Icons.verified_user_rounded),
                label: Text(
                  _isSubmitting
                      ? 'Submitting request...'
                      : 'I Have Sent Payment',
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _deepPurple,
                  disabledBackgroundColor: _gold.withValues(alpha: 0.55),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusMessage(String text, {bool isError = false}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: isError ? const Color(0xFFFFF1F1) : const Color(0xFFFFF9E8),
        borderRadius: BorderRadius.circular(13),
        border: Border.all(
          color: isError ? const Color(0xFFE9A7AD) : _gold,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            isError ? Icons.error_outline_rounded : Icons.info_outline_rounded,
            color: isError ? const Color(0xFFB63A4A) : _deepPurple,
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                color: isError ? const Color(0xFF8F2835) : _deepPurple,
                fontSize: 12,
                height: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnavailable() {
    return _card(
      child: Column(
        children: [
          const Icon(
            Icons.account_balance_wallet_outlined,
            color: _purple,
            size: 42,
          ),
          const SizedBox(height: 12),
          const Text(
            'No payment methods are currently available',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _deepPurple,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            'The hall owner has not configured an active payment account yet. Please contact the owner before sending payment.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.black.withValues(alpha: 0.58),
              height: 1.45,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMethods(PaymentMethodsConfig config) {
    if (widget.totalAmount <= 0) {
      return _buildStatusMessage(
        'The booking amount is invalid. Contact the hall owner before making a payment.',
        isError: true,
      );
    }
    final methods = _availableMethods(config);
    if (methods.isEmpty) return _buildUnavailable();

    final selected = _selectedMethod(config)!;
    final normalizedId = _selectedMethodId;
    if (normalizedId != selected.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedMethodId != selected.id) {
          setState(() => _selectedMethodId = selected.id);
        }
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle('Choose a Payment Method', Icons.wallet_rounded),
              for (final method in methods)
                _buildMethodCard(
                  method,
                  selected: method.id == selected.id,
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        _buildSelectedAccount(selected),
        const SizedBox(height: 14),
        _buildPriceSummary(),
        const SizedBox(height: 14),
        _buildInstructions(selected),
        const SizedBox(height: 14),
        if (!_bookingCanRequestPayment)
          _buildStatusMessage(
            'This booking already has a payment request or a completed payment. Check My Bookings for the current status.',
            isError: true,
          )
        else ...[
          if (_showPaymentForm)
            _buildPaymentForm(selected)
          else
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () => setState(() {
                  _showPaymentForm = true;
                  _errorMessage = null;
                }),
                icon: const Icon(Icons.check_circle_outline_rounded),
                label: const Text('I Have Sent Payment'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _gold,
                  foregroundColor: _deepPurple,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                ),
              ),
            ),
        ],
        if (_errorMessage != null) ...[
          const SizedBox(height: 12),
          _buildStatusMessage(_errorMessage!, isError: true),
        ],
      ],
    );
  }

  Widget _buildBody() {
    return StreamBuilder<PaymentMethodsConfig>(
      stream: _methodsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildStatusMessage(
            'Could not load payment methods: ${snapshot.error}',
            isError: true,
          );
        }
        if (!snapshot.hasData) {
          return const Center(
            child: CircularProgressIndicator(color: _purple),
          );
        }

        final config = snapshot.data!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHero(),
            const SizedBox(height: 17),
            _buildBookingSummary(),
            const SizedBox(height: 14),
            _buildMethods(config),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _deepPurple,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Pay for Booking',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(17, 15, 17, 28),
              child: _buildBody(),
            ),
          ),
        ),
      ),
    );
  }
}
