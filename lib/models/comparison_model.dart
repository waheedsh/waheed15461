import 'package:cloud_firestore/cloud_firestore.dart';

class ComparisonModel {
  final String id;
  final String hallId;
  final String hallName;
  final String imageUrl;
  final String location;
  final String city;
  final int price;
  final int capacity;
  final double rating;
  final String description;

  ComparisonModel({
    required this.id,
    required this.hallId,
    required this.hallName,
    required this.imageUrl,
    required this.location,
    required this.city,
    required this.price,
    required this.capacity,
    required this.rating,
    required this.description,
  });

  factory ComparisonModel.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> document,
  ) {
    final data = document.data() ?? {};

    return ComparisonModel(
      id: document.id,
      hallId: (data['hallId'] ?? document.id).toString(),
      hallName: (data['hallName'] ?? 'Unknown Hall').toString(),
      imageUrl: (data['imageUrl'] ?? '').toString(),
      location: (data['location'] ?? '').toString(),
      city: (data['city'] ?? '').toString(),
      price: _toInt(data['price']),
      capacity: _toInt(data['capacity']),
      rating: _toDouble(data['rating']),
      description: (data['description'] ?? '').toString(),
    );
  }

  factory ComparisonModel.fromMap(
    Map<String, dynamic> data, {
    String id = '',
  }) {
    return ComparisonModel(
      id: id,
      hallId: (data['hallId'] ?? id).toString(),
      hallName: (data['hallName'] ?? 'Unknown Hall').toString(),
      imageUrl: (data['imageUrl'] ?? '').toString(),
      location: (data['location'] ?? '').toString(),
      city: (data['city'] ?? '').toString(),
      price: _toInt(data['price']),
      capacity: _toInt(data['capacity']),
      rating: _toDouble(data['rating']),
      description: (data['description'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'hallId': hallId,
      'hallName': hallName,
      'imageUrl': imageUrl,
      'location': location,
      'city': city,
      'price': price,
      'capacity': capacity,
      'rating': rating,
      'description': description,
    };
  }

  static int _toInt(dynamic value) {
    if (value is int) return value;
    if (value is double) return value.toInt();

    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  static double _toDouble(dynamic value) {
    if (value is double) return value;
    if (value is int) return value.toDouble();

    return double.tryParse(value?.toString() ?? '') ?? 0.0;
  }
}