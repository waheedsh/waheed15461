import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../services/hall_service.dart';

class HallVerificationScreen extends StatefulWidget {
  const HallVerificationScreen({super.key});

  @override
  State<HallVerificationScreen> createState() => _HallVerificationScreenState();
}

class _HallVerificationScreenState extends State<HallVerificationScreen> {
  static const _purple = Color(0xFF542080);
  static const _gold = Color(0xFFE7C46A);
  static const _sectionLabels = <String, String>{
    'basicInfo': 'Basic Information',
    'venueDetails': 'Venue Details & Facilities',
    'services': 'Services',
    'pricing': 'Pricing & Packages',
    'gallery': 'Gallery',
  };

  final HallService _hallService = HallService();
  final Set<String> _processing = {};

  Future<void> _review({
    required String hallId,
    required String sectionId,
    required String status,
  }) async {
    var reason = '';
    if (status != 'verified') {
      final controller = TextEditingController();
      final submittedReason = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            status == 'rejected' ? 'Reject section' : 'Request correction',
          ),
          content: TextField(
            controller: controller,
            autofocus: true,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Reason (required)',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, controller.text.trim()),
              child: const Text('Submit'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (submittedReason == null) return;
      if (submittedReason.isEmpty) {
        _message('A reason is required for this decision.', error: true);
        return;
      }
      reason = submittedReason;
    }

    final key = '$hallId:$sectionId';
    setState(() => _processing.add(key));
    try {
      await _hallService.reviewHallSection(
        hallId: hallId,
        sectionId: sectionId,
        status: status,
        reason: reason,
      );
      _message('${_sectionLabels[sectionId]} updated.');
    } catch (error) {
      _message('Could not update verification: $error', error: true);
    } finally {
      if (mounted) setState(() => _processing.remove(key));
    }
  }

  Future<void> _verifyComplete(String hallId) async {
    try {
      await _hallService.verifyCompleteHallProfile(hallId);
      _message('Complete hall profile verified.');
    } catch (error) {
      _message('Could not verify the complete profile: $error', error: true);
    }
  }

  void _message(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red.shade700 : _purple,
      ),
    );
  }

  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : {};

  String _statusLabel(String status) {
    switch (status) {
      case 'not_submitted':
        return 'Not Submitted';
      case 'pending_owner_confirmation':
        return 'Pending Owner Confirmation';
      case 'owner_confirmed':
        return 'Owner Confirmed';
      case 'admin_verification_pending':
        return 'Admin Verification Pending';
      case 'pending_reconfirmation':
        return 'Pending Reconfirmation';
      case 'needs_correction':
        return 'Needs Correction';
      case 'rejected':
        return 'Rejected';
      case 'verified':
        return 'Verified';
      default:
        return status;
    }
  }

  Widget _sectionSummary(String sectionId, Map<String, dynamic> profile) {
    if (sectionId == 'gallery') {
      final photos =
          profile['gallery'] is List ? profile['gallery'] as List : [];
      if (photos.isEmpty) return const Text('No photos submitted.');
      return Wrap(
        spacing: 10,
        runSpacing: 10,
        children: photos.map((photo) {
          final item = _map(photo);
          final url = (item['url'] ?? '').toString();
          return SizedBox(
            width: 170,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (url.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      url,
                      height: 100,
                      width: 170,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(
                        height: 100,
                        child: Center(child: Icon(Icons.broken_image_outlined)),
                      ),
                    ),
                  ),
                Text(
                  '${item['category'] ?? 'Photo'} • ${item['ownerApproved'] == true ? 'Owner approved' : 'Not owner approved'}',
                ),
              ],
            ),
          );
        }).toList(),
      );
    }

    if (sectionId == 'services') {
      final services = profile['serviceCatalog'] is List
          ? profile['serviceCatalog'] as List
          : [];
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
              'Legacy services: ${(profile['services'] as List? ?? []).join(', ')}'),
          for (final service in services)
            if (_map(service)['enabled'] == true)
              Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Text(
                  '• ${_map(service)['category']}: ${_map(service)['name']} '
                  '${_map(service)['ownerConfirmed'] == true ? '(Owner confirmed)' : '(not owner confirmed)'}'
                  '${(_map(service)['description'] ?? '').toString().isEmpty ? '' : ' — ${_map(service)['description']}'}'
                  '${(_map(service)['condition'] ?? '').toString().isEmpty ? '' : ' • ${_map(service)['condition']}'}',
                ),
              ),
        ],
      );
    }

    if (sectionId == 'pricing') {
      final pricing = _map(profile['pricing']);
      final entries = pricing.entries
          .where((entry) => entry.key != 'packages' && entry.value != null)
          .map((entry) => '${entry.key}: PKR ${entry.value}')
          .toList();
      final packages =
          pricing['packages'] is List ? pricing['packages'] as List : [];
      entries.addAll(packages.map((package) {
        final item = _map(package);
        return 'Package ${item['name']}: ${item['price'] ?? 'Quote'}';
      }));
      entries.add(
        'Cancellation policy: ${profile['cancellationPolicy'] ?? 'Not provided'}',
      );
      return Text(entries.join('\n'));
    }

    if (sectionId == 'venueDetails') {
      const fields = [
        'minimumCapacity',
        'maximumCapacity',
        'numberOfHalls',
        'indoorOutdoor',
        'parkingAvailable',
        'parkingCapacity',
        'airConditioning',
        'stageAvailable',
        'stageAvailabilityNote',
        'cateringAvailable',
        'cateringAvailabilityNote',
        'decorationAvailable',
        'openingHours',
      ];
      return Text(fields
          .map((field) => '$field: ${profile[field] ?? 'Not provided'}')
          .join('\n'));
    }
    return Text(
      [
        'Category: ${profile['category'] ?? ''}',
        'Address: ${profile['road'] ?? ''}, ${profile['area'] ?? ''}, ${profile['landmark'] ?? ''}',
        'City: ${profile['city'] ?? ''}',
        'Description: ${profile['description'] ?? ''}',
        'Phone numbers: ${(profile['phoneNumbers'] as List? ?? []).join(', ')}',
        'WhatsApp: ${profile['whatsappNumber'] ?? ''}',
        'Email: ${profile['email'] ?? ''}',
        'Maps/Plus Code: ${profile['plusCode'] ?? ''}',
      ].join('\n'),
    );
  }

  Widget _verificationCard(
    String hallId,
    String hallName,
    String sectionId,
    Map<String, dynamic> section,
    Map<String, dynamic> profile,
  ) {
    final status = (section['status'] ?? 'not_submitted').toString();
    final canReview = status == 'admin_verification_pending';
    final processing = _processing.contains('$hallId:$sectionId');
    final color = status == 'verified'
        ? Colors.green.shade700
        : status == 'rejected' || status == 'needs_correction'
            ? Colors.red.shade700
            : Colors.orange.shade800;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.deepPurple.shade50),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.apartment_rounded, color: _purple),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$hallName • ${_sectionLabels[sectionId]}',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Text(
                  _statusLabel(status),
                  style: TextStyle(color: color, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _sectionSummary(sectionId, {
              ...profile,
              'city': '',
              'description': '',
            }),
            if ((section['reason'] ?? '').toString().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Previous decision: ${section['reason']}',
                style: TextStyle(color: Colors.red.shade700),
              ),
            ],
            if (canReview) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: processing
                        ? null
                        : () => _review(
                              hallId: hallId,
                              sectionId: sectionId,
                              status: 'verified',
                            ),
                    icon: const Icon(Icons.verified_outlined),
                    label: const Text('Approve section'),
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                    ),
                  ),
                  OutlinedButton.icon(
                    onPressed: processing
                        ? null
                        : () => _review(
                              hallId: hallId,
                              sectionId: sectionId,
                              status: 'needs_correction',
                            ),
                    icon: const Icon(Icons.edit_note_rounded),
                    label: const Text('Request correction'),
                  ),
                  OutlinedButton.icon(
                    onPressed: processing
                        ? null
                        : () => _review(
                              hallId: hallId,
                              sectionId: sectionId,
                              status: 'rejected',
                            ),
                    icon: const Icon(Icons.block_outlined),
                    label: const Text('Reject'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Hall Verification',
          style: TextStyle(
            color: _purple,
            fontSize: 26,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Review Owner-confirmed information. Existing values are not trusted as verified until reviewed here.',
        ),
        const SizedBox(height: 16),
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('halls').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                    child: Text('Could not load halls: ${snapshot.error}'));
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final cards = <Widget>[];
              for (final document in snapshot.data!.docs) {
                final hall = document.data();
                final profile = _map(hall['profile']);
                final sections = _map(profile['verificationSections']);
                final pendingSections = _sectionLabels.keys.where((id) {
                  final status =
                      (_map(sections[id])['status'] ?? 'not_submitted')
                          .toString();
                  return status != 'not_submitted';
                }).toList();
                if (pendingSections.isEmpty) continue;
                final allPending = _sectionLabels.keys.every(
                  (id) =>
                      _map(sections[id])['status'] ==
                      'admin_verification_pending',
                );
                final hallName = (hall['name'] ?? 'Wedding Hall').toString();
                cards.add(
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (allPending)
                          Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton.icon(
                              onPressed: () => _verifyComplete(document.id),
                              icon: const Icon(Icons.verified_rounded),
                              label: const Text('Verify complete profile'),
                              style: FilledButton.styleFrom(
                                backgroundColor: _purple,
                                foregroundColor: _gold,
                              ),
                            ),
                          ),
                        for (final sectionId in pendingSections)
                          _verificationCard(
                            document.id,
                            hallName,
                            sectionId,
                            _map(sections[sectionId]),
                            {
                              ...hall,
                              ...profile,
                            },
                          ),
                      ],
                    ),
                  ),
                );
              }
              if (cards.isEmpty) {
                return const Center(
                  child:
                      Text('No hall sections have been submitted for review.'),
                );
              }
              return ListView(
                padding: const EdgeInsets.only(bottom: 24),
                children: cards,
              );
            },
          ),
        ),
      ],
    );
  }
}
