import 'package:firebase_auth/firebase_auth.dart';

import '../models/comparison_model.dart';
import 'hall_service.dart';

class ComparisonService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final HallService _hallService = HallService();

  static const int maxComparisonHalls = 3;

  final List<ComparisonModel> _selectedHalls = [];

  String? get currentUserId => _auth.currentUser?.uid;

  List<ComparisonModel> get selectedHalls {
    return List.unmodifiable(_selectedHalls);
  }

  bool isSelected(String hallId) {
    return _selectedHalls.any(
      (hall) => hall.hallId == hallId,
    );
  }

  bool get canAddMore {
    return _selectedHalls.length < maxComparisonHalls;
  }

  Future<bool> addHall(String hallId) async {
    if (hallId.trim().isEmpty) {
      throw Exception('Invalid hall ID.');
    }

    if (isSelected(hallId)) {
      return false;
    }

    if (!canAddMore) {
      throw Exception(
        'You can compare maximum $maxComparisonHalls halls.',
      );
    }

    final hall = await _hallService.getHallById(hallId);

    if (hall == null) {
      throw Exception('Hall not found.');
    }

    final comparisonHall = ComparisonModel(
      id: hall.id,
      hallId: hall.id,
      hallName: hall.name,
      imageUrl: hall.imageUrl,
      location: hall.location,
      city: hall.city,
      price: hall.price,
      capacity: hall.capacity,
      rating: hall.rating,
      description: hall.description,
    );

    _selectedHalls.add(comparisonHall);

    return true;
  }

  void removeHall(String hallId) {
    _selectedHalls.removeWhere(
      (hall) => hall.hallId == hallId,
    );
  }

  void clearAll() {
    _selectedHalls.clear();
  }

  ComparisonModel? getHall(String hallId) {
    for (final hall in _selectedHalls) {
      if (hall.hallId == hallId) {
        return hall;
      }
    }

    return null;
  }
}