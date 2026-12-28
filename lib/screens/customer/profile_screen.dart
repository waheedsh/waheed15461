import 'package:flutter/material.dart';

import '../../models/user_model.dart';
import '../../services/auth_service.dart';
import '../../services/user_service.dart';
import 'my_bookings_screen.dart';
import 'notifications_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const Color _deepPurple = Color(0xFF2D084B);
  static const Color _royalPurple = Color(0xFF542080);
  static const Color _gold = Color(0xFFE7C46A);
  static const Color _lavender = Color(0xFFF8F6FA);
  static const Color _lightPurple = Color(0xFFF1E8FA);
  static const Color _logoutRed = Color(0xFFD92D3A);

  final UserService _userService = UserService();
  final AuthService _authService = AuthService();

  late Future<UserModel?> _profileFuture;
  bool _isLoggingOut = false;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  Future<UserModel?> _loadProfile() async {
    final firebaseUser = _authService.currentFirebaseUser;
    if (firebaseUser == null) return null;

    final profile = await _userService.getProfile();
    if (profile != null) {
      return UserModel(
        id: profile.id,
        name: profile.name.trim().isNotEmpty
            ? profile.name
            : firebaseUser.displayName ?? '',
        email: profile.email.trim().isNotEmpty
            ? profile.email
            : firebaseUser.email ?? '',
        phone: profile.phone.trim().isNotEmpty
            ? profile.phone
            : firebaseUser.phoneNumber ?? '',
        role: profile.role,
        createdAt: profile.createdAt,
      );
    }

    return UserModel(
      id: firebaseUser.uid,
      name: firebaseUser.displayName ?? '',
      email: firebaseUser.email ?? '',
      phone: firebaseUser.phoneNumber ?? '',
    );
  }

  Future<void> _reloadProfile() async {
    setState(() => _profileFuture = _loadProfile());
    await _profileFuture;
  }

  Future<void> _editProfile(UserModel user) async {
    final nameController = TextEditingController(text: user.name);
    final phoneController = TextEditingController(text: user.phone);
    final formKey = GlobalKey<FormState>();
    var isSaving = false;
    String? errorMessage;

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Edit Profile',
            style: TextStyle(
              color: _deepPurple,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: _dialogFieldDecoration(
                      label: 'Full name',
                      icon: Icons.person_outline_rounded,
                    ),
                    validator: (value) {
                      final name = value?.trim() ?? '';
                      if (name.length < 2) {
                        return 'Enter a name with at least 2 characters.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: _dialogFieldDecoration(
                      label: 'Phone number',
                      icon: Icons.phone_outlined,
                    ),
                    validator: (value) {
                      if ((value?.trim().length ?? 0) < 7) {
                        return 'Enter a valid phone number.';
                      }
                      return null;
                    },
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMessage!,
                      style: const TextStyle(
                        color: _logoutRed,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed:
                  isSaving ? null : () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: isSaving
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setDialogState(() {
                        isSaving = true;
                        errorMessage = null;
                      });
                      try {
                        await _userService.updateProfile(
                          name: nameController.text,
                          phone: phoneController.text,
                        );
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (error) {
                        setDialogState(() {
                          isSaving = false;
                          errorMessage = 'Could not save profile: $error';
                        });
                      }
                    },
              icon: isSaving
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save_rounded, size: 18),
              label: Text(isSaving ? 'Saving...' : 'Save'),
              style: FilledButton.styleFrom(
                backgroundColor: _royalPurple,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
    phoneController.dispose();

    if (saved == true && mounted) {
      await _reloadProfile();
      if (mounted) _showMessage('Profile updated successfully.');
    }
  }

  Future<void> _changePassword() async {
    final formKey = GlobalKey<FormState>();
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    var isSaving = false;
    String? errorMessage;
    var obscureCurrent = true;
    var obscureNew = true;
    var obscureConfirm = true;

    final changed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(22),
          ),
          title: const Text(
            'Change Password',
            style: TextStyle(
              color: _deepPurple,
              fontWeight: FontWeight.w800,
            ),
          ),
          content: SizedBox(
            width: 420,
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: currentPasswordController,
                    obscureText: obscureCurrent,
                    decoration: _dialogFieldDecoration(
                      label: 'Current password',
                      icon: Icons.lock_outline_rounded,
                    ).copyWith(
                      suffixIcon: IconButton(
                        tooltip:
                            obscureCurrent ? 'Show password' : 'Hide password',
                        onPressed: () => setDialogState(
                          () => obscureCurrent = !obscureCurrent,
                        ),
                        icon: Icon(
                          obscureCurrent
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (value) => (value?.isEmpty ?? true)
                        ? 'Enter your current password.'
                        : null,
                  ),
                  const SizedBox(height: 13),
                  TextFormField(
                    controller: newPasswordController,
                    obscureText: obscureNew,
                    decoration: _dialogFieldDecoration(
                      label: 'New password',
                      icon: Icons.lock_reset_rounded,
                    ).copyWith(
                      suffixIcon: IconButton(
                        tooltip: obscureNew ? 'Show password' : 'Hide password',
                        onPressed: () =>
                            setDialogState(() => obscureNew = !obscureNew),
                        icon: Icon(
                          obscureNew
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (value) {
                      if ((value?.length ?? 0) < 8) {
                        return 'Use at least 8 characters.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 13),
                  TextFormField(
                    controller: confirmPasswordController,
                    obscureText: obscureConfirm,
                    decoration: _dialogFieldDecoration(
                      label: 'Confirm new password',
                      icon: Icons.verified_user_outlined,
                    ).copyWith(
                      suffixIcon: IconButton(
                        tooltip:
                            obscureConfirm ? 'Show password' : 'Hide password',
                        onPressed: () => setDialogState(
                          () => obscureConfirm = !obscureConfirm,
                        ),
                        icon: Icon(
                          obscureConfirm
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                    validator: (value) => value != newPasswordController.text
                        ? 'Passwords do not match.'
                        : null,
                  ),
                  if (errorMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorMessage!,
                      style: const TextStyle(
                        color: _logoutRed,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed:
                  isSaving ? null : () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: isSaving
                  ? null
                  : () async {
                      if (!(formKey.currentState?.validate() ?? false)) return;
                      setDialogState(() {
                        isSaving = true;
                        errorMessage = null;
                      });
                      try {
                        await _authService.changePassword(
                          currentPassword: currentPasswordController.text,
                          newPassword: newPasswordController.text,
                        );
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext, true);
                        }
                      } catch (error) {
                        setDialogState(() {
                          isSaving = false;
                          errorMessage = 'Could not change password: $error';
                        });
                      }
                    },
              style: FilledButton.styleFrom(
                backgroundColor: _royalPurple,
                foregroundColor: Colors.white,
              ),
              child: Text(isSaving ? 'Updating...' : 'Update password'),
            ),
          ],
        ),
      ),
    );

    currentPasswordController.dispose();
    newPasswordController.dispose();
    confirmPasswordController.dispose();

    if (changed == true && mounted) {
      _showMessage('Password updated successfully.');
    }
  }

  InputDecoration _dialogFieldDecoration({
    required String label,
    required IconData icon,
  }) {
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: BorderSide(color: _royalPurple.withValues(alpha: 0.2)),
    );
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: _royalPurple),
      filled: true,
      fillColor: const Color(0xFFFEFCFF),
      border: outline,
      enabledBorder: outline,
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(13),
        borderSide: const BorderSide(color: _royalPurple, width: 1.5),
      ),
    );
  }

  Future<void> _logout() async {
    if (_isLoggingOut) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text(
          'Log out?',
          style: TextStyle(
            color: _deepPurple,
            fontWeight: FontWeight.w800,
          ),
        ),
        content:
            const Text('Are you sure you want to log out of your account?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _logoutRed,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _isLoggingOut = true);
    try {
      await _authService.logout();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/', (route) => false);
    } catch (error) {
      if (!mounted) return;
      setState(() => _isLoggingOut = false);
      _showMessage('Unable to log out: $error', isError: true);
    }
  }

  String _initials(String name) {
    final parts =
        name.trim().split(RegExp(r'\s+')).where((part) => part.isNotEmpty);
    if (parts.isEmpty) return 'U';
    final values = parts.toList();
    if (values.length == 1) return values.first.substring(0, 1).toUpperCase();
    return '${values.first[0]}${values.last[0]}'.toUpperCase();
  }

  String _prettyRole(String role) {
    switch (role.trim().toLowerCase()) {
      case 'customer':
        return 'Customer';
      case 'hallowner':
      case 'hall_owner':
        return 'Hall Owner';
      case 'admin':
        return 'Admin';
      case '':
        return 'Account';
      default:
        return role
            .trim()
            .replaceAll('_', ' ')
            .split(RegExp(r'\s+'))
            .map(
              (word) => word.isEmpty
                  ? word
                  : '${word[0].toUpperCase()}${word.substring(1).toLowerCase()}',
            )
            .join(' ');
    }
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: isError ? _logoutRed : _royalPurple,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _lavender,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: Colors.white,
        title: const Text(
          'My Profile',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        flexibleSpace: const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [_deepPurple, _royalPurple],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 15),
            child: _buildBrand(compact: MediaQuery.sizeOf(context).width < 430),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(2),
          child: Container(
            height: 2,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0x00E7C46A), _gold, Color(0x00E7C46A)],
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        top: false,
        child: FutureBuilder<UserModel?>(
          future: _profileFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(color: _royalPurple),
              );
            }
            if (snapshot.hasError) {
              return _buildMessageState(
                icon: Icons.cloud_off_rounded,
                title: 'Could not load profile',
                message: 'Please check your connection and try again.',
                buttonText: 'Try again',
                onPressed: _reloadProfile,
              );
            }
            final user = snapshot.data;
            if (user == null) {
              return _buildMessageState(
                icon: Icons.person_off_outlined,
                title: 'Profile unavailable',
                message: 'Sign in again to view your account information.',
                buttonText: 'Refresh',
                onPressed: _reloadProfile,
              );
            }

            final firebaseUser = _authService.currentFirebaseUser;
            return RefreshIndicator(
              color: _royalPurple,
              onRefresh: _reloadProfile,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final horizontalPadding = constraints.maxWidth >= 1000
                      ? 32.0
                      : constraints.maxWidth >= 650
                          ? 24.0
                          : 15.0;
                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      16,
                      horizontalPadding,
                      30,
                    ),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1040),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildProfileHero(
                                user,
                                photoUrl: firebaseUser?.photoURL,
                              ),
                              const SizedBox(height: 22),
                              _buildSectionHeader(
                                icon: Icons.person_rounded,
                                title: 'Personal Information',
                                subtitle: 'Your account details',
                                action: OutlinedButton.icon(
                                  onPressed: () => _editProfile(user),
                                  icon:
                                      const Icon(Icons.edit_rounded, size: 17),
                                  label: const Text('Edit Profile'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: _royalPurple,
                                    side: const BorderSide(
                                      color: _royalPurple,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 15,
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              _buildInformationCard(
                                icon: Icons.person_outline_rounded,
                                label: 'Full name',
                                value: user.name,
                              ),
                              _buildInformationCard(
                                icon: Icons.mail_outline_rounded,
                                label: 'Email address',
                                value: user.email,
                              ),
                              _buildInformationCard(
                                icon: Icons.phone_outlined,
                                label: 'Phone number',
                                value: user.phone,
                              ),
                              _buildInformationCard(
                                icon: Icons.verified_user_outlined,
                                label: 'Account type',
                                value: _prettyRole(user.role),
                                isAccountType: true,
                              ),
                              const SizedBox(height: 23),
                              _buildSectionHeader(
                                icon: Icons.bolt_rounded,
                                title: 'Quick Access',
                                subtitle:
                                    'Manage your wedding bookings and account',
                              ),
                              const SizedBox(height: 12),
                              _buildActionCard(
                                icon: Icons.calendar_month_rounded,
                                title: 'My Bookings',
                                subtitle:
                                    'View your booking requests and status',
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const MyBookingsScreen(),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 11),
                              _buildActionCard(
                                icon: Icons.notifications_active_outlined,
                                title: 'Notifications',
                                subtitle:
                                    'Updates about bookings, payments and events',
                                iconBackground: const Color(0xFFFFF1D5),
                                iconColor: const Color(0xFFB87908),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const NotificationsScreen(),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 11),
                              _buildActionCard(
                                icon: Icons.lock_outline_rounded,
                                title: 'Change Password',
                                subtitle: 'Update your account password',
                                onTap: _changePassword,
                              ),
                              const SizedBox(height: 25),
                              _buildLogoutCard(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBrand({required bool compact}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!compact) ...[
          SizedBox(
            width: 37,
            height: 26,
            child: Stack(
              children: [
                Positioned(
                  left: 0,
                  top: 2,
                  child: _brandRing(),
                ),
                Positioned(
                  left: 14,
                  top: 2,
                  child: _brandRing(),
                ),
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
                fontSize: compact ? 9 : 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.3,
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

  Widget _brandRing() {
    return Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: _gold, width: 2.2),
      ),
    );
  }

  Widget _buildProfileHero(UserModel user, {String? photoUrl}) {
    final displayName = user.name.trim().isEmpty ? 'Name not set' : user.name;
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 600;
        return Container(
          height: compact ? 260 : 222,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: _gold.withValues(alpha: 0.85)),
            gradient: const LinearGradient(
              colors: [_royalPurple, _deepPurple],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            boxShadow: [
              BoxShadow(
                color: _deepPurple.withValues(alpha: 0.16),
                blurRadius: 19,
                offset: const Offset(0, 7),
              ),
            ],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                width: constraints.maxWidth * 0.53,
                child: Image.asset(
                  'assets/images/banners/login_wedding_bg.jpg',
                  fit: BoxFit.cover,
                  alignment: Alignment.centerRight,
                  cacheWidth: 900,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Color(0xFF542080),
                      Color(0xF22D084B),
                      Color(0x402D084B),
                    ],
                    stops: [0, 0.62, 1],
                  ),
                ),
              ),
              if (compact)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 14,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildAvatar(user, photoUrl),
                      const SizedBox(height: 10),
                      Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user.email.isEmpty ? 'Email not added' : user.email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 11),
                      _accountBadge(user.role),
                    ],
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 38),
                  child: Row(
                    children: [
                      _buildAvatar(user, photoUrl),
                      const SizedBox(width: 22),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 25,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              user.email.isEmpty
                                  ? 'Email not added'
                                  : user.email,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 15),
                            _accountBadge(user.role),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAvatar(UserModel user, String? photoUrl) {
    final photo = photoUrl?.trim() ?? '';
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: _gold, width: 3),
          ),
          child: CircleAvatar(
            radius: 45,
            backgroundColor: Colors.white.withValues(alpha: 0.15),
            child: photo.isNotEmpty
                ? ClipOval(
                    child: Image.network(
                      photo,
                      width: 90,
                      height: 90,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _avatarInitial(user.name),
                    ),
                  )
                : _avatarInitial(user.name),
          ),
        ),
        Positioned(
          right: -2,
          bottom: 0,
          child: Material(
            color: _gold,
            shape: const CircleBorder(),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => _editProfile(user),
              child: const Padding(
                padding: EdgeInsets.all(7),
                child: Icon(
                  Icons.camera_alt_rounded,
                  color: _deepPurple,
                  size: 17,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _avatarInitial(String name) {
    return Text(
      _initials(name),
      style: const TextStyle(
        color: Colors.white,
        fontSize: 30,
        fontWeight: FontWeight.w900,
      ),
    );
  }

  Widget _accountBadge(String role) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _gold.withValues(alpha: 0.9)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.workspace_premium_rounded,
            color: _gold,
            size: 17,
          ),
          const SizedBox(width: 7),
          Text(
            '${_prettyRole(role)} Account',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? action,
  }) {
    return Row(
      children: [
        Icon(icon, color: _royalPurple, size: 26),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: _deepPurple,
                  fontSize: 19,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                subtitle,
                style: const TextStyle(
                  color: Color(0xFF655D6C),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        if (action != null) ...[
          const SizedBox(width: 8),
          action,
        ],
      ],
    );
  }

  Widget _buildInformationCard({
    required IconData icon,
    required String label,
    required String value,
    bool isAccountType = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _royalPurple.withValues(alpha: 0.11)),
        boxShadow: [
          BoxShadow(
            color: _deepPurple.withValues(alpha: 0.055),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: _lightPurple,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: _royalPurple, size: 23),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFF6D6574),
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value.trim().isEmpty ? 'Not added' : value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isAccountType ? _royalPurple : _deepPurple,
                    fontSize: 15,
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

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color iconColor = _royalPurple,
    Color iconBackground = _lightPurple,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _royalPurple.withValues(alpha: 0.11)),
            boxShadow: [
              BoxShadow(
                color: _deepPurple.withValues(alpha: 0.05),
                blurRadius: 11,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: iconBackground,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: _deepPurple,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF665F6D),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              const Icon(
                Icons.chevron_right_rounded,
                color: Color(0xFF83798C),
                size: 24,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLogoutCard() {
    return Material(
      color: const Color(0xFFFFFBFB),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: _isLoggingOut ? null : _logout,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _logoutRed),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE6E8),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.logout_rounded,
                  color: _logoutRed,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Logout',
                      style: TextStyle(
                        color: _logoutRed,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Sign out from your account',
                      style: TextStyle(
                        color: Color(0xFF665F6D),
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              if (_isLoggingOut)
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: _logoutRed,
                  ),
                )
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: _logoutRed,
                  size: 24,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMessageState({
    required IconData icon,
    required String title,
    required String message,
    required String buttonText,
    required VoidCallback onPressed,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: _royalPurple, size: 48),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                color: _deepPurple,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF665F6D)),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                backgroundColor: _royalPurple,
                foregroundColor: Colors.white,
              ),
              child: Text(buttonText),
            ),
          ],
        ),
      ),
    );
  }
}
