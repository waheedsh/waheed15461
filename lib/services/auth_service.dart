import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  static String? validateRegistrationEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Please enter your email address.';
    }

    if (email.length > 254) {
      return 'Email address is too long.';
    }

    if (RegExp(r'\s').hasMatch(email)) {
      return 'Email addresses cannot contain spaces.';
    }

    final emailRegex = RegExp(
      r"^[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+(?:\.[A-Za-z0-9!#$%&'*+/=?^_`{|}~-]+)*@"
      r'(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+'
      r'[A-Za-z]{2,63}$',
    );

    if (!emailRegex.hasMatch(email)) {
      return 'Please enter a valid email address.';
    }

    final localPart = email.substring(0, email.lastIndexOf('@'));
    if (localPart.length > 64) {
      return 'Please enter a valid email address.';
    }

    return null;
  }

  static const Set<String> _adminNotificationPreferenceKeys = {
    'bookingNew',
    'bookingConfirmed',
    'bookingCancelled',
    'paymentSuccess',
    'paymentPending',
    'paymentFailed',
    'customerRegistration',
    'ownerRegistration',
    'hallSubmission',
    'hallApproval',
    'hallRejection',
    'reviewNew',
    'reviewFeedback',
    'systemAlerts',
    'applicationUpdates',
  };

  // ============================================================
  // CURRENT FIREBASE USER
  // ============================================================

  User? get currentFirebaseUser => _auth.currentUser;

  // ============================================================
  // GET CURRENT USER PROFILE
  // ============================================================

  Future<UserModel?> getCurrentUserProfile() async {
    final uid = _auth.currentUser?.uid;

    if (uid == null) {
      return null;
    }

    final doc = await _firestore.collection('users').doc(uid).get();

    if (!doc.exists || doc.data() == null) {
      return null;
    }

    return UserModel.fromMap(
      doc.data()!,
      uid,
    );
  }

  Future<Map<String, dynamic>> getAdminSettingsData() async {
    final document = await _getAdminProfileDocument();
    return document.data()!;
  }

  Future<void> updateAdminProfile({
    required String name,
    required String phone,
  }) async {
    final normalizedName = name.trim();
    if (normalizedName.length < 2) {
      throw ArgumentError('Enter a name with at least two characters.');
    }

    final document = await _getAdminProfileDocument();
    await document.reference.update({
      'name': normalizedName,
      'phone': phone.trim(),
    });
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Please log in again.');
    }

    final email = user.email;
    if (email == null || email.isEmpty) {
      throw StateError('This account does not have a password-based email.');
    }
    if (!user.providerData
        .any((provider) => provider.providerId == 'password')) {
      throw StateError(
        'Password changes are unavailable for this sign-in provider.',
      );
    }
    if (newPassword.length < 8) {
      throw ArgumentError('The new password must be at least 8 characters.');
    }

    final credential = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  Future<void> saveAdminNotificationPreferences(
    Map<String, bool> preferences,
  ) async {
    if (preferences.keys.any(
      (key) => !_adminNotificationPreferenceKeys.contains(key),
    )) {
      throw ArgumentError('An unsupported notification preference was given.');
    }

    final document = await _getAdminProfileDocument();
    await document.reference.set(
      {'notificationPreferences': preferences},
      SetOptions(merge: true),
    );
  }

  Future<void> changeAdminPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _getAdminProfileDocument();
    final user = _auth.currentUser!;
    final email = user.email;

    if (email == null || email.isEmpty) {
      throw StateError('This account does not have a password-based email.');
    }
    if (!user.providerData
        .any((provider) => provider.providerId == 'password')) {
      throw StateError(
        'Password changes are unavailable for this sign-in provider.',
      );
    }
    if (newPassword.length < 8) {
      throw ArgumentError('The new password must be at least 8 characters.');
    }

    final credential = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
    await user.updatePassword(newPassword);
  }

  Future<void> changeAdminEmail({
    required String currentPassword,
    required String newEmail,
  }) async {
    await _getAdminProfileDocument();
    final user = _auth.currentUser!;
    final currentEmail = user.email;
    final normalizedNewEmail = newEmail.trim();

    if (currentEmail == null || currentEmail.isEmpty) {
      throw StateError('This account does not have an email address.');
    }
    if (!user.providerData
        .any((provider) => provider.providerId == 'password')) {
      throw StateError(
        'Email changes are unavailable for this sign-in provider.',
      );
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(normalizedNewEmail)) {
      throw ArgumentError('Enter a valid new email address.');
    }
    if (currentEmail.toLowerCase() == normalizedNewEmail.toLowerCase()) {
      throw ArgumentError('The new email must differ from the current email.');
    }

    final credential = EmailAuthProvider.credential(
      email: currentEmail,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
    await user.verifyBeforeUpdateEmail(normalizedNewEmail);
  }

  Future<String> refreshAdminEmail() async {
    final document = await _getAdminProfileDocument();
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Please log in again.');
    }

    await user.reload();
    final refreshedUser = _auth.currentUser;
    final email = refreshedUser?.email;
    if (email == null || email.isEmpty) {
      throw StateError('The authenticated account does not have an email.');
    }

    if (document.data()?['email'] != email) {
      await document.reference.update({'email': email});
    }
    return email;
  }

  Future<DocumentSnapshot<Map<String, dynamic>>>
      _getAdminProfileDocument() async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Please log in again.');
    }

    final document = await _firestore.collection('users').doc(user.uid).get();
    if (!document.exists ||
        document.data()?['role']?.toString().trim().toLowerCase() != 'admin') {
      throw StateError('Access denied. Admin only.');
    }
    return document;
  }

  // ============================================================
  // REGISTER CUSTOMER / HALL OWNER
  // ============================================================

  Future<UserModel> register({
    required String name,
    required String email,
    required String phone,
    required String password,
    required String role,
  }) async {
    // Only these two roles can be created through registration.
    if (role != 'customer' && role != 'hallOwner') {
      throw FirebaseAuthException(
        code: 'invalid-role',
        message: 'Only Customer and Hall Owner accounts can be registered.',
      );
    }

    final normalizedEmail = email.trim();
    final emailError = validateRegistrationEmail(normalizedEmail);
    if (emailError != null) {
      throw ArgumentError.value(email, 'email', emailError);
    }

    final result = await _auth.createUserWithEmailAndPassword(
      email: normalizedEmail,
      password: password.trim(),
    );

    final firebaseUser = result.user;

    if (firebaseUser == null) {
      throw FirebaseAuthException(
        code: 'registration-failed',
        message: 'Account could not be created.',
      );
    }

    final user = UserModel(
      id: firebaseUser.uid,
      name: name.trim(),
      email: normalizedEmail,
      phone: phone.trim(),
      role: role,
      createdAt: DateTime.now(),
    );

    await _firestore
        .collection('users')
        .doc(firebaseUser.uid)
        .set(user.toMap());

    return user;
  }

  // ============================================================
  // LOGIN
  // ============================================================

  Future<UserModel> login({
    required String email,
    required String password,
  }) async {
    final result = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password.trim(),
    );

    final firebaseUser = result.user;

    if (firebaseUser == null) {
      throw FirebaseAuthException(
        code: 'login-failed',
        message: 'Login failed. Please try again.',
      );
    }

    final doc =
        await _firestore.collection('users').doc(firebaseUser.uid).get();

    if (!doc.exists || doc.data() == null) {
      // Sign out because the Firebase account exists
      // but its application profile is missing.
      await _auth.signOut();

      throw FirebaseAuthException(
        code: 'profile-not-found',
        message: 'Your user profile could not be found.',
      );
    }

    final user = UserModel.fromMap(
      doc.data()!,
      firebaseUser.uid,
    );

    // Make sure the role is valid.
    if (!_isValidRole(user.role)) {
      await _auth.signOut();

      throw FirebaseAuthException(
        code: 'invalid-role',
        message: 'Your account has an invalid user role.',
      );
    }

    return user;
  }

  // ============================================================
  // ROLE CHECK
  // ============================================================

  bool _isValidRole(String role) {
    return role == 'customer' || role == 'hallOwner' || role == 'admin';
  }

  // ============================================================
  // PASSWORD RESET
  // ============================================================

  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(
      email: email.trim(),
    );
  }

  // ============================================================
  // ADMIN EMAIL VERIFICATION
  // ============================================================

  Future<bool> isAdminEmailVerified() async {
    await _getAdminProfileDocument();

    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Please log in again.');
    }

    await user.reload();

    final refreshedUser = _auth.currentUser;
    return refreshedUser?.emailVerified ?? false;
  }

  Future<void> sendAdminEmailVerification() async {
    await _getAdminProfileDocument();

    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Please log in again.');
    }

    await user.reload();
    final refreshedUser = _auth.currentUser;
    if (refreshedUser == null) {
      throw StateError('Please log in again.');
    }

    if (refreshedUser.emailVerified) {
      throw StateError('Your email is already verified.');
    }

    if (refreshedUser.email == null || refreshedUser.email!.isEmpty) {
      throw StateError('This account does not have an email address.');
    }

    await refreshedUser.sendEmailVerification();
  }

  // ============================================================
  // LOGOUT
  // ============================================================

  Future<void> logout() async {
    await _auth.signOut();
  }
}
