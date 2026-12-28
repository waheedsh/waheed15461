
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/auth_service.dart';
import '../customer/home_screen.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();

  final nameController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  final AuthService _authService = AuthService();

  bool isPasswordVisible = false;
  bool isConfirmPasswordVisible = false;
  bool isLoading = false;

  String selectedRole = 'Customer';

  static const Color primary = Color(0xFF7816A8);
  static const Color darkPurple = Color(0xFF351044);
  static const Color gold = Color(0xFFE9BD57);
  static const Color cream = Color(0xFFFFFCF7);

  static const String backgroundImage =
      'assets/images/banners/login_wedding_bg.jpg';

  // TYPOGRAPHY
  TextStyle headingStyle({
    double size = 25,
    Color color = darkPurple,
    FontWeight weight = FontWeight.bold,
    FontStyle style = FontStyle.normal,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: size,
      color: color,
      fontWeight: weight,
      fontStyle: style,
      height: 1.2,
    );
  }

  TextStyle bodyStyle({
    double size = 14,
    Color color = darkPurple,
    FontWeight weight = FontWeight.normal,
  }) {
    return GoogleFonts.lora(
      fontSize: size,
      color: color,
      fontWeight: weight,
      height: 1.45,
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    emailController.dispose();
    phoneController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  // ==========================================
  // NAME VALIDATION: LETTERS AND SPACES ONLY
  // ==========================================

  String? validateName(String? value) {
    final name = value?.trim() ?? '';

    if (name.isEmpty) {
      return 'Please enter your full name.';
    }

    if (name.length < 3) {
      return 'Name must contain at least 3 characters.';
    }

    if (name.length > 50) {
      return 'Name cannot exceed 50 characters.';
    }

    final nameRegex = RegExp(
      r"^[A-Za-z]+(?:[ '-][A-Za-z]+)*$",
    );

    if (!nameRegex.hasMatch(name)) {
      return 'Use letters and spaces only.';
    }

    return null;
  }

  // ==========================================
  // PAKISTANI PHONE: EXACTLY 11 DIGITS
  // ==========================================

  String? validatePhone(String? value) {
    final phone = value?.trim() ?? '';

    if (phone.isEmpty) {
      return 'Please enter your phone number.';
    }

    if (!RegExp(r'^03\d{9}$').hasMatch(phone)) {
      return 'Enter a valid 11-digit number (03XXXXXXXXX).';
    }

    return null;
  }

  // ==========================================
  // PASSWORD VALIDATION
  // ==========================================

  String? validatePassword(String? value) {
    final password = value ?? '';

    if (password.isEmpty) {
      return 'Please create a password.';
    }

    if (password.length < 8) {
      return 'Password must contain at least 8 characters.';
    }

    if (!RegExp(r'[A-Z]').hasMatch(password)) {
      return 'Include at least one uppercase letter.';
    }

    if (!RegExp(r'[a-z]').hasMatch(password)) {
      return 'Include at least one lowercase letter.';
    }

    if (!RegExp(r'[0-9]').hasMatch(password)) {
      return 'Include at least one number.';
    }

    return null;
  }

  // ==========================================
  // CONFIRM PASSWORD VALIDATION
  // ==========================================

  String? validateConfirmPassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password.';
    }

    if (value != passwordController.text) {
      return 'Passwords do not match.';
    }

    return null;
  }

  // ==========================================
  // FIREBASE REGISTRATION
  // ==========================================

  Future<void> register() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      isLoading = true;
    });

    try {
      final role = selectedRole == 'Hall Owner'
          ? 'hallOwner'
          : 'customer';

      await _authService.register(
        name: nameController.text.trim(),
        email: emailController.text.trim().toLowerCase(),
        phone: phoneController.text.trim(),
        password: passwordController.text,
        role: role,
      );

      if (!mounted) return;

      _showMessage(
        'Account created successfully!',
        isError: false,
      );

      await Future.delayed(
        const Duration(milliseconds: 700),
      );

      if (!mounted) return;

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (context) => const HomeScreen(),
        ),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message = 'Registration failed. Please try again.';

      switch (e.code) {
        case 'email-already-in-use':
          message = 'This email is already registered.';
          break;

        case 'invalid-email':
          message = 'Please enter a valid email address.';
          break;

        case 'weak-password':
          message = 'Password is too weak.';
          break;

        case 'operation-not-allowed':
          message =
              'Email/Password authentication is disabled in Firebase.';
          break;

        case 'network-request-failed':
          message =
              'Network error. Please check your internet connection.';
          break;

        default:
          message = e.message ?? message;
      }

      _showMessage(message, isError: true);
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Something went wrong. Please try again.',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  // ==========================================
  // SNACKBAR
  // ==========================================

  void _showMessage(
    String message, {
    required bool isError,
  }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
          backgroundColor:
              isError ? Colors.red.shade700 : Colors.green.shade700,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          content: Text(
            message,
            style: bodyStyle(
              color: Colors.white,
              size: 13,
            ),
          ),
        ),
      );
  }

  // ==========================================
  // BACKGROUND
  // ==========================================

  Widget _buildBackground() {
    return Positioned.fill(
      child: Image.asset(
        backgroundImage,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [darkPurple, primary, darkPurple],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
          );
        },
      ),
    );
  }

  // ==========================================
  // PURPLE OVERLAY
  // ==========================================

  Widget _buildOverlay() {
    return Positioned.fill(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              darkPurple.withValues(alpha: 0.91),
              darkPurple.withValues(alpha: 0.78),
              darkPurple.withValues(alpha: 0.57),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // LOGO
  // ==========================================

  Widget _buildLogo({bool compact = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: compact ? 48 : 60,
          width: compact ? 48 : 60,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: gold,
              width: 1.3,
            ),
          ),
          child: Icon(
            Icons.favorite_rounded,
            color: gold,
            size: compact ? 28 : 35,
          ),
        ),
        const SizedBox(width: 12),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SMART',
              style: headingStyle(
                size: compact ? 12 : 14,
                color: Colors.white,
              ).copyWith(letterSpacing: 3),
            ),
            Text(
              'Wedding Hall',
              style: headingStyle(
                size: compact ? 19 : 24,
                color: gold,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================
  // FEATURE CARD
  // ==========================================

  Widget _featureCard(
    IconData icon,
    String title,
    String subtitle, {
    bool compact = false,
  }) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 5,
          vertical: compact ? 10 : 15,
        ),
        decoration: BoxDecoration(
          color: darkPurple.withValues(alpha: 0.80),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: gold),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: gold,
              size: compact ? 23 : 29,
            ),
            SizedBox(height: compact ? 6 : 9),
            Text(
              title,
              textAlign: TextAlign.center,
              style: headingStyle(
                size: compact ? 11 : 14,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: bodyStyle(
                size: compact ? 9 : 11,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // LEFT BRAND PANEL
  // ==========================================

  Widget _buildBrandPanel({bool compact = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _buildLogo(compact: compact),

        SizedBox(height: compact ? 25 : 45),

        Text(
          'Create Your',
          style: headingStyle(
            size: compact ? 34 : 47,
            color: Colors.white,
            weight: FontWeight.w500,
          ),
        ),

        Text(
          'Dream',
          style: headingStyle(
            size: compact ? 57 : 72,
            color: gold,
            style: FontStyle.italic,
          ),
        ),

        Text(
          'Wedding Account',
          style: headingStyle(
            size: compact ? 30 : 40,
            color: Colors.white,
            weight: FontWeight.w500,
          ),
        ),

        SizedBox(height: compact ? 15 : 22),

        Container(
          width: compact ? 210 : 285,
          height: 2,
          color: gold,
        ),

        SizedBox(height: compact ? 15 : 23),

        Text(
          'Join Smart Wedding Hall to discover, '
          'book and manage beautiful wedding venues '
          'for your special celebrations.',
          style: bodyStyle(
            size: compact ? 12 : 15,
            color: Colors.white,
          ).copyWith(height: 1.7),
        ),

        SizedBox(height: compact ? 22 : 35),

        Row(
          children: [
            _featureCard(
              Icons.apartment_rounded,
              'Premium',
              'Venues',
              compact: compact,
            ),
            const SizedBox(width: 10),
            _featureCard(
              Icons.event_available_rounded,
              'Easy',
              'Booking',
              compact: compact,
            ),
            const SizedBox(width: 10),
            _featureCard(
              Icons.verified_user_rounded,
              'Secure',
              '& Reliable',
              compact: compact,
            ),
          ],
        ),
      ],
    );
  }

  // ==========================================
  // SECTION LABEL
  // ==========================================

  Widget _sectionLabel(
    String title, {
    required IconData icon,
    bool compact = false,
  }) {
    return Row(
      children: [
        Icon(
          icon,
          color: primary,
          size: compact ? 17 : 19,
        ),
        const SizedBox(width: 7),
        Text(
          title,
          style: headingStyle(
            size: compact ? 12 : 14,
            color: darkPurple,
          ),
        ),
      ],
    );
  }

  // ==========================================
  // INPUT DECORATION
  // ==========================================

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
    bool compact = false,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: bodyStyle(
        size: compact ? 11 : 13,
        color: darkPurple.withValues(alpha: 0.48),
      ),
      prefixIcon: Icon(
        icon,
        color: primary,
        size: compact ? 19 : 21,
      ),
      suffixIcon: suffix,
      filled: true,
      fillColor: cream,
      contentPadding: EdgeInsets.symmetric(
        horizontal: 15,
        vertical: compact ? 12 : 16,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: gold.withValues(alpha: 0.5),
        ),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(
          color: gold.withValues(alpha: 0.6),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: primary,
          width: 1.6,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(
          color: Colors.red,
          width: 1.5,
        ),
      ),
    );
  }

  // ==========================================
  // REUSABLE TEXT FIELD
  // ==========================================

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction textInputAction = TextInputAction.next,
    List<TextInputFormatter>? inputFormatters,
    bool obscureText = false,
    Widget? suffix,
    bool compact = false,
    TextCapitalization capitalization = TextCapitalization.none,
    void Function(String)? onSubmitted,
    void Function(String)? onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(
          label,
          icon: icon,
          compact: compact,
        ),
        SizedBox(height: compact ? 6 : 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          inputFormatters: inputFormatters,
          obscureText: obscureText,
          textCapitalization: capitalization,
          style: bodyStyle(
            size: compact ? 12 : 14,
          ),
          onFieldSubmitted: onSubmitted,
          onChanged: onChanged,
          decoration: _inputDecoration(
            hint: hint,
            icon: icon,
            suffix: suffix,
            compact: compact,
          ),
          validator: validator,
        ),
      ],
    );
  }

  // ==========================================
  // ACCOUNT TYPE CARD
  // ==========================================

  Widget _roleCard({
    required String title,
    required String subtitle,
    required IconData icon,
    bool compact = false,
  }) {
    final isSelected = selectedRole == title;

    return Expanded(
      child: GestureDetector(
        onTap: isLoading
            ? null
            : () {
                setState(() {
                  selectedRole = title;
                });
              },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: EdgeInsets.all(compact ? 10 : 14),
          decoration: BoxDecoration(
            gradient: isSelected
                ? const LinearGradient(
                    colors: [primary, darkPurple],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  )
                : null,
            color: isSelected ? null : cream,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isSelected ? gold : gold.withValues(alpha: 0.55),
              width: isSelected ? 1.7 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Icon(
                    icon,
                    color: isSelected ? gold : primary,
                    size: compact ? 22 : 27,
                  ),
                  Icon(
                    isSelected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: isSelected
                        ? gold
                        : darkPurple.withValues(alpha: 0.4),
                  ),
                ],
              ),
              SizedBox(height: compact ? 7 : 11),
              Text(
                title,
                style: headingStyle(
                  size: compact ? 13 : 16,
                  color: isSelected ? Colors.white : darkPurple,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: bodyStyle(
                  size: compact ? 9 : 11,
                  color: isSelected
                      ? Colors.white.withValues(alpha: 0.85)
                      : darkPurple.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==========================================
  // CARD HEADING
  // ==========================================

  Widget _buildCardHeading({bool compact = false}) {
    return Column(
      children: [
        Container(
          height: compact ? 48 : 58,
          width: compact ? 48 : 58,
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: gold, width: 1.3),
          ),
          child: Icon(
            Icons.person_add_alt_1_rounded,
            color: primary,
            size: compact ? 27 : 33,
          ),
        ),
        SizedBox(height: compact ? 9 : 13),
        Text(
          'Smart Wedding Hall',
          textAlign: TextAlign.center,
          style: headingStyle(
            size: compact ? 19 : 23,
          ),
        ),
        SizedBox(height: compact ? 9 : 12),
        Container(
          width: 100,
          height: 2,
          color: gold,
        ),
        SizedBox(height: compact ? 12 : 18),
        Text(
          'Create Your Account',
          textAlign: TextAlign.center,
          style: headingStyle(
            size: compact ? 27 : 34,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Join us and make your wedding planning easier',
          textAlign: TextAlign.center,
          style: bodyStyle(
            size: compact ? 11 : 13,
            color: darkPurple.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }

  // ==========================================
  // REGISTRATION CARD
  // ==========================================

  Widget _buildRegisterCard({bool compact = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 21 : 30,
        vertical: compact ? 17 : 24,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: gold, width: 1.3),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 30,
            offset: const Offset(0, 13),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildCardHeading(compact: compact),

            SizedBox(height: compact ? 15 : 23),

            // FULL NAME
            _buildTextField(
              controller: nameController,
              label: 'Full Name',
              hint: 'Enter your full name',
              icon: Icons.person_outline_rounded,
              compact: compact,
              capitalization: TextCapitalization.words,
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  RegExp(r"[a-zA-Z '-]"),
                ),
                LengthLimitingTextInputFormatter(50),
              ],
              validator: validateName,
            ),

            SizedBox(height: compact ? 12 : 17),

            // EMAIL
            _buildTextField(
              controller: emailController,
              label: 'Email Address',
              hint: 'example@gmail.com',
              icon: Icons.email_outlined,
              keyboardType: TextInputType.emailAddress,
              compact: compact,
              validator: AuthService.validateRegistrationEmail,
            ),

            SizedBox(height: compact ? 12 : 17),

            // PHONE NUMBER
            _buildTextField(
              controller: phoneController,
              label: 'Phone Number',
              hint: '03XXXXXXXXX',
              icon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
              compact: compact,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              validator: validatePhone,
            ),

            SizedBox(height: compact ? 17 : 23),

            // ACCOUNT TYPE
            Text(
              'Choose Account Type',
              style: headingStyle(
                size: compact ? 18 : 21,
              ),
            ),

            const SizedBox(height: 5),

            Text(
              'Select how you want to use Smart Wedding Hall.',
              style: bodyStyle(
                size: compact ? 10 : 12,
                color: darkPurple.withValues(alpha: 0.7),
              ),
            ),

            SizedBox(height: compact ? 11 : 15),

            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _roleCard(
                  title: 'Customer',
                  subtitle: 'Find and book beautiful wedding halls.',
                  icon: Icons.person_search_rounded,
                  compact: compact,
                ),
                const SizedBox(width: 10),
                _roleCard(
                  title: 'Hall Owner',
                  subtitle: 'List and manage your wedding hall.',
                  icon: Icons.business_rounded,
                  compact: compact,
                ),
              ],
            ),

            SizedBox(height: compact ? 17 : 23),

            // ACCOUNT SECURITY
            Text(
              'Account Security',
              style: headingStyle(
                size: compact ? 18 : 21,
              ),
            ),

            const SizedBox(height: 5),

            Text(
              'Create a secure password for your account.',
              style: bodyStyle(
                size: compact ? 10 : 12,
                color: darkPurple.withValues(alpha: 0.7),
              ),
            ),

            SizedBox(height: compact ? 12 : 17),

            // PASSWORD
            _buildTextField(
              controller: passwordController,
              label: 'Password',
              hint: 'Create a password',
              icon: Icons.lock_outline_rounded,
              obscureText: !isPasswordVisible,
              compact: compact,
              suffix: IconButton(
                onPressed: () {
                  setState(() {
                    isPasswordVisible = !isPasswordVisible;
                  });
                },
                icon: Icon(
                  isPasswordVisible
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: primary,
                ),
              ),
              validator: validatePassword,
            ),

            SizedBox(height: compact ? 12 : 17),

            // CONFIRM PASSWORD
            _buildTextField(
              controller: confirmPasswordController,
              label: 'Confirm Password',
              hint: 'Enter password again',
              icon: Icons.lock_reset_outlined,
              obscureText: !isConfirmPasswordVisible,
              compact: compact,
              textInputAction: TextInputAction.done,
              suffix: IconButton(
                onPressed: () {
                  setState(() {
                    isConfirmPasswordVisible =
                        !isConfirmPasswordVisible;
                  });
                },
                icon: Icon(
                  isConfirmPasswordVisible
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  color: primary,
                ),
              ),
              onSubmitted: (_) {
                if (!isLoading) register();
              },
              validator: validateConfirmPassword,
            ),

            SizedBox(height: compact ? 15 : 20),

            // SECURITY INFORMATION
            Container(
              padding: EdgeInsets.all(compact ? 11 : 14),
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: gold.withValues(alpha: 0.55),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.verified_user_outlined,
                    color: primary,
                    size: 22,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Your account information is securely stored '
                      'and used to provide the right features for '
                      'your selected account type.',
                      style: bodyStyle(
                        size: compact ? 10 : 12,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: compact ? 15 : 20),

            // CREATE ACCOUNT BUTTON
            SizedBox(
              height: compact ? 49 : 56,
              child: ElevatedButton(
                onPressed: isLoading ? null : register,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      primary.withValues(alpha: 0.6),
                  elevation: 5,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                    side: const BorderSide(
                      color: gold,
                      width: 1.3,
                    ),
                  ),
                ),
                child: isLoading
                    ? const SizedBox(
                        height: 23,
                        width: 23,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.3,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.person_add_alt_1_rounded,
                            size: 21,
                          ),
                          const SizedBox(width: 10),
                          Text(
                            'Create Account',
                            style: headingStyle(
                              size: compact ? 16 : 18,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 19,
                          ),
                        ],
                      ),
              ),
            ),

            SizedBox(height: compact ? 12 : 18),

            
// SIGN IN LINK
InkWell(
  borderRadius: BorderRadius.circular(12),
  onTap: isLoading
      ? null
      : () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) => const LoginScreen(),
            ),
          );
        },
  child: Padding(
    padding: const EdgeInsets.symmetric(
      vertical: 12,
      horizontal: 8,
    ),
    child: Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Already have an account?',
          style: bodyStyle(
            size: 13,
            color: darkPurple.withValues(alpha: 0.8),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          'Sign In',
          style: headingStyle(
            size: 15,
            color: primary,
          ),
        ),
      ],
    ),
  ),
),


            // ROLE INFORMATION
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cream,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: gold.withValues(alpha: 0.5),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.lightbulb_outline_rounded,
                    color: gold,
                    size: 21,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      'Tip: Choose Customer to find and book wedding '
                      'halls. Choose Hall Owner to list and manage '
                      'your own hall.',
                      style: bodyStyle(
                        size: compact ? 10 : 11,
                        color: darkPurple.withValues(alpha: 0.8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==========================================
  // TOP LABEL
  // ==========================================

  Widget _buildTopLabel() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 17,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: darkPurple.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: gold),
      ),
      child: Text(
        'Book  •  Manage  •  Celebrate',
        style: headingStyle(
          size: 13,
          color: Colors.white,
        ),
      ),
    );
  }

  // ==========================================
  // RESPONSIVE BUILD + SCROLLING
  // ==========================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: darkPurple,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;

            final isDesktop = width >= 1050;
            final compact = height < 850;

            return Stack(
              children: [
                _buildBackground(),
                _buildOverlay(),

                if (isDesktop)
                  Positioned.fill(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                        vertical: 25,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: height - 50,
                        ),
                        child: Center(
                          child: Container(
                            constraints: const BoxConstraints(
                              maxWidth: 1550,
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: width < 1200 ? 25 : 55,
                              vertical: 15,
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  flex: 5,
                                  child: Padding(
                                    padding: const EdgeInsets.only(
                                      right: 35,
                                    ),
                                    child: _buildBrandPanel(
                                      compact: compact,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  flex: 6,
                                  child: Center(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 590,
                                      ),
                                      child: _buildRegisterCard(
                                        compact: compact,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  Positioned.fill(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        18,
                        20,
                        18,
                        35,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: 600,
                          ),
                          child: Column(
                            children: [
                              _buildLogo(),
                              const SizedBox(height: 22),
                              _buildRegisterCard(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                if (isDesktop)
                  Positioned(
                    top: 12,
                    right: 22,
                    child: _buildTopLabel(),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
