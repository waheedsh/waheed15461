import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FavoriteService {
  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth =
      FirebaseAuth.instance;

  // ============================================================
  // CURRENT USER
  // ============================================================

  String? get currentUserId {
    return _auth.currentUser?.uid;
  }

  // ============================================================
  // FAVORITES COLLECTION
  //
  // Firestore:
  //
  // users
  //   └── userId
  //       └── favorites
  //           └── hallId
  //
  // ============================================================

  CollectionReference<Map<String, dynamic>>
      _favoritesCollection(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('favorites');
  }

  // ============================================================
  // CHECK FAVORITE
  // ============================================================

  Future<bool> isFavorite(
    String hallId,
  ) async {
    final userId = currentUserId;

    if (userId == null) {
      return false;
    }

    if (hallId.trim().isEmpty) {
      return false;
    }

    final document = await _favoritesCollection(
      userId,
    ).doc(hallId).get();

    return document.exists;
  }

  // ============================================================
  // ADD FAVORITE
  // ============================================================

  Future<void> addFavorite({
    required String hallId,
    required String hallName,
    String? imageUrl,
    String? location,
    String? city,
    int? price,
    int? capacity,
    double? rating,
  }) async {
    final userId = currentUserId;

    if (userId == null) {
      throw Exception(
        'Please login to add favorites.',
      );
    }

    if (hallId.trim().isEmpty) {
      throw Exception(
        'Invalid hall ID.',
      );
    }

    await _favoritesCollection(userId)
        .doc(hallId)
        .set({
      'hallId': hallId,
      'hallName': hallName,
      'imageUrl': imageUrl ?? '',
      'location': location ?? '',
      'city': city ?? '',
      'price': price ?? 0,
      'capacity': capacity ?? 0,
      'rating': rating ?? 0.0,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  // ============================================================
  // REMOVE FAVORITE
  // ============================================================

  Future<void> removeFavorite(
    String hallId,
  ) async {
    final userId = currentUserId;

    if (userId == null) {
      throw Exception(
        'Please login to remove favorites.',
      );
    }

    if (hallId.trim().isEmpty) {
      throw Exception(
        'Invalid hall ID.',
      );
    }

    await _favoritesCollection(userId)
        .doc(hallId)
        .delete();
  }

  // ============================================================
  // TOGGLE FAVORITE
  //
  // true  = added
  // false = removed
  // ============================================================

  Future<bool> toggleFavorite({
    required String hallId,
    required String hallName,
    String? imageUrl,
    String? location,
    String? city,
    int? price,
    int? capacity,
    double? rating,
  }) async {
    final favorite =
        await isFavorite(hallId);

    if (favorite) {
      await removeFavorite(hallId);
      return false;
    }

    await addFavorite(
      hallId: hallId,
      hallName: hallName,
      imageUrl: imageUrl,
      location: location,
      city: city,
      price: price,
      capacity: capacity,
      rating: rating,
    );

    return true;
  }

  // ============================================================
  // GET FAVORITES
  // ============================================================

  Future<List<Map<String, dynamic>>>
      getFavorites() async {
    final userId = currentUserId;

    if (userId == null) {
      return <Map<String, dynamic>>[];
    }

    final snapshot =
        await _favoritesCollection(userId)
            .orderBy(
              'createdAt',
              descending: true,
            )
            .get();

    return snapshot.docs.map((document) {
      final data = document.data();

      return {
        'id': document.id,
        ...data,
      };
    }).toList();
  }

  // ============================================================
  // FAVORITES STREAM
  // ============================================================

  Stream<List<Map<String, dynamic>>>
      favoritesStream() {
    final userId = currentUserId;

    if (userId == null) {
      return Stream.value(
        <Map<String, dynamic>>[],
      );
    }

    return _favoritesCollection(userId)
        .orderBy(
          'createdAt',
          descending: true,
        )
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((document) {
        final data = document.data();

        return {
          'id': document.id,
          ...data,
        };
      }).toList();
    });
  }

  // ============================================================
  // REMOVE ALL FAVORITES
  // ============================================================

  Future<void> removeAllFavorites() async {
    final userId = currentUserId;

    if (userId == null) {
      throw Exception(
        'Please login first.',
      );
    }

    final snapshot =
        await _favoritesCollection(userId)
            .get();

    final batch =
        _firestore.batch();

    for (final document
        in snapshot.docs) {
      batch.delete(
        document.reference,
      );
    }

    await batch.commit();
  }
}