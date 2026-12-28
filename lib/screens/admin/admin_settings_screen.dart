import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import 'payment_methods_settings_screen.dart';

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({
    required this.onLogout,
    super.key,
  });

  final Future<void> Function() onLogout;

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  static const _dark = Color(0xFF2D084B);
  static const _purple = Color(0xFF542080);
  static const _gold = Color(0xFFE7C46A);
  static const _lightPurple = Color(0xFFF1E9FA);
  static const _background = Color(0xFFF8F6FA);
  static const _error = Color(0xFFE54848);

  static const _sections = [
    _SettingsSection('Admin Profile', Icons.person_rounded),
    _SettingsSection('Account Security', Icons.security_rounded),
    _SettingsSection('Notification Preferences', Icons.notifications_rounded),
    _SettingsSection('General Settings', Icons.tune_rounded),
    _SettingsSection(
        'Platform Commission Account', Icons.account_balance_rounded),
    _SettingsSection('About Application', Icons.info_outline_rounded),
  ];

  static const _preferenceGroups = [
    _PreferenceGroup('Booking Notifications', [
      _PreferenceSpec(
        'bookingNew',
        'New booking',
        'A customer submits a booking request.',
      ),
      _PreferenceSpec(
        'bookingConfirmed',
        'Booking confirmation',
        'A booking is confirmed or approved.',
      ),
      _PreferenceSpec(
        'bookingCancelled',
        'Booking cancellation',
        'A booking is cancelled.',
      ),
    ]),
    _PreferenceGroup('Payment Notifications', [
      _PreferenceSpec(
        'paymentSuccess',
        'Successful payment',
        'A payment is marked successful.',
      ),
      _PreferenceSpec(
        'paymentPending',
        'Pending payment',
        'A payment request is awaiting review.',
      ),
      _PreferenceSpec(
        'paymentFailed',
        'Failed payment',
        'A payment is rejected or fails.',
      ),
    ]),
    _PreferenceGroup('User Notifications', [
      _PreferenceSpec(
        'customerRegistration',
        'New customer registration',
        'A customer account is registered.',
      ),
      _PreferenceSpec(
        'ownerRegistration',
        'New owner registration',
        'A hall owner account is registered.',
      ),
    ]),
    _PreferenceGroup('Hall Notifications', [
      _PreferenceSpec(
        'hallSubmission',
        'New hall submission',
        'A wedding hall is added for review.',
      ),
      _PreferenceSpec(
        'hallApproval',
        'Hall approval',
        'A wedding hall is approved.',
      ),
      _PreferenceSpec(
        'hallRejection',
        'Hall rejection',
        'A wedding hall submission is rejected.',
      ),
    ]),
    _PreferenceGroup('Review Notifications', [
      _PreferenceSpec(
        'reviewNew',
        'New customer review',
        'A customer submits a hall review.',
      ),
      _PreferenceSpec(
        'reviewFeedback',
        'New customer feedback',
        'Customer feedback is received.',
      ),
    ]),
    _PreferenceGroup('System Notifications', [
      _PreferenceSpec(
        'systemAlerts',
        'Important system alerts',
        'Important application notices.',
      ),
      _PreferenceSpec(
        'applicationUpdates',
        'Application updates',
        'Updates about the application.',
      ),
    ]),
  ];

  final _authService = AuthService();
  final _profileFormKey = GlobalKey<FormState>();
  final _passwordFormKey = GlobalKey<FormState>();
  final _emailChangeFormKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _newAdminEmailController = TextEditingController();
  final _emailChangePasswordController = TextEditingController();

  Map<String, dynamic> _profileData = {};
  Map<String, bool> _preferences = {
    for (final group in _preferenceGroups)
      for (final preference in group.items) preference.key: true,
  };
  Map<String, bool> _savedPreferences = {};
  String _savedName = '';
  String _savedPhone = '';
  String _email = '';
  String _role = '';
  String? _photoUrl;
  String? _loadError;
  String? _emailVerificationError;
  int _selectedSection = 0;
  bool _isLoading = true;
  bool _isEditingProfile = false;
  bool _isSavingProfile = false;
  bool _isSavingPreferences = false;
  bool _isChangingPassword = false;
  bool _isChangingAdminEmail = false;
  bool _emailVerified = false;
  bool _isCheckingEmailVerification = false;
  bool _isSendingVerificationEmail = false;
  bool _showCurrentPassword = false;
  bool _showNewPassword = false;
  bool _showConfirmPassword = false;
  bool _showEmailChangePassword = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    _newAdminEmailController.dispose();
    _emailChangePasswordController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final data = await _authService.getAdminSettingsData();
      final authUser = _authService.currentFirebaseUser;
      var emailVerified = authUser?.emailVerified ?? false;
      var email = (authUser?.email ?? data['email'] ?? '').toString();
      String? emailVerificationError;
      try {
        email = await _authService.refreshAdminEmail();
        emailVerified =
            _authService.currentFirebaseUser?.emailVerified ?? false;
      } catch (error) {
        emailVerificationError = _errorMessage(error);
      }
      final storedPreferences = data['notificationPreferences'];
      final preferences = <String, bool>{
        for (final group in _preferenceGroups)
          for (final preference in group.items)
            preference.key: storedPreferences is Map &&
                    storedPreferences[preference.key] is bool
                ? storedPreferences[preference.key] as bool
                : true,
      };
      final photoUrl = [
        data['photoURL'],
        data['photoUrl'],
        data['profileImageUrl'],
        data['imageUrl'],
        authUser?.photoURL,
      ].whereType<String>().firstWhere(
            (value) => value.trim().isNotEmpty,
            orElse: () => '',
          );
      final name = (data['name'] ?? '').toString();
      final phone = (data['phone'] ?? '').toString();
      final role = (data['role'] ?? '').toString();
      if (role.trim().toLowerCase() != 'admin') {
        throw StateError('Access denied. Admin only.');
      }
      if (!mounted) return;
      setState(() {
        _profileData = data;
        _nameController.text = name;
        _phoneController.text = phone;
        _savedName = name;
        _savedPhone = phone;
        _email = email;
        _role = role;
        _photoUrl = photoUrl.isEmpty ? null : photoUrl;
        _emailVerified = emailVerified;
        _emailVerificationError = emailVerificationError;
        _preferences = preferences;
        _savedPreferences = Map.of(preferences);
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = _errorMessage(error);
        _isLoading = false;
      });
    }
  }

  bool get _hasUnsavedChanges {
    final profileChanged = _isEditingProfile &&
        (_nameController.text.trim() != _savedName ||
            _phoneController.text.trim() != _savedPhone);
    final preferencesChanged = _preferences.entries
        .any((entry) => _savedPreferences[entry.key] != entry.value);
    return profileChanged || preferencesChanged;
  }

  Future<void> _selectSection(int index) async {
    if (index == _selectedSection) return;
    if (_isSavingProfile ||
        _isSavingPreferences ||
        _isChangingPassword ||
        _isChangingAdminEmail) {
      return;
    }

    if (_hasUnsavedChanges) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Discard unsaved changes?'),
          content: const Text(
            'Your profile or notification preference changes have not been saved.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Keep editing'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (discard != true) return;
      _discardChanges();
    }

    if (!mounted) return;
    setState(() => _selectedSection = index);
  }

  void _discardChanges() {
    setState(() {
      _nameController.text = _savedName;
      _phoneController.text = _savedPhone;
      _preferences = Map.of(_savedPreferences);
      _isEditingProfile = false;
    });
  }

  Future<void> _saveProfile() async {
    if (_isSavingProfile ||
        !(_profileFormKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _isSavingProfile = true);
    try {
      final name = _nameController.text.trim();
      final phone = _phoneController.text.trim();
      await _authService.updateAdminProfile(name: name, phone: phone);
      if (!mounted) return;
      setState(() {
        _savedName = name;
        _savedPhone = phone;
        _profileData = {..._profileData, 'name': name, 'phone': phone};
        _isEditingProfile = false;
        _isSavingProfile = false;
      });
      _showMessage('Admin profile updated.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSavingProfile = false);
      _showMessage(_errorMessage(error), isError: true);
    }
  }

  Future<void> _savePreferences() async {
    if (_isSavingPreferences) return;
    setState(() => _isSavingPreferences = true);
    try {
      await _authService.saveAdminNotificationPreferences(_preferences);
      if (!mounted) return;
      setState(() {
        _savedPreferences = Map.of(_preferences);
        _isSavingPreferences = false;
      });
      _showMessage('Notification preferences saved.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _isSavingPreferences = false);
      _showMessage(_errorMessage(error), isError: true);
    }
  }

  Future<void> _restoreNotificationDefaults() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Restore notification defaults?'),
        content: const Text(
          'This enables all notification preferences. Save them to keep this change.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Restore'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    setState(() {
      _preferences = {
        for (final group in _preferenceGroups)
          for (final preference in group.items) preference.key: true,
      };
    });
  }

  Future<void> _changePassword() async {
    if (_isChangingPassword ||
        !(_passwordFormKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() => _isChangingPassword = true);
    try {
      await _authService.changeAdminPassword(
        currentPassword: _currentPasswordController.text,
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      _currentPasswordController.clear();
      _newPasswordController.clear();
      _confirmPasswordController.clear();
      setState(() => _isChangingPassword = false);
      _showMessage('Password updated successfully.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _isChangingPassword = false);
      _showMessage(_passwordErrorMessage(error), isError: true);
    }
  }

  Future<void> _sendVerificationEmail() async {
    if (_isSendingVerificationEmail) return;
    setState(() {
      _isSendingVerificationEmail = true;
      _emailVerificationError = null;
    });
    try {
      await _authService.sendAdminEmailVerification();
      if (!mounted) return;
      setState(() => _isSendingVerificationEmail = false);
      _showMessage(
          'Verification email sent to $_email. Check your inbox and spam folder.');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSendingVerificationEmail = false;
        _emailVerificationError = _errorMessage(error);
      });
      _showMessage(_errorMessage(error), isError: true);
    }
  }

  Future<void> _refreshEmailVerificationStatus() async {
    if (_isCheckingEmailVerification) return;
    setState(() {
      _isCheckingEmailVerification = true;
      _emailVerificationError = null;
    });
    try {
      final email = await _authService.refreshAdminEmail();
      final verified = _authService.currentFirebaseUser?.emailVerified ?? false;
      if (!mounted) return;
      setState(() {
        _email = email;
        _profileData = {..._profileData, 'email': email};
        _emailVerified = verified;
        _isCheckingEmailVerification = false;
      });
      _showMessage(
        verified
            ? 'Email address verified.'
            : 'Still not verified. Open the link in your email, then refresh again.',
        isError: !verified,
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isCheckingEmailVerification = false;
        _emailVerificationError = _errorMessage(error);
      });
      _showMessage(_errorMessage(error), isError: true);
    }
  }

  Future<void> _changeAdminEmail() async {
    if (_isChangingAdminEmail ||
        !(_emailChangeFormKey.currentState?.validate() ?? false)) {
      return;
    }

    setState(() => _isChangingAdminEmail = true);
    try {
      await _authService.changeAdminEmail(
        currentPassword: _emailChangePasswordController.text,
        newEmail: _newAdminEmailController.text,
      );
      if (!mounted) return;
      _emailChangePasswordController.clear();
      setState(() => _isChangingAdminEmail = false);
      _showMessage(
        'Verification link sent to ${_newAdminEmailController.text.trim()}. '
        'The account email changes after you confirm the link.',
      );
    } catch (error) {
      if (!mounted) return;
      setState(() => _isChangingAdminEmail = false);
      _showMessage(_passwordErrorMessage(error), isError: true);
    }
  }

  String _passwordErrorMessage(Object error) {
    if (error is FirebaseAuthException) {
      switch (error.code) {
        case 'wrong-password':
        case 'invalid-credential':
          return 'The current password is incorrect.';
        case 'weak-password':
          return 'Choose a stronger password.';
        case 'requires-recent-login':
          return 'Please sign in again before changing your password.';
        case 'network-request-failed':
          return 'Network error. Check your connection and try again.';
      }
    }
    return _errorMessage(error);
  }

  String _errorMessage(Object error) {
    if (error is FirebaseAuthException && error.message != null) {
      return error.message!;
    }
    return error.toString().replaceFirst('Bad state: ', '');
  }

  void _showMessage(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? _error : _purple,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return _loadingState();
    if (_loadError != null) return _errorState();

    return ColoredBox(
      color: _background,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 1000;
          final content = _sectionContent();
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1200),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _pageHeader(),
                    const SizedBox(height: 18),
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                              width: 235, child: _navigation(vertical: true)),
                          const SizedBox(width: 18),
                          Expanded(child: content),
                        ],
                      )
                    else ...[
                      _navigation(vertical: false),
                      const SizedBox(height: 16),
                      content,
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _pageHeader() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [_purple, _dark]),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _dark.withValues(alpha: 0.12),
            blurRadius: 18,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _gold.withValues(alpha: 0.8)),
            ),
            child: const Icon(Icons.settings_rounded, color: _gold, size: 26),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ACCOUNT & APPLICATION',
                  style: TextStyle(
                    color: _gold,
                    fontSize: 10,
                    letterSpacing: 1.3,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Settings',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Manage your account and application preferences.',
                  style: TextStyle(color: Color(0xFFDCCFE8), fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _navigation({required bool vertical}) {
    if (!vertical) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: List.generate(_sections.length, (index) {
            final section = _sections[index];
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                selected: _selectedSection == index,
                avatar: Icon(section.icon, size: 17),
                label: Text(section.title),
                selectedColor: _purple,
                backgroundColor: Colors.white,
                labelStyle: TextStyle(
                  color: _selectedSection == index ? Colors.white : _dark,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
                onSelected: (_) => _selectSection(index),
              ),
            );
          }),
        ),
      );
    }

    return _panel(
      child: Column(
        children: List.generate(_sections.length, (index) {
          final section = _sections[index];
          final selected = _selectedSection == index;
          return Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Material(
              color: selected ? _lightPurple : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
              child: ListTile(
                dense: true,
                leading: Icon(section.icon,
                    color: selected ? _purple : Colors.black54),
                title: Text(
                  section.title,
                  style: TextStyle(
                    color: selected ? _dark : Colors.black87,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                trailing: selected
                    ? const Icon(Icons.chevron_right_rounded, color: _purple)
                    : null,
                onTap: () => _selectSection(index),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _sectionContent() {
    switch (_selectedSection) {
      case 0:
        return _profileSection();
      case 1:
        return _securitySection();
      case 2:
        return _notificationSection();
      case 3:
        return _generalSection();
      case 4:
        return _commissionAccountSection();
      default:
        return _aboutSection();
    }
  }

  Widget _commissionAccountSection() {
    return _panel(
      title: 'Platform Commission Accounts',
      subtitle: 'Manage the transfer accounts owners use to settle commissions',
      icon: Icons.account_balance_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Owners can pay by any enabled method with complete receiving details. Configure the Admin account holder, account number and payment instructions in Payment Methods. Commission settlement is verified manually; screenshots do not mark payments as received.',
            style: TextStyle(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PaymentMethodsSettingsScreen(),
                ),
              );
            },
            icon: const Icon(Icons.settings_rounded),
            label: const Text('Configure Admin Receiving Accounts'),
            style: FilledButton.styleFrom(
              backgroundColor: _purple,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _profileSection() {
    final photoUrl = _photoUrl;
    return _panel(
      title: 'Admin Profile',
      subtitle: 'Your authenticated administrator account',
      icon: Icons.admin_panel_settings_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 82,
                height: 82,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _gold, width: 2),
                  color: _lightPurple,
                ),
                child: ClipOval(
                  child: photoUrl == null
                      ? _profileInitial()
                      : Image.network(
                          photoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _profileInitial(),
                        ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _savedName.isEmpty ? 'Administrator' : _savedName,
                      style: const TextStyle(
                        color: _dark,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(_email, style: const TextStyle(color: Colors.black54)),
                    const SizedBox(height: 7),
                    _roleBadge(_role),
                  ],
                ),
              ),
            ],
          ),
          if (!_isEditingProfile) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => setState(() => _isEditingProfile = true),
              icon: const Icon(Icons.edit_rounded, size: 17),
              label: const Text('Edit Profile'),
            ),
          ],
          const SizedBox(height: 20),
          Form(
            key: _profileFormKey,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 650 ? 2 : 1;
                final fieldWidth =
                    (constraints.maxWidth - (columns - 1) * 12) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    SizedBox(
                      width: fieldWidth,
                      child: _textField(
                        controller: _nameController,
                        label: 'Full Name',
                        icon: Icons.person_outline_rounded,
                        enabled: _isEditingProfile,
                        validator: (value) => (value?.trim().length ?? 0) < 2
                            ? 'Enter at least 2 characters.'
                            : null,
                      ),
                    ),
                    SizedBox(
                      width: fieldWidth,
                      child: _readOnlyField(
                        'Email Address',
                        _email,
                        Icons.email_outlined,
                      ),
                    ),
                    SizedBox(
                      width: fieldWidth,
                      child: _textField(
                        controller: _phoneController,
                        label: 'Phone Number',
                        icon: Icons.phone_outlined,
                        enabled: _isEditingProfile,
                        validator: (value) {
                          final phone = value?.trim() ?? '';
                          if (phone.isNotEmpty && phone.length < 7) {
                            return 'Enter a valid phone number.';
                          }
                          return null;
                        },
                      ),
                    ),
                    SizedBox(
                      width: fieldWidth,
                      child: _readOnlyField(
                        'Account Role',
                        'Admin',
                        Icons.verified_user_outlined,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
          if (_isEditingProfile) ...[
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: _isSavingProfile ? null : _saveProfile,
                  style: FilledButton.styleFrom(backgroundColor: _purple),
                  icon: _isSavingProfile
                      ? const SizedBox(
                          width: 17,
                          height: 17,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save_rounded, size: 18),
                  label: Text(_isSavingProfile ? 'Saving...' : 'Save Changes'),
                ),
                OutlinedButton(
                  onPressed: _isSavingProfile
                      ? null
                      : () {
                          setState(() {
                            _nameController.text = _savedName;
                            _phoneController.text = _savedPhone;
                            _isEditingProfile = false;
                          });
                        },
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          _infoBanner(
            'Profile image upload is not enabled in this project. An existing Firebase profile photo is shown when available.',
          ),
        ],
      ),
    );
  }

  Widget _profileInitial() {
    final initial = _savedName.trim().isEmpty
        ? 'A'
        : _savedName.trim().substring(0, 1).toUpperCase();
    return Center(
      child: Text(
        initial,
        style: const TextStyle(
          color: _purple,
          fontSize: 30,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _securitySection() {
    return Column(
      children: [
        _panel(
          title: 'Change Password',
          subtitle: 'Re-authenticate securely before updating your password.',
          icon: Icons.lock_reset_rounded,
          child: Form(
            key: _passwordFormKey,
            child: Column(
              children: [
                _passwordField(
                  controller: _currentPasswordController,
                  label: 'Current Password',
                  visible: _showCurrentPassword,
                  onToggle: () => setState(
                      () => _showCurrentPassword = !_showCurrentPassword),
                  validator: (value) => (value ?? '').isEmpty
                      ? 'Enter your current password.'
                      : null,
                ),
                const SizedBox(height: 12),
                _passwordField(
                  controller: _newPasswordController,
                  label: 'New Password',
                  visible: _showNewPassword,
                  onToggle: () =>
                      setState(() => _showNewPassword = !_showNewPassword),
                  validator: (value) {
                    if ((value ?? '').length < 8) {
                      return 'Use at least 8 characters.';
                    }
                    if (value == _currentPasswordController.text) {
                      return 'New password must differ from the current one.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                _passwordField(
                  controller: _confirmPasswordController,
                  label: 'Confirm New Password',
                  visible: _showConfirmPassword,
                  onToggle: () => setState(
                      () => _showConfirmPassword = !_showConfirmPassword),
                  validator: (value) => value != _newPasswordController.text
                      ? 'Passwords do not match.'
                      : null,
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: _isChangingPassword ? null : _changePassword,
                    style: FilledButton.styleFrom(backgroundColor: _purple),
                    icon: _isChangingPassword
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.password_rounded, size: 18),
                    label: Text(_isChangingPassword
                        ? 'Updating...'
                        : 'Update Password'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _panel(
          title: 'Change Admin Email',
          subtitle:
              'Confirm your identity, then verify the new address to finish.',
          icon: Icons.alternate_email_rounded,
          child: Form(
            key: _emailChangeFormKey,
            child: Column(
              children: [
                _readOnlyField(
                  'Current Email',
                  _email,
                  Icons.email_outlined,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _newAdminEmailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  validator: (value) {
                    final newEmail = value?.trim() ?? '';
                    if (newEmail.isEmpty) return 'Enter your new email.';
                    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                        .hasMatch(newEmail)) {
                      return 'Enter a valid email address.';
                    }
                    if (newEmail.toLowerCase() == _email.toLowerCase()) {
                      return 'New email must differ from current email.';
                    }
                    return null;
                  },
                  decoration: const InputDecoration(
                    labelText: 'New Email',
                    prefixIcon: Icon(
                      Icons.mark_email_unread_outlined,
                      color: _purple,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _passwordField(
                  controller: _emailChangePasswordController,
                  label: 'Current Password',
                  visible: _showEmailChangePassword,
                  onToggle: () => setState(() =>
                      _showEmailChangePassword = !_showEmailChangePassword),
                  validator: (value) => (value ?? '').isEmpty
                      ? 'Enter your current password to confirm this change.'
                      : null,
                ),
                const SizedBox(height: 14),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: _isChangingAdminEmail ? null : _changeAdminEmail,
                    style: FilledButton.styleFrom(backgroundColor: _purple),
                    icon: _isChangingAdminEmail
                        ? const SizedBox(
                            width: 17,
                            height: 17,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.send_rounded, size: 18),
                    label: Text(
                      _isChangingAdminEmail
                          ? 'Sending verification...'
                          : 'Update Email',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _infoBanner(
                  'Firebase sends a confirmation link to the new address. The current email remains active until you confirm it, then use Refresh Status to sync your account profile.',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _panel(
          title: 'Account Security',
          subtitle: 'Authenticated account information',
          icon: Icons.verified_user_rounded,
          child: Column(
            children: [
              _infoRow('Admin Email', _email, Icons.email_outlined),
              _infoRow('Account Role', 'Administrator', Icons.shield_outlined),
              _infoRow(
                'Email Status',
                _emailVerified ? 'Verified' : 'Not verified',
                _emailVerified
                    ? Icons.mark_email_read_outlined
                    : Icons.email_outlined,
              ),
              if (_emailVerificationError != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _emailVerificationError!,
                      style: const TextStyle(
                        color: _error,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  if (!_emailVerified)
                    OutlinedButton.icon(
                      onPressed: _isSendingVerificationEmail
                          ? null
                          : _sendVerificationEmail,
                      icon: _isSendingVerificationEmail
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.mark_email_unread_outlined),
                      label: Text(_isSendingVerificationEmail
                          ? 'Sending...'
                          : 'Send Verification Email'),
                    ),
                  TextButton.icon(
                    onPressed: _isCheckingEmailVerification
                        ? null
                        : _refreshEmailVerificationStatus,
                    icon: _isCheckingEmailVerification
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded),
                    label: Text(_isCheckingEmailVerification
                        ? 'Checking...'
                        : 'Refresh Status'),
                  ),
                ],
              ),
              const Divider(height: 22),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: widget.onLogout,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _error,
                    side: const BorderSide(color: _error),
                  ),
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Secure Logout'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _notificationSection() {
    return Column(
      children: [
        for (final group in _preferenceGroups) ...[
          _panel(
            title: group.title,
            icon: Icons.notifications_active_outlined,
            child: Column(
              children: group.items
                  .map(
                    (preference) => SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      value: _preferences[preference.key] ?? true,
                      activeTrackColor: _purple,
                      title: Text(
                        preference.title,
                        style: const TextStyle(
                          color: _dark,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      subtitle: Text(
                        preference.description,
                        style: const TextStyle(fontSize: 11),
                      ),
                      onChanged: (value) => setState(
                        () => _preferences[preference.key] = value,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
          const SizedBox(height: 12),
        ],
        _infoBanner(
          'Preferences are saved to your admin profile. The current notification feed is shared; it does not yet filter delivery or display per administrator.',
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            FilledButton.icon(
              onPressed: _isSavingPreferences ? null : _savePreferences,
              style: FilledButton.styleFrom(backgroundColor: _purple),
              icon: _isSavingPreferences
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_rounded),
              label:
                  Text(_isSavingPreferences ? 'Saving...' : 'Save Preferences'),
            ),
            OutlinedButton.icon(
              onPressed:
                  _isSavingPreferences ? null : _restoreNotificationDefaults,
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Restore Defaults'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _generalSection() {
    final timezone = DateTime.now().timeZoneName;
    return _panel(
      title: 'General Settings',
      subtitle: 'Application details and preferences currently supported.',
      icon: Icons.tune_rounded,
      child: Column(
        children: [
          _infoRow('Application Name', 'Smart Wedding Hall', Icons.home_work),
          _infoRow(
            'Description',
            'A smart wedding hall discovery and booking app.',
            Icons.notes_rounded,
          ),
          _infoRow('Currency', 'PKR', Icons.currency_exchange_rounded),
          _infoRow(
            'Time Zone',
            timezone.isEmpty
                ? 'Device local time'
                : 'Device local time ($timezone)',
            Icons.schedule_rounded,
          ),
          _infoRow(
            'Language',
            'English (current application interface)',
            Icons.language_rounded,
          ),
          _infoRow(
            'Appearance',
            'Light theme (dark theme is not supported)',
            Icons.light_mode_outlined,
          ),
          const SizedBox(height: 8),
          _infoBanner(
            'These values describe the current application configuration. Global theme, language, and currency controls are not wired in this build.',
          ),
        ],
      ),
    );
  }

  Widget _aboutSection() {
    const stack = [
      'Flutter',
      'Dart',
      'Firebase Authentication',
      'Cloud Firestore',
      'Firebase Storage',
    ];
    return _panel(
      title: 'About Application',
      subtitle: 'Project and technology information from this codebase.',
      icon: Icons.info_outline_rounded,
      child: Column(
        children: [
          _infoRow(
              'Application Name', 'Smart Wedding Hall', Icons.apps_rounded),
          _infoRow(
            'Project Name',
            'Smart Wedding Hall Management & Booking System',
            Icons.business_rounded,
          ),
          _infoRow('Version', '1.0.0+1', Icons.sell_outlined),
          _infoRow(
            'Developer Information',
            'Waheed Ullah and Abdul Samad',
            Icons.person_outline_rounded,
          ),
          _infoRow(
            'University Information',
            'City University of Science and Technology, Peshawar',
            Icons.school_outlined,
          ),
          _infoRow(
            'Department Information',
            'Software Engineering',
            Icons.account_tree_outlined,
          ),
          const SizedBox(height: 12),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Technology Stack',
              style: TextStyle(
                color: _dark,
                fontSize: 14,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: stack
                  .map(
                    (technology) => Chip(
                      avatar: const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 16,
                        color: _purple,
                      ),
                      label: Text(technology),
                      backgroundColor: _lightPurple,
                      side: BorderSide.none,
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _panel({
    String? title,
    String? subtitle,
    IconData? icon,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _gold.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: _dark.withValues(alpha: 0.045),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) ...[
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: _lightPurple,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: _purple),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: _dark,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: const TextStyle(
                              color: Colors.black54, fontSize: 11),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          child,
        ],
      ),
    );
  }

  Widget _textField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool enabled,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      enabled: enabled,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, color: _purple),
      ),
    );
  }

  Widget _passwordField({
    required TextEditingController controller,
    required String label,
    required bool visible,
    required VoidCallback onToggle,
    required String? Function(String?) validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: !visible,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline_rounded, color: _purple),
        suffixIcon: IconButton(
          onPressed: onToggle,
          tooltip: visible ? 'Hide password' : 'Show password',
          icon: Icon(visible ? Icons.visibility_off : Icons.visibility),
        ),
      ),
    );
  }

  Widget _readOnlyField(String title, String value, IconData icon) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: title,
        prefixIcon: Icon(icon, color: _purple),
      ),
      child: Text(value, style: const TextStyle(color: Colors.black54)),
    );
  }

  Widget _infoRow(String title, String value, IconData icon) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final titleStyle = const TextStyle(
          color: Colors.black54,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        );
        final valueStyle = const TextStyle(
          color: _dark,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        );
        if (constraints.maxWidth < 430) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: _purple, size: 19),
                    const SizedBox(width: 10),
                    Expanded(child: Text(title, style: titleStyle)),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 29, top: 4),
                  child: Text(value, style: valueStyle),
                ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: _purple, size: 19),
              const SizedBox(width: 10),
              SizedBox(width: 165, child: Text(title, style: titleStyle)),
              const SizedBox(width: 8),
              Expanded(child: Text(value, style: valueStyle)),
            ],
          ),
        );
      },
    );
  }

  Widget _roleBadge(String role) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: _lightPurple,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        role.isEmpty ? 'Admin' : role,
        style: const TextStyle(
          color: _purple,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _infoBanner(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _lightPurple.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, color: _purple, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(color: _dark, fontSize: 11, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _loadingState() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(color: _purple),
          SizedBox(height: 12),
          Text('Loading administrator settings...'),
        ],
      ),
    );
  }

  Widget _errorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, color: _purple, size: 42),
            const SizedBox(height: 10),
            const Text(
              'Unable to load Admin Settings',
              style: TextStyle(
                  color: _dark, fontSize: 17, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(_loadError ?? 'Please try again.'),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _loadSettings,
              style: FilledButton.styleFrom(backgroundColor: _purple),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSection {
  const _SettingsSection(this.title, this.icon);
  final String title;
  final IconData icon;
}

class _PreferenceGroup {
  const _PreferenceGroup(this.title, this.items);
  final String title;
  final List<_PreferenceSpec> items;
}

class _PreferenceSpec {
  const _PreferenceSpec(this.key, this.title, this.description);
  final String key;
  final String title;
  final String description;
}
