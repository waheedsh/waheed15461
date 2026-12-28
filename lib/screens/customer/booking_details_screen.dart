import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/app_colors.dart';
import '../../models/booking_model.dart';
import '../../models/hall_model.dart';
import '../../models/payment_model.dart';
import '../../services/booking_service.dart';
import '../../services/chat_service.dart';
import '../../services/hall_service.dart';
import '../../services/payment_service.dart';
import '../../services/review_service.dart';
import '../../utils/hall_image_resolver.dart';
import '../../widgets/hall_image.dart';
import '../../widgets/whatsapp_icon.dart';
import '../chat_screen.dart';
import 'hall_details_screen.dart';
import 'reviews_screen.dart';

class BookingDetailsScreen extends StatefulWidget {
  final BookingModel booking;

  const BookingDetailsScreen({
    super.key,
    required this.booking,
  });

  @override
  State<BookingDetailsScreen> createState() => _BookingDetailsScreenState();
}

class _BookingDetailsScreenState extends State<BookingDetailsScreen> {
  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _richPurple = Color(0xFF542080);
  static const Color _luxuryGold = Color(0xFFE7C46A);
  static const Color _softLavender = Color(0xFFF7F1FC);

  final BookingService _bookingService = BookingService();
  final HallService _hallService = HallService();
  final PaymentService _paymentService = PaymentService();
  final ReviewService _reviewService = ReviewService();
  final ChatService _chatService = ChatService();

  late final Future<HallModel?> _hallFuture;
  late final Future<PaymentModel?> _paymentFuture;

  bool _isCancelling = false;
  bool _isReviewLoading = false;
  bool _hasReviewed = false;
  bool _checkingReview = false;
  bool _isOpeningWhatsApp = false;
  bool _isOpeningChat = false;

  @override
  void initState() {
    super.initState();

    _hallFuture = widget.booking.hallId.trim().isEmpty
        ? Future<HallModel?>.value()
        : _hallService.getHallById(widget.booking.hallId);
    _paymentFuture = widget.booking.paymentId?.trim().isNotEmpty == true
        ? _paymentService.getPaymentById(widget.booking.paymentId!)
        : _paymentService.getBookingPayment(
            widget.booking.bookingId,
            customerId: widget.booking.userId,
          );
    if (_canReview) {
      _checkExistingReview();
    }
  }

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'confirmed':
        return Colors.green;

      case 'pending':
        return Colors.orange;

      case 'cancelled':
      case 'canceled':
        return Colors.red;

      case 'rejected':
        return Colors.redAccent;

      case 'completed':
        return _richPurple;

      default:
        return _richPurple;
    }
  }

  IconData _statusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
      case 'confirmed':
        return Icons.check_circle_rounded;

      case 'pending':
        return Icons.hourglass_top_rounded;

      case 'cancelled':
      case 'canceled':
        return Icons.cancel_rounded;

      case 'rejected':
        return Icons.block_rounded;

      case 'completed':
        return Icons.done_all_rounded;

      default:
        return Icons.info_rounded;
    }
  }

  String _formatDate(DateTime date) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _formatPrice(int price) {
    return 'Rs. ${price.toString().replaceAllMapped(
          RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
          (match) => '${match[1]},',
        )}';
  }

  bool _canCancel() {
    final status = widget.booking.status.trim().toLowerCase();
    final paymentStatus = widget.booking.paymentStatus.trim().toLowerCase();

    return (status == 'pending' ||
            status == 'approved' ||
            status == 'confirmed') &&
        paymentStatus != 'paid' &&
        paymentStatus != 'pending verification';
  }

  bool get _canReview {
    return widget.booking.status.toLowerCase() == 'completed';
  }

  bool get _canContactOwner {
    return const {'approved', 'confirmed', 'completed'}
        .contains(widget.booking.status.trim().toLowerCase());
  }

  bool get _canChatWithOwner {
    return widget.booking.id.trim().isNotEmpty &&
        widget.booking.ownerId.trim().isNotEmpty &&
        widget.booking.hallId.trim().isNotEmpty;
  }

  bool _isPaid(String paymentStatus) {
    return const {'paid', 'success', 'completed'}
        .contains(paymentStatus.trim().toLowerCase());
  }

  bool _isPaymentSubmitted(String paymentStatus) {
    final normalized = paymentStatus.trim().toLowerCase();
    return normalized == 'pending verification' ||
        normalized == 'pending_verification' ||
        normalized == 'pending';
  }

  bool _stageCompleted(int stage, String paymentStatus) {
    final status = widget.booking.status.trim().toLowerCase();
    switch (stage) {
      case 0:
        return const {
          'approved',
          'confirmed',
          'completed',
          'rejected',
          'cancelled',
          'canceled',
        }.contains(status);
      case 1:
        return const {'approved', 'confirmed', 'completed'}.contains(status);
      case 2:
        return _isPaid(paymentStatus);
      case 3:
        return status == 'confirmed' || status == 'completed';
      default:
        return false;
    }
  }

  int? _currentStage(String paymentStatus) {
    final status = widget.booking.status.trim().toLowerCase();
    if (status == 'pending') return 0;
    if (status == 'rejected' || status == 'cancelled' || status == 'canceled') {
      return null;
    }
    if (status == 'approved') {
      if (_isPaymentSubmitted(paymentStatus)) return 2;
      if (_isPaid(paymentStatus)) return 3;
      return 1;
    }
    if (status == 'confirmed' || status == 'completed') return null;
    return 0;
  }

  Future<void> _checkExistingReview() async {
    if (_checkingReview) return;

    if (!mounted) return;

    setState(() {
      _checkingReview = true;
    });

    try {
      final hasReview = await _reviewService.hasReviewedBooking(
        widget.booking.bookingId,
      );

      if (!mounted) return;

      setState(() {
        _hasReviewed = hasReview;
      });
    } catch (_) {
      // Keep default false state if checking fails.
    } finally {
      if (mounted) {
        setState(() {
          _checkingReview = false;
        });
      }
    }
  }

  Future<void> _showCancelDialog() async {
    final shouldCancel = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: Text(
            'Cancel Booking?',
            style: TextStyle(
              fontWeight: FontWeight.w800,
            ),
          ),
          content: const Text(
            'Are you sure you want to cancel this booking? '
            'This action cannot be undone.',
            style: TextStyle(
              height: 1.5,
              color: AppColors.textMedium,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: const Text('No'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Yes, Cancel'),
            ),
          ],
        );
      },
    );

    if (shouldCancel == true) {
      await _cancelBooking();
    }
  }

  Future<void> _cancelBooking() async {
    if (_isCancelling) return;

    if (!mounted) return;

    setState(() {
      _isCancelling = true;
    });

    try {
      await _bookingService.cancelCustomerBooking(
        bookingId: widget.booking.id,
      );

      if (!mounted) return;

      await showDialog(
        context: context,
        builder: (dialogContext) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
            ),
            title: const Row(
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: Colors.green,
                  size: 30,
                ),
                SizedBox(width: 10),
                Text(
                  'Booking Cancelled',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            content: const Text(
              'Your booking has been cancelled successfully.',
              style: TextStyle(
                height: 1.5,
              ),
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: const Text('OK'),
              ),
            ],
          );
        },
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.toString().replaceFirst(
                  'Exception: ',
                  '',
                ),
          ),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isCancelling = false;
        });
      }
    }
  }

  Future<void> _openOwnerChat() async {
    if (_isOpeningChat) return;
    setState(() => _isOpeningChat = true);
    try {
      await _chatService.ensureCustomerChat(widget.booking);
      if (!mounted) return;
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => ChatScreen(
            chatId: widget.booking.id,
            hallName: widget.booking.hallName,
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        _showMessage(
          error.toString().replaceFirst('Bad state: ', ''),
        );
      }
    } finally {
      if (mounted) setState(() => _isOpeningChat = false);
    }
  }

  Future<void> _showContactOwner() async {
    final ownerId = widget.booking.ownerId.trim();
    if (!_canContactOwner || ownerId.isEmpty || _isOpeningWhatsApp) {
      if (ownerId.isEmpty) {
        _showMessage(
          'The hall owner has not added a WhatsApp contact number yet.',
        );
      }
      return;
    }

    setState(() => _isOpeningWhatsApp = true);
    try {
      late final String phoneNumber;
      try {
        phoneNumber = await _hallService.getOwnerWhatsappForBooking(
          widget.booking.bookingId,
        );
      } catch (error) {
        if (!mounted) return;
        _showMessage(
          'Could not load owner WhatsApp contact: '
          '${error.toString().replaceFirst('Exception: ', '')}',
        );
        return;
      }
      if (!mounted) return;

      late final String normalizedNumber;
      try {
        normalizedNumber = HallService.normalizeWhatsappNumber(phoneNumber);
      } on ArgumentError {
        _showMessage(
          'The hall owner has not added a WhatsApp contact number yet.',
        );
        return;
      }

      final message = [
        'Assalamualaikum! I hope you are doing well.',
        '',
        'I am contacting you regarding my wedding hall booking at ${widget.booking.hallName}. I have submitted my booking payment and would appreciate it if you could kindly check your account and verify the transaction.',
        '',
        'Booking Details:',
        '',
        '- Booking ID: ${widget.booking.bookingId}',
        '- Customer Name: ${widget.booking.customerName}',
        '- Wedding Hall: ${widget.booking.hallName}',
        '- Event Date: ${_formatDate(widget.booking.bookingDate)}',
        'I kindly request you to confirm once the payment has been successfully verified and update my booking status accordingly.',
        '',
        'Your cooperation and assistance would be greatly appreciated.',
        '',
        'Thank you for your time. Looking forward to your confirmation!',
        '',
        'Best Regards,',
        widget.booking.customerName,
      ].join('\n');
      final uri = Uri.https(
        'wa.me',
        '/${normalizedNumber.substring(1)}',
        {'text': message},
      );
      try {
        final opened = await launchUrl(
          uri,
          mode: LaunchMode.externalApplication,
        );
        if (!opened && mounted) {
          _showMessage(
            'Could not open WhatsApp. Install WhatsApp or try again from a browser.',
          );
        }
      } catch (_) {
        if (mounted) {
          _showMessage(
            'Could not open WhatsApp. Install WhatsApp or try again from a browser.',
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isOpeningWhatsApp = false);
    }
  }

  Future<void> _showReviewDialog() async {
    if (!_canReview) {
      _showMessage(
        'You can review only completed bookings.',
      );
      return;
    }

    if (_hasReviewed) {
      _showMessage(
        'You have already reviewed this booking.',
      );
      return;
    }

    double selectedRating = 5.0;

    final reviewController = TextEditingController();

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (
            context,
            setDialogState,
          ) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              title: const Text(
                'Rate Your Experience',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      widget.booking.hallName,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(
                        5,
                        (index) {
                          final value = index + 1;

                          return IconButton(
                            onPressed: () {
                              setDialogState(() {
                                selectedRating = value.toDouble();
                              });
                            },
                            icon: Icon(
                              selectedRating >= value
                                  ? Icons.star_rounded
                                  : Icons.star_border_rounded,
                              color: Colors.amber.shade600,
                              size: 38,
                            ),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${selectedRating.toInt()} / 5',
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: reviewController,
                      maxLines: 5,
                      maxLength: 500,
                      decoration: InputDecoration(
                        hintText: 'Write your experience...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: Colors.grey.shade300,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                            color: AppColors.primary,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: _isReviewLoading
                      ? null
                      : () {
                          Navigator.pop(
                            dialogContext,
                          );
                        },
                  child: const Text(
                    'Cancel',
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: _isReviewLoading
                      ? null
                      : () async {
                          final text = reviewController.text.trim();

                          if (text.isEmpty) {
                            _showMessage(
                              'Please write a review.',
                            );
                            return;
                          }

                          if (text.length < 5) {
                            _showMessage(
                              'Review must contain at least 5 characters.',
                            );
                            return;
                          }

                          setDialogState(() {
                            _isReviewLoading = true;
                          });

                          try {
                            await _reviewService.addReview(
                              hallId: widget.booking.hallId,
                              bookingId: widget.booking.bookingId,
                              rating: selectedRating,
                              review: text,
                            );

                            if (!mounted) return;

                            setState(() {
                              _hasReviewed = true;
                            });

                            if (!dialogContext.mounted) {
                              return;
                            }

                            Navigator.pop(dialogContext);

                            if (!mounted) return;

                            await _showReviewSuccessDialog();
                          } catch (e) {
                            if (!mounted) return;

                            setDialogState(() {
                              _isReviewLoading = false;
                            });

                            _showMessage(
                              e.toString().replaceFirst(
                                    'Exception: ',
                                    '',
                                  ),
                            );
                          }
                        },
                  icon: _isReviewLoading
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(
                          Icons.send_rounded,
                        ),
                  label: Text(
                    _isReviewLoading ? 'Submitting...' : 'Submit Review',
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    reviewController.dispose();
  }

  Future<void> _showReviewSuccessDialog() async {
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Row(
            children: [
              Icon(
                Icons.star_rounded,
                color: Colors.amber,
                size: 32,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Thank You!',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          content: const Text(
            'Your review has been submitted successfully. '
            'Thank you for sharing your experience.',
            style: TextStyle(
              height: 1.5,
            ),
          ),
          actions: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(dialogContext);
              },
              child: const Text('Done'),
            ),
          ],
        );
      },
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  void _openReviews() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReviewsScreen(
          hallId: widget.booking.hallId,
          hallName: widget.booking.hallName,
        ),
      ),
    );
  }

  Widget _infoCard({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _luxuryGold.withValues(alpha: 0.45),
        ),
        boxShadow: [
          BoxShadow(
            color: _deepPurple.withValues(alpha: 0.045),
            blurRadius: 14,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            height: 44,
            width: 44,
            decoration: BoxDecoration(
              color: _richPurple.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              color: _richPurple,
              size: 22,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textLight,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(
        left: 2,
        bottom: 10,
      ),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w900,
          color: _deepPurple,
        ),
      ),
    );
  }

  Widget _buildReviewSection() {
    if (!_canReview) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Reviews & Rating'),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: AppColors.border,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: 0.035,
                ),
                blurRadius: 12,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    height: 48,
                    width: 48,
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(
                        alpha: 0.12,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.star_rounded,
                      color: Colors.amber,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _hasReviewed
                              ? 'Review Submitted'
                              : 'Share Your Experience',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _hasReviewed
                              ? 'Thank you for reviewing this hall.'
                              : 'Tell other customers about your experience.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (_checkingReview)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: CircularProgressIndicator(),
                )
              else if (!_hasReviewed)
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: _showReviewDialog,
                    icon: const Icon(
                      Icons.star_rounded,
                    ),
                    label: const Text(
                      'Write a Review',
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          14,
                        ),
                      ),
                    ),
                  ),
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 13,
                    horizontal: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.check_circle_rounded,
                        color: Colors.green,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'You already reviewed this booking',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton.icon(
                  onPressed: _openReviews,
                  icon: const Icon(
                    Icons.rate_review_outlined,
                  ),
                  label: const Text(
                    'View All Reviews',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: BorderSide(
                      color: AppColors.primary.withValues(alpha: 0.4),
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
      ],
    );
  }

  Widget _buildBranding({required bool compact}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact) ...[
          SizedBox(
            width: 38,
            height: 26,
            child: Stack(
              children: [
                _weddingRing(left: 0),
                _weddingRing(left: 14),
              ],
            ),
          ),
          const SizedBox(width: 6),
        ],
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SMART WEDDING',
              style: TextStyle(
                color: Colors.white,
                fontSize: compact ? 10 : 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.35,
              ),
            ),
            if (!compact)
              const Text(
                'Wedding Hall Management',
                style: TextStyle(color: Colors.white70, fontSize: 8),
              ),
          ],
        ),
      ],
    );
  }

  Widget _weddingRing({required double left}) {
    return Positioned(
      left: left,
      top: 2,
      child: Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: _luxuryGold, width: 2.2),
        ),
      ),
    );
  }

  Widget _buildBookingHero(HallModel? hall) {
    final booking = widget.booking;
    final imageUrl = resolveHallImage(
      booking.hallName,
      imageUrl: hall?.imageUrl,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 480;
        final pixelRatio = MediaQuery.devicePixelRatioOf(context);

        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _luxuryGold.withValues(alpha: 0.75)),
            boxShadow: [
              BoxShadow(
                color: _deepPurple.withValues(alpha: 0.14),
                blurRadius: 18,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(21),
            child: SizedBox(
              height: compact ? 178 : 164,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  HallImage(
                    imageUrl: imageUrl,
                    cacheWidth: (constraints.maxWidth * pixelRatio).round(),
                    cacheHeight: (164 * pixelRatio).round(),
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          _deepPurple,
                          Color(0xF22D084B),
                          Color(0xBD2D084B),
                          Color(0x182D084B),
                        ],
                        stops: [0, 0.47, 0.7, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    top: 14,
                    right: 14,
                    child: _bookingStatusBadge(booking.status),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      compact ? 14 : 22,
                      compact ? 44 : 20,
                      compact ? 14 : 22,
                      18,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: compact ? 46 : 58,
                          height: compact ? 46 : 58,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: _luxuryGold.withValues(alpha: 0.8),
                            ),
                          ),
                          child: Icon(
                            Icons.event_available_rounded,
                            color: _luxuryGold,
                            size: compact ? 25 : 31,
                          ),
                        ),
                        SizedBox(width: compact ? 10 : 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Text(
                                'YOUR BOOKING',
                                style: TextStyle(
                                  color: _luxuryGold,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.8,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                booking.hallName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: compact ? 17 : 22,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 5),
                              SelectableText(
                                'Booking ID: ${booking.bookingId}',
                                maxLines: 1,
                                style: const TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _bookingStatusBadge(String status) {
    final statusColor = _statusColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: _softLavender,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _luxuryGold, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_statusIcon(status), color: statusColor, size: 15),
          const SizedBox(width: 5),
          Text(
            status,
            style: TextStyle(
              color: statusColor,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusTracker(String paymentStatus) {
    const labels = ['Pending', 'Approved', 'Payment', 'Confirmed'];
    const icons = [
      Icons.hourglass_top_rounded,
      Icons.check_rounded,
      Icons.credit_card_rounded,
      Icons.event_available_rounded,
    ];
    final currentStage = _currentStage(paymentStatus);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _luxuryGold.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: _deepPurple.withValues(alpha: 0.055),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.layers_rounded, color: _richPurple, size: 22),
              const SizedBox(width: 9),
              const Text(
                'Booking Status',
                style: TextStyle(
                  color: _deepPurple,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Spacer(),
              _bookingStatusBadge(widget.booking.status),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: List.generate(labels.length, (index) {
              final completed = _stageCompleted(index, paymentStatus);
              final active = currentStage == index;
              final color = completed
                  ? _richPurple
                  : active
                      ? _luxuryGold
                      : Colors.grey.shade300;

              return Expanded(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 3,
                            color: index > 0 &&
                                    _stageCompleted(index - 1, paymentStatus)
                                ? _luxuryGold
                                : Colors.grey.shade300,
                          ),
                        ),
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: completed
                                ? _richPurple
                                : active
                                    ? _luxuryGold
                                    : Colors.white,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: color,
                              width: 2,
                            ),
                          ),
                          child: Icon(
                            completed ? Icons.check_rounded : icons[index],
                            size: 18,
                            color: completed
                                ? Colors.white
                                : active
                                    ? _deepPurple
                                    : Colors.grey.shade500,
                          ),
                        ),
                        Expanded(
                          child: Container(
                            height: 3,
                            color: _stageCompleted(index, paymentStatus)
                                ? _luxuryGold
                                : Colors.grey.shade300,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 7),
                    Text(
                      labels[index],
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: active || completed
                            ? _deepPurple
                            : AppColors.textMedium,
                        fontSize: 11,
                        fontWeight: active || completed
                            ? FontWeight.w800
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          Text(
            _bookingStatusMessage(widget.booking.status),
            style: const TextStyle(
              color: AppColors.textMedium,
              fontSize: 12,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  String _bookingStatusMessage(String status) {
    switch (status.trim().toLowerCase()) {
      case 'pending':
        return 'Waiting for owner approval.';
      case 'approved':
        return 'Your booking has been approved.';
      case 'rejected':
        return 'Your booking request was rejected.';
      case 'cancelled':
      case 'canceled':
        return 'This booking has been cancelled.';
      case 'completed':
        return 'Your event booking is completed.';
      case 'confirmed':
        return 'Your booking is confirmed.';
      default:
        return 'Current booking status: $status.';
    }
  }

  Widget _buildSectionPanel({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _luxuryGold.withValues(alpha: 0.42)),
        boxShadow: [
          BoxShadow(
            color: _deepPurple.withValues(alpha: 0.055),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [_richPurple, _deepPurple],
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: _luxuryGold, size: 21),
                const SizedBox(width: 9),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(children: children),
          ),
        ],
      ),
    );
  }

  Widget _panelRow({
    required IconData icon,
    required String title,
    required String value,
    Color? valueColor,
    bool last = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: BoxDecoration(
        border: last
            ? null
            : Border(
                bottom: BorderSide(color: Colors.grey.shade200),
              ),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: _richPurple.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: _richPurple, size: 18),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.textMedium,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value.isEmpty ? 'Not provided' : value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: valueColor ?? AppColors.textDark,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerPanel() {
    return _buildSectionPanel(
      title: 'Customer Information',
      icon: Icons.person_rounded,
      children: [
        _panelRow(
          icon: Icons.person_outline_rounded,
          title: 'Name',
          value: widget.booking.customerName,
        ),
        _panelRow(
          icon: Icons.email_outlined,
          title: 'Email',
          value: widget.booking.customerEmail,
        ),
        _panelRow(
          icon: Icons.phone_outlined,
          title: 'Phone Number',
          value: widget.booking.phone,
          last: true,
        ),
      ],
    );
  }

  Widget _buildPaymentPanel({
    required PaymentModel? payment,
    required bool loading,
    required Object? error,
  }) {
    final method = payment?.paymentMethod.trim() ?? '';
    final children = <Widget>[
      _panelRow(
        icon: Icons.inventory_2_outlined,
        title: 'Selected Package',
        value: widget.booking.packageName,
      ),
      _panelRow(
        icon: Icons.payments_outlined,
        title: 'Total Price',
        value: _formatPrice(widget.booking.totalPrice),
        valueColor: _richPurple,
      ),
      _panelRow(
        icon: Icons.credit_card_rounded,
        title: 'Payment Status',
        value: widget.booking.paymentStatus,
        valueColor: _statusColor(widget.booking.paymentStatus),
        last: method.isEmpty && !loading && error == null,
      ),
    ];

    if (method.isNotEmpty) {
      children.add(
        _panelRow(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Payment Method',
          value: method,
          last: true,
        ),
      );
    } else if (error != null) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 10),
          child: Text(
            'Payment method could not be loaded.',
            style: TextStyle(color: Colors.red.shade700, fontSize: 11),
          ),
        ),
      );
    } else if (loading) {
      children.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: LinearProgressIndicator(
            minHeight: 2,
            color: _richPurple,
          ),
        ),
      );
    }

    return _buildSectionPanel(
      title: 'Package & Payment',
      icon: Icons.layers_rounded,
      children: children,
    );
  }

  Widget _buildHallInformation({
    required HallModel? hall,
    required bool loading,
    required Object? error,
  }) {
    final booking = widget.booking;
    final location = hall == null
        ? ''
        : [hall.location.trim(), hall.city.trim()]
            .where((part) => part.isNotEmpty)
            .join(', ');
    final imageUrl = resolveHallImage(
      booking.hallName,
      imageUrl: hall?.imageUrl,
    );

    return _buildSectionPanel(
      title: 'Hall Information',
      icon: Icons.apartment_rounded,
      children: [
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: Text(
              'Could not load the latest hall details. Saved booking information is shown where available.',
              style: TextStyle(color: Colors.red.shade700, fontSize: 12),
            ),
          )
        else if (loading)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: LinearProgressIndicator(
              minHeight: 2,
              color: _richPurple,
            ),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 600;
            final image = ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: SizedBox(
                width: compact ? double.infinity : 190,
                height: compact ? 160 : 132,
                child: HallImage(
                  imageUrl: imageUrl,
                  cacheWidth: compact
                      ? (constraints.maxWidth *
                              MediaQuery.devicePixelRatioOf(context))
                          .round()
                      : 380,
                  cacheHeight:
                      (132 * MediaQuery.devicePixelRatioOf(context)).round(),
                ),
              ),
            );
            final details = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hall?.name ?? booking.hallName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _deepPurple,
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 7),
                _hallFact(
                  Icons.location_on_rounded,
                  location.isEmpty
                      ? loading
                          ? 'Loading address...'
                          : 'Address not available'
                      : location,
                ),
                const SizedBox(height: 7),
                _hallFact(
                  Icons.groups_rounded,
                  hall == null
                      ? loading
                          ? 'Loading capacity...'
                          : 'Capacity not available'
                      : '${hall.capacity} Guests',
                ),
                const SizedBox(height: 7),
                _hallFact(
                  Icons.star_rounded,
                  hall == null
                      ? loading
                          ? 'Loading rating...'
                          : 'Rating not available'
                      : '${hall.rating.toStringAsFixed(1)} Rating',
                  color: _luxuryGold,
                ),
              ],
            );
            final button = OutlinedButton.icon(
              onPressed: booking.hallId.trim().isEmpty
                  ? null
                  : () => _openHallDetails(hall),
              icon: const Icon(Icons.photo_library_outlined, size: 17),
              label: const Text('View Hall'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _richPurple,
                side: const BorderSide(color: _richPurple),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
              ),
            );

            if (compact) {
              return Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    image,
                    const SizedBox(height: 14),
                    details,
                    const SizedBox(height: 12),
                    Align(alignment: Alignment.centerRight, child: button),
                  ],
                ),
              );
            }

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  image,
                  const SizedBox(width: 16),
                  Expanded(child: details),
                  const SizedBox(width: 12),
                  button,
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _hallFact(IconData icon, String label, {Color color = _richPurple}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 16),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            label,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.textMedium,
              fontSize: 12,
              height: 1.3,
            ),
          ),
        ),
      ],
    );
  }

  void _openHallDetails(HallModel? hall) {
    final booking = widget.booking;
    final imageUrl = resolveHallImage(
      booking.hallName,
      imageUrl: hall?.imageUrl,
    );
    final hallLocation = hall == null
        ? ''
        : [hall.location.trim(), hall.city.trim()]
            .where((part) => part.isNotEmpty)
            .join(', ');
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => HallDetailsScreen(
          hallId: booking.hallId,
          hallName: hall?.name ?? booking.hallName,
          imageUrl: imageUrl,
          location: hallLocation,
          price: hall == null ? booking.hallPrice : _formatPrice(hall.price),
          capacity: hall?.capacity.toString() ?? '',
          rating: hall?.rating.toStringAsFixed(1) ?? '',
        ),
      ),
    );
  }

  Widget _buildImportantNote() {
    final status = widget.booking.status.trim().toLowerCase();
    final statusColor = _statusColor(widget.booking.status);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: statusColor.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            status == 'pending'
                ? Icons.info_outline_rounded
                : _statusIcon(widget.booking.status),
            color: statusColor,
            size: 22,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Important Note',
                  style: TextStyle(
                    color: _deepPurple,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _bookingStatusMessage(widget.booking.status),
                  style: const TextStyle(
                    color: AppColors.textMedium,
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    final buttons = <Widget>[
      if (_canChatWithOwner)
        ElevatedButton.icon(
          onPressed: _isOpeningChat ? null : _openOwnerChat,
          icon: _isOpeningChat
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _luxuryGold,
                  ),
                )
              : const Icon(Icons.chat_bubble_outline_rounded),
          label: Text(_isOpeningChat ? 'Opening chat...' : 'Chat with Owner'),
          style: ElevatedButton.styleFrom(
            backgroundColor: _deepPurple,
            foregroundColor: Colors.white,
            disabledBackgroundColor: _deepPurple.withValues(alpha: .5),
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
        ),
      if (_canContactOwner)
        ElevatedButton.icon(
          onPressed: _isOpeningWhatsApp ? null : _showContactOwner,
          icon: const WhatsAppIcon(),
          label: const Text('Contact Owner on WhatsApp'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF168A5B),
            foregroundColor: Colors.white,
            disabledBackgroundColor:
                const Color(0xFF168A5B).withValues(alpha: .5),
            disabledForegroundColor: Colors.white70,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
        ),
      if (_canCancel())
        OutlinedButton.icon(
          onPressed: _isCancelling ? null : _showCancelDialog,
          icon: _isCancelling
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.red,
                  ),
                )
              : const Icon(Icons.cancel_outlined),
          label: Text(_isCancelling ? 'Cancelling...' : 'Cancel Booking'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red.shade700,
            side: BorderSide(color: Colors.red.shade400),
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
          ),
        ),
    ];

    if (buttons.isEmpty) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 520) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var index = 0; index < buttons.length; index++) ...[
                if (index > 0) const SizedBox(height: 10),
                buttons[index],
              ],
            ],
          );
        }

        return Row(
          children: [
            for (var index = 0; index < buttons.length; index++) ...[
              if (index > 0) const SizedBox(width: 12),
              Expanded(child: buttons[index]),
            ],
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;

    return FutureBuilder<HallModel?>(
      future: _hallFuture,
      builder: (context, hallSnapshot) {
        return FutureBuilder<PaymentModel?>(
          future: _paymentFuture,
          builder: (context, paymentSnapshot) {
            final paymentStatus =
                paymentSnapshot.data?.paymentStatus ?? booking.paymentStatus;
            final screenWidth = MediaQuery.sizeOf(context).width;

            return Scaffold(
              backgroundColor: _softLavender,
              appBar: AppBar(
                title: Text(
                  'Booking Details',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: screenWidth < 380 ? 16 : 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                backgroundColor: _deepPurple,
                foregroundColor: Colors.white,
                elevation: 0,
                flexibleSpace: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [_deepPurple, _richPurple],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                  ),
                ),
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(2),
                  child: Container(
                    height: 2,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Color(0x00E7C46A),
                          _luxuryGold,
                          Color(0x00E7C46A),
                        ],
                      ),
                    ),
                  ),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: _buildBranding(compact: screenWidth < 430),
                  ),
                ],
              ),
              body: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildBookingHero(hallSnapshot.data),
                          const SizedBox(height: 18),
                          _buildStatusTracker(paymentStatus),
                          const SizedBox(height: 20),
                          _sectionTitle('Event Information'),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final columns = constraints.maxWidth >= 800
                                  ? 3
                                  : constraints.maxWidth >= 540
                                      ? 2
                                      : 1;
                              final spacing = 12.0;
                              final itemWidth = columns == 1
                                  ? constraints.maxWidth
                                  : (constraints.maxWidth -
                                          spacing * (columns - 1)) /
                                      columns;
                              final cards = [
                                _infoCard(
                                  icon: Icons.calendar_month_rounded,
                                  title: 'Event Date',
                                  value: _formatDate(booking.bookingDate),
                                ),
                                _infoCard(
                                  icon: Icons.celebration_rounded,
                                  title: 'Event Type',
                                  value: booking.eventType,
                                ),
                                if (booking.eventTime.isNotEmpty)
                                  _infoCard(
                                    icon: Icons.schedule_rounded,
                                    title: 'Preferred Event Time',
                                    value: booking.eventTime,
                                  ),
                                _infoCard(
                                  icon: Icons.groups_rounded,
                                  title: 'Guests',
                                  value: '${booking.guests} Guests',
                                ),
                              ];

                              return Wrap(
                                spacing: spacing,
                                runSpacing: spacing,
                                children: [
                                  for (final card in cards)
                                    SizedBox(width: itemWidth, child: card),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 20),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              if (constraints.maxWidth < 760) {
                                return Column(
                                  children: [
                                    _buildCustomerPanel(),
                                    const SizedBox(height: 14),
                                    _buildPaymentPanel(
                                      payment: paymentSnapshot.data,
                                      loading:
                                          paymentSnapshot.connectionState ==
                                              ConnectionState.waiting,
                                      error: paymentSnapshot.error,
                                    ),
                                  ],
                                );
                              }

                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: _buildCustomerPanel()),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: _buildPaymentPanel(
                                      payment: paymentSnapshot.data,
                                      loading:
                                          paymentSnapshot.connectionState ==
                                              ConnectionState.waiting,
                                      error: paymentSnapshot.error,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 20),
                          _buildHallInformation(
                            hall: hallSnapshot.data,
                            loading: hallSnapshot.connectionState ==
                                ConnectionState.waiting,
                            error: hallSnapshot.error,
                          ),
                          const SizedBox(height: 16),
                          _buildImportantNote(),
                          const SizedBox(height: 14),
                          _buildActionButtons(),
                          const SizedBox(height: 18),
                          _buildReviewSection(),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
