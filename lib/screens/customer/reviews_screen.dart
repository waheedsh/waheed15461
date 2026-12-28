import 'package:flutter/material.dart';

import '../../config/app_colors.dart';
import '../../models/review_model.dart';
import '../../services/review_service.dart';

class ReviewsScreen extends StatefulWidget {
  final String hallId;
  final String hallName;

  const ReviewsScreen({
    super.key,
    required this.hallId,
    required this.hallName,
  });

  @override
  State<ReviewsScreen> createState() => _ReviewsScreenState();
}

class _ReviewsScreenState extends State<ReviewsScreen> {
  final ReviewService _reviewService = ReviewService();

  ReviewModel? _myReview;

  @override
  void initState() {
    super.initState();
    _loadMyReview();
  }

  Future<void> _loadMyReview() async {
    // A review is linked to a booking ID.
    // The actual customer review flow will be connected
    // from Booking Details in the next step.
    //
    // We intentionally do not query with an empty booking ID.
    if (!mounted) return;

    setState(() {
      _myReview = null;
    });
  }

  String _formatDate(DateTime? date) {
    if (date == null) {
      return 'Recently';
    }

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();

    return '$day/$month/$year';
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F7FC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        title: const Text(
          'Reviews & Ratings',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: StreamBuilder<List<ReviewModel>>(
        stream: _reviewService.hallReviewsStream(
          widget.hallId,
        ),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return _buildErrorState();
          }

          if (snapshot.connectionState ==
                  ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final reviews =
              snapshot.data ?? <ReviewModel>[];

          return RefreshIndicator(
            onRefresh: () async {
              if (!mounted) return;

              setState(() {});
            },
            child: ListView(
              physics:
                  const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(20),
              children: [
                _buildHeader(reviews),
                const SizedBox(height: 20),
                _buildReviewNotice(),
                const SizedBox(height: 24),
                _buildReviewsSection(reviews),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(List<ReviewModel> reviews) {
    final average = reviews.isEmpty
        ? 0.0
        : reviews
                .map((review) => review.rating)
                .reduce((a, b) => a + b) /
            reviews.length;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Colors.grey.shade200,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          Text(
            widget.hallName,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment:
                MainAxisAlignment.center,
            children: [
              Text(
                average.toStringAsFixed(1),
                style: const TextStyle(
                  fontSize: 42,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment:
                    CrossAxisAlignment.start,
                children: [
                  _buildStars(
                    average,
                    size: 24,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${reviews.length} review${reviews.length == 1 ? '' : 's'}',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildReviewNotice() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(
          alpha: 0.07,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.primary.withValues(
            alpha: 0.12,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: AppColors.primary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Only customers with a completed booking can submit a review. You can review the hall from your completed booking details.',
              style: TextStyle(
                color: Colors.grey.shade700,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewsSection(
    List<ReviewModel> reviews,
  ) {
    if (reviews.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(
          vertical: 50,
          horizontal: 24,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: Colors.grey.shade200,
          ),
        ),
        child: Column(
          children: [
            Icon(
              Icons.rate_review_outlined,
              size: 60,
              color: AppColors.primary.withValues(
                alpha: 0.45,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'No Reviews Yet',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Be the first customer to share your experience.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.start,
      children: [
        const Text(
          'Customer Reviews',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 14),
        ...reviews.map(_buildReviewCard),
      ],
    );
  }

  Widget _buildReviewCard(
    ReviewModel review,
  ) {
    final isMine =
        _myReview?.id == review.id;

    return Container(
      margin: const EdgeInsets.only(
        bottom: 14,
      ),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.grey.shade200,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(
              alpha: 0.025,
            ),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment:
            CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor:
                    AppColors.primary.withValues(
                  alpha: 0.10,
                ),
                child: Text(
                  review.userName.isEmpty
                      ? 'C'
                      : review.userName[0]
                          .toUpperCase(),
                  style: TextStyle(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.userName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _formatDate(
                        review.createdAt,
                      ),
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
              if (isMine)
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'edit') {
                      _showEditDialog(review);
                    }

                    if (value == 'delete') {
                      _confirmDelete(review);
                    }
                  },
                  itemBuilder: (context) {
                    return const [
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(
                          'Edit Review',
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Delete Review',
                        ),
                      ),
                    ];
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          _buildStars(
            review.rating,
            size: 20,
          ),
          const SizedBox(height: 10),
          Text(
            review.review,
            style: TextStyle(
              color: Colors.grey.shade700,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStars(
    double rating, {
    double size = 22,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(
        5,
        (index) {
          final starNumber = index + 1;

          return Icon(
            rating >= starNumber
                ? Icons.star_rounded
                : Icons.star_border_rounded,
            size: size,
            color: Colors.amber.shade600,
          );
        },
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment:
              MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              size: 60,
              color: Colors.redAccent,
            ),
            const SizedBox(height: 16),
            const Text(
              'Unable to load reviews',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please check your internet connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditDialog(
    ReviewModel review,
  ) async {
    final controller = TextEditingController(
      text: review.review,
    );

    double rating = review.rating;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (
            context,
            setDialogState,
          ) {
            return AlertDialog(
              title: const Text(
                'Edit Review',
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildRatingSelector(
                    rating,
                    (value) {
                      setDialogState(() {
                        rating = value;
                      });
                    },
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: controller,
                    maxLines: 4,
                    decoration:
                        const InputDecoration(
                      hintText:
                          'Write your review...',
                      border:
                          OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(
                      dialogContext,
                    );
                  },
                  child: const Text(
                    'Cancel',
                  ),
                ),
                FilledButton(
                  onPressed: () async {
                    final text =
                        controller.text.trim();

                    if (text.length < 5) {
                      _showMessage(
                        'Review must contain at least 5 characters.',
                      );
                      return;
                    }

                    Navigator.pop(
                      dialogContext,
                    );

                    try {
                      await _reviewService
                          .updateReview(
                        reviewId: review.id,
                        hallId: widget.hallId,
                        rating: rating,
                        review: text,
                      );

                      if (!mounted) return;

                      _showMessage(
                        'Review updated successfully.',
                      );
                    } catch (error) {
                      if (!mounted) return;

                      _showMessage(
                        error
                            .toString()
                            .replaceFirst(
                              'Exception: ',
                              '',
                            ),
                      );
                    }
                  },
                  child: const Text(
                    'Update',
                  ),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();
  }

  Future<void> _confirmDelete(
    ReviewModel review,
  ) async {
    final confirmed =
        await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Delete Review?',
          ),
          content: const Text(
            'Are you sure you want to delete this review?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: const Text(
                'Cancel',
              ),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );
              },
              child: const Text(
                'Delete',
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    try {
      await _reviewService.deleteReview(
        reviewId: review.id,
        hallId: widget.hallId,
      );

      if (!mounted) return;

      _showMessage(
        'Review deleted successfully.',
      );
    } catch (error) {
      if (!mounted) return;

      _showMessage(
        error.toString().replaceFirst(
              'Exception: ',
              '',
            ),
      );
    }
  }

  Widget _buildRatingSelector(
    double rating,
    ValueChanged<double> onChanged,
  ) {
    return Row(
      mainAxisAlignment:
          MainAxisAlignment.center,
      children: List.generate(
        5,
        (index) {
          final value = index + 1;

          return IconButton(
            onPressed: () {
              onChanged(
                value.toDouble(),
              );
            },
            icon: Icon(
              rating >= value
                  ? Icons.star_rounded
                  : Icons.star_border_rounded,
              color: Colors.amber.shade600,
              size: 34,
            ),
          );
        },
      ),
    );
  }
}