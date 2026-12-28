import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/user_service.dart';

class OwnerProfileScreen extends StatefulWidget {
  const OwnerProfileScreen({super.key});

  @override
  State<OwnerProfileScreen> createState() => _OwnerProfileScreenState();
}

class _OwnerProfileScreenState extends State<OwnerProfileScreen> {
  static const _darkPurple = Color(0xFF2D084B);
  static const _royalPurple = Color(0xFF542080);
  static const _gold = Color(0xFFE7C46A);
  static const _lightPurple = Color(0xFFF1E9FA);
  static const _background = Color(0xFFF8F6FA);

  final AuthService _authService = AuthService();
  final UserService _userService = UserService();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  UserModel? _profile;
  String _savedName = '';
  String _savedPhone = '';
  String _email = '';
  String _role = '';
  String? _photoUrl;
  String? _errorMessage;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final profile = await _authService.getCurrentUserProfile();
      if (profile == null) {
        throw StateError('No profile is available for this account.');
      }

      if (!mounted) return;

      final firebaseUser = _authService.currentFirebaseUser;
      final email = profile.email.trim().isNotEmpty
          ? profile.email.trim()
          : firebaseUser?.email ?? '';

      setState(() {
        _profile = profile;
        _nameController.text = profile.name;
        _phoneController.text = profile.phone;
        _savedName = profile.name;
        _savedPhone = profile.phone;
        _email = email;
        _role = profile.role;
        _photoUrl = firebaseUser?.photoURL;
        _isLoading = false;
        _isEditing = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Unable to load profile: $error';
        _isLoading = false;
      });
    }
  }

  void _beginEditing() {
    setState(() {
      _formKey = GlobalKey<FormState>();
      _isEditing = true;
    });
  }

  void _cancelEditing() {
    setState(() {
      _nameController.text = _savedName;
      _phoneController.text = _savedPhone;
      _formKey = GlobalKey<FormState>();
      _isEditing = false;
    });
  }

  Future<void> _saveProfile() async {
    if (!_isEditing || _isSaving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (_authService.currentFirebaseUser == null) {
      _showMessage('Please log in again.', isError: true);
      return;
    }

    setState(() => _isSaving = true);

    try {
      await _userService.updateProfile(
        name: _nameController.text.trim(),
        phone: _phoneController.text.trim(),
      );

      if (!mounted) return;

      setState(() {
        _savedName = _nameController.text.trim();
        _savedPhone = _phoneController.text.trim();
        _profile = UserModel(
          id: _profile!.id,
          name: _savedName,
          email: _profile!.email,
          phone: _savedPhone,
          role: _profile!.role,
          createdAt: _profile!.createdAt,
        );
        _formKey = GlobalKey<FormState>();
        _isEditing = false;
        _isSaving = false;
      });
      _showMessage('Profile updated successfully.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      _showMessage('Could not update profile: $error', isError: true);
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? const Color(0xFFE54848) : _royalPurple,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  String _displayRole(String role) {
    switch (role.trim().toLowerCase()) {
      case 'hallowner':
      case 'hall_owner':
        return 'Hall Owner';
      case 'customer':
        return 'Customer';
      case 'admin':
        return 'Admin';
      case '':
        return 'Role not set';
      default:
        return role;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return _buildLoadingState();
    if (_errorMessage != null) return _buildErrorState();

    return ColoredBox(
      color: _background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final contentWidth =
              constraints.maxWidth >= 1200 ? 1120.0 : constraints.maxWidth;
          final wideLayout = constraints.maxWidth >= 900;

          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: contentWidth),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(constraints.maxWidth - 40),
                    const SizedBox(height: 22),
                    if (wideLayout)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 330,
                            child: _buildProfileCard(),
                          ),
                          const SizedBox(width: 20),
                          Expanded(child: _buildInformationCard()),
                        ],
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildProfileCard(),
                          const SizedBox(height: 18),
                          _buildInformationCard(),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeader(double availableWidth) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _royalPurple.withValues(alpha: 0.1)),
        boxShadow: [
          BoxShadow(
            color: _darkPurple.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: _lightPurple,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _gold.withValues(alpha: 0.8)),
            ),
            child: const Icon(
              Icons.person_rounded,
              color: _royalPurple,
              size: 29,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'My Profile',
                  style: TextStyle(
                    color: _darkPurple,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'View and update your account information.',
                  style: TextStyle(
                    color: _darkPurple.withValues(alpha: 0.62),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          if (availableWidth > 640) ...[
            const SizedBox(width: 12),
            const _WeddingDecoration(),
          ],
        ],
      ),
    );
  }

  Widget _buildProfileCard() {
    final name = _nameController.text.trim();
    final hasPhoto = _photoUrl?.trim().isNotEmpty ?? false;

    return Container(
      height: 410,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_darkPurple, _royalPurple],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(25),
        border: Border.all(color: _gold.withValues(alpha: 0.72)),
        boxShadow: [
          BoxShadow(
            color: _darkPurple.withValues(alpha: 0.17),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -38,
            right: -34,
            child: Container(
              width: 145,
              height: 145,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: _gold.withValues(alpha: 0.2),
                  width: 2,
                ),
              ),
            ),
          ),
          Positioned(
            bottom: 20,
            left: 18,
            child: Icon(
              Icons.auto_awesome,
              color: _gold.withValues(alpha: 0.38),
              size: 22,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: _gold, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: _gold.withValues(alpha: 0.22),
                        blurRadius: 16,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: CircleAvatar(
                    radius: 61,
                    backgroundColor: _lightPurple,
                    backgroundImage: hasPhoto ? NetworkImage(_photoUrl!) : null,
                    child: hasPhoto
                        ? null
                        : const Icon(
                            Icons.person_rounded,
                            size: 66,
                            color: _royalPurple,
                          ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  name.isEmpty ? 'Name not set' : name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 11),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(color: _gold.withValues(alpha: 0.85)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.workspace_premium_rounded,
                        color: _gold,
                        size: 17,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _displayRole(_role),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_email.isNotEmpty) ...[
                  const SizedBox(height: 17),
                  Row(
                    children: [
                      Icon(
                        Icons.email_outlined,
                        color: Colors.white.withValues(alpha: 0.72),
                        size: 16,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _email,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.82),
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                const Spacer(),
                if (!_isEditing)
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _beginEditing,
                      icon: const Icon(Icons.edit_rounded, size: 18),
                      label: const Text('Edit Profile'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: _gold.withValues(alpha: 0.9),
                        ),
                        backgroundColor: Colors.white.withValues(alpha: 0.08),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInformationCard() {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _royalPurple.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: _darkPurple.withValues(alpha: 0.055),
            blurRadius: 17,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _lightPurple,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.badge_outlined,
                    color: _royalPurple,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Text(
                    'Account Information',
                    style: TextStyle(
                      color: _darkPurple,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                if (_isEditing)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: _lightPurple,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'EDITING',
                      style: TextStyle(
                        color: _royalPurple,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 23),
            _buildFieldLabel('Full Name'),
            TextFormField(
              controller: _nameController,
              readOnly: !_isEditing,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              decoration: _fieldDecoration(
                hint: 'Enter your full name',
                icon: Icons.person_outline_rounded,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Please enter your name.';
                }
                if (value.trim().length < 2) {
                  return 'Name must contain at least 2 characters.';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            _buildFieldLabel('Email Address'),
            TextFormField(
              key: ValueKey(_email),
              initialValue: _email,
              readOnly: true,
              keyboardType: TextInputType.emailAddress,
              decoration: _fieldDecoration(
                hint: 'Email address',
                icon: Icons.mail_outline_rounded,
              ),
            ),
            const SizedBox(height: 18),
            _buildFieldLabel('Phone Number'),
            TextFormField(
              controller: _phoneController,
              readOnly: !_isEditing,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.done,
              decoration: _fieldDecoration(
                hint: 'Enter your phone number',
                icon: Icons.phone_outlined,
              ),
              validator: (value) {
                final phone = value?.trim() ?? '';
                if (phone.isEmpty) return 'Please enter your phone number.';
                if (phone.length < 7) {
                  return 'Please enter a valid phone number.';
                }
                return null;
              },
            ),
            const SizedBox(height: 18),
            _buildFieldLabel('Account Role'),
            TextFormField(
              key: ValueKey(_role),
              initialValue: _displayRole(_role),
              readOnly: true,
              decoration: _fieldDecoration(
                hint: 'Account role',
                icon: Icons.workspace_premium_outlined,
              ),
            ),
            if (_isEditing) ...[
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 430) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSaveButton(),
                        const SizedBox(height: 10),
                        _buildCancelButton(),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: _buildSaveButton()),
                      const SizedBox(width: 12),
                      Expanded(child: _buildCancelButton()),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(
        label,
        style: const TextStyle(
          color: _darkPurple,
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  InputDecoration _fieldDecoration({
    required String hint,
    required IconData icon,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: _royalPurple.withValues(alpha: 0.16)),
    );

    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: _royalPurple),
      filled: true,
      fillColor: _isEditing ? const Color(0xFFFEFCFF) : _background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: border,
      enabledBorder: border,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: _royalPurple, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE54848)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE54848), width: 1.5),
      ),
    );
  }

  Widget _buildSaveButton() {
    return SizedBox(
      height: 50,
      child: FilledButton.icon(
        onPressed: _isSaving ? null : _saveProfile,
        icon: _isSaving
            ? const SizedBox(
                width: 17,
                height: 17,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.save_rounded, size: 18),
        label: Text(_isSaving ? 'Saving...' : 'Save Changes'),
        style: FilledButton.styleFrom(
          backgroundColor: _royalPurple,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildCancelButton() {
    return SizedBox(
      height: 50,
      child: OutlinedButton.icon(
        onPressed: _isSaving ? null : _cancelEditing,
        icon: const Icon(Icons.close_rounded, size: 18),
        label: const Text('Cancel'),
        style: OutlinedButton.styleFrom(
          foregroundColor: _royalPurple,
          side: BorderSide(color: _royalPurple.withValues(alpha: 0.34)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildLoadingState() {
    return const ColoredBox(
      color: _background,
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: _royalPurple),
            SizedBox(height: 14),
            Text(
              'Loading your profile...',
              style: TextStyle(
                color: _royalPurple,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return ColoredBox(
      color: _background,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 460),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                  color: const Color(0xFFE54848).withValues(alpha: 0.2)),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.person_off_outlined,
                  color: Color(0xFFE54848),
                  size: 44,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Profile unavailable',
                  style: TextStyle(
                    color: _darkPurple,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _errorMessage ?? 'Unable to load profile.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFF756C7D),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: _loadProfile,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Try again'),
                  style: FilledButton.styleFrom(
                    backgroundColor: _royalPurple,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeddingDecoration extends StatelessWidget {
  const _WeddingDecoration();

  static const _gold = Color(0xFFE7C46A);
  static const _royalPurple = Color(0xFF542080);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      height: 66,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            left: 10,
            child: Transform.rotate(
              angle: -0.5,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _gold, width: 2.5),
                ),
              ),
            ),
          ),
          Positioned(
            left: 37,
            child: Transform.rotate(
              angle: 0.5,
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _royalPurple.withValues(alpha: 0.56),
                    width: 2.5,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            right: 3,
            top: 0,
            child: Icon(
              Icons.local_florist_rounded,
              size: 25,
              color: _royalPurple.withValues(alpha: 0.62),
            ),
          ),
          Positioned(
            right: 27,
            bottom: 0,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 17,
              color: _gold.withValues(alpha: 0.95),
            ),
          ),
        ],
      ),
    );
  }
}
