import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PlatformCommissionAccountService {
  PlatformCommissionAccountService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  static const documentPath = 'platform_config/commission_account';

  DocumentReference<Map<String, dynamic>> get _document =>
      _firestore.doc(documentPath);

  Stream<DocumentSnapshot<Map<String, dynamic>>> watchAccount() =>
      _document.snapshots();

  Future<Map<String, dynamic>?> getAccount() async {
    final snapshot = await _document.get();
    return snapshot.data();
  }

  Future<void> saveAccount({
    required String accountHolderName,
    required String paymentMethod,
    required String accountNumber,
    required num commissionRate,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw StateError('Please log in again.');
    }
    await _document.set({
      'accountHolderName': accountHolderName.trim(),
      'paymentMethod': paymentMethod.trim(),
      'accountNumber': accountNumber.trim(),
      'commissionRate': commissionRate,
      'updatedAt': FieldValue.serverTimestamp(),
      'updatedBy': user.uid,
    }, SetOptions(merge: true));
  }
}
