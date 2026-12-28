
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/auth_service.dart';
import '../admin/admin_dashboard_screen.dart';
import '../customer/home_screen.dart';
import '../owner/owner_dashboard_screen.dart';
import 'forgot_password_screen.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final AuthService _authService = AuthService();
  final _formKey = GlobalKey<FormState>();

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLoading = false;
  bool obscurePassword = true;

  static const Color primary = Color(0xFF7816A8);
  static const Color darkPurple = Color(0xFF351044);
  static const Color gold = Color(0xFFE9BD57);
  static const Color cream = Color(0xFFFFFCF7);

  static const String backgroundImage =
      'assets/images/banners/login_wedding_bg.jpg';

  // Luxury typography
  TextStyle headingStyle({
    double size = 30,
    Color color = darkPurple,
    FontWeight weight = FontWeight.w700,
    FontStyle style = FontStyle.normal,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: size,
      color: color,
      fontWeight: weight,
      fontStyle: style,
      height: 1.15,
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
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  // Firebase Authentication
  Future<void> login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isLoading = true);

    try {
      final user = await _authService.login(
        email: emailController.text.trim().toLowerCase(),
        password: passwordController.text,
      );

      if (!mounted) return;

      Widget? destination;

      switch (user.role) {
        case 'customer':
          destination = const HomeScreen();
          break;

        case 'hallOwner':
          destination = const OwnerDashboardScreen();
          break;

        case 'admin':
          destination = const AdminDashboardScreen();
          break;

        default:
          await _authService.logout();

          if (!mounted) return;

          showMessage('Invalid user role.', isError: true);
          return;
      }

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => destination!,
        ),
        (route) => false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      showMessage(
        getFirebaseErrorMessage(e),
        isError: true,
      );
    } catch (e) {
      if (!mounted) return;

      showMessage(
        'Login failed. Please check your account and try again.',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  String getFirebaseErrorMessage(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-credential':
      case 'wrong-password':
        return 'Email or password is incorrect.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-not-found':
        return 'No account found with this email.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'user-disabled':
        return 'This account has been disabled.';
      default:
        return error.message ?? 'Login failed. Please try again.';
    }
  }

  void showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            message,
            style: bodyStyle(
              color: Colors.white,
            ),
          ),
          backgroundColor:
              isError ? Colors.red.shade700 : Colors.green.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  // Background image
  Widget buildBackground() {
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

  // Purple overlay
  Widget buildOverlay() {
    return Positioned.fill(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [
              darkPurple.withValues(alpha: 0.88),
              darkPurple.withValues(alpha: 0.65),
              darkPurple.withValues(alpha: 0.32),
              darkPurple.withValues(alpha: 0.48),
            ],
          ),
        ),
      ),
    );
  }

  // Brand logo
  Widget buildLogo({bool compact = false}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: compact ? 49 : 65,
          width: compact ? 49 : 65,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: gold, width: 1.5),
            color: Colors.white.withValues(alpha: 0.12),
          ),
          child: Icon(
            Icons.favorite_rounded,
            color: gold,
            size: compact ? 29 : 39,
          ),
        ),
        SizedBox(width: compact ? 10 : 15),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'SMART',
              style: headingStyle(
                size: compact ? 12 : 15,
                color: Colors.white,
                weight: FontWeight.bold,
              ).copyWith(letterSpacing: 3),
            ),
            Text(
              'Wedding Hall',
              style: headingStyle(
                size: compact ? 19 : 26,
                color: gold,
                weight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Feature cards
  Widget buildFeature(
    IconData icon,
    String title,
    String subtitle, {
    bool compact = false,
  }) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: 5,
          vertical: compact ? 10 : 17,
        ),
        decoration: BoxDecoration(
          color: darkPurple.withValues(alpha: 0.80),
          borderRadius: BorderRadius.circular(19),
          border: Border.all(color: gold, width: 1.1),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: gold,
              size: compact ? 24 : 32,
            ),
            SizedBox(height: compact ? 6 : 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: headingStyle(
                size: compact ? 12 : 15,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: bodyStyle(
                size: compact ? 10 : 12,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Left side welcome panel
  Widget buildBrandPanel({bool compact = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        buildLogo(compact: compact),

        SizedBox(height: compact ? 24 : 45),

        Text(
          'Find Your',
          style: headingStyle(
            size: compact ? 37 : 54,
            color: Colors.white,
            weight: FontWeight.w500,
          ),
        ),

        Text(
          'Perfect',
          style: headingStyle(
            size: compact ? 57 : 78,
            color: gold,
            weight: FontWeight.bold,
            style: FontStyle.italic,
          ),
        ),

        Text(
          'Wedding Venue',
          style: headingStyle(
            size: compact ? 34 : 49,
            color: Colors.white,
            weight: FontWeight.w500,
          ),
        ),

        SizedBox(height: compact ? 15 : 23),

        Container(
          width: compact ? 230 : 300,
          height: 2,
          decoration: const BoxDecoration(
            color: gold,
            boxShadow: [
              BoxShadow(
                color: gold,
                blurRadius: 7,
              ),
            ],
          ),
        ),

        SizedBox(height: compact ? 14 : 23),

        Text(
          'Discover, Book and Manage the Best '
          'Wedding Halls for Your Special Day.',
          style: bodyStyle(
            size: compact ? 13 : 17,
            color: Colors.white,
          ),
        ),

        SizedBox(height: compact ? 22 : 36),

        Row(
          children: [
            buildFeature(
              Icons.apartment_rounded,
              'Premium',
              'Venues',
              compact: compact,
            ),
            const SizedBox(width: 12),
            buildFeature(
              Icons.event_available_rounded,
              'Easy',
              'Booking',
              compact: compact,
            ),
            const SizedBox(width: 12),
            buildFeature(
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

  // Login card heading
  Widget buildWelcomeHeading({bool compact = false}) {
    return Column(
      children: [
        Container(
          height: compact ? 55 : 70,
          width: compact ? 55 : 70,
          decoration: BoxDecoration(
            color: primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: gold, width: 1.4),
          ),
          child: Icon(
            Icons.favorite_rounded,
            color: primary,
            size: compact ? 31 : 39,
          ),
        ),

        SizedBox(height: compact ? 10 : 15),

        Text(
          'Smart Wedding Hall',
          textAlign: TextAlign.center,
          style: headingStyle(
            size: compact ? 20 : 26,
            color: darkPurple,
          ),
        ),

        SizedBox(height: compact ? 10 : 15),

        Container(
          width: 110,
          height: 2,
          color: gold,
        ),

        SizedBox(height: compact ? 14 : 22),

        Text(
          'Welcome Back!',
          textAlign: TextAlign.center,
          style: headingStyle(
            size: compact ? 33 : 43,
            color: darkPurple,
            weight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 7),

        Text(
          'Sign in to your account',
          textAlign: TextAlign.center,
          style: bodyStyle(
            size: compact ? 13 : 16,
            color: darkPurple,
          ),
        ),
      ],
    );
  }

  // Input decoration
  InputDecoration inputDecoration({
    required String hint,
    required IconData icon,
    Widget? suffix,
    bool compact = false,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: bodyStyle(
        size: compact ? 12 : 15,
        color: darkPurple.withValues(alpha: 0.52),
      ),
      prefixIcon: Icon(
        icon,
        color: primary,
        size: compact ? 20 : 24,
      ),
      suffixIcon: suffix,
      filled: true,
      fillColor: cream,
      contentPadding: EdgeInsets.symmetric(
        horizontal: 17,
        vertical: compact ? 13 : 20,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide(
          color: gold.withValues(alpha: 0.65),
        ),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(
          color: primary,
          width: 1.6,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(color: Colors.red),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: const BorderSide(
          color: Colors.red,
          width: 1.5,
        ),
      ),
    );
  }

  // Complete login card
  Widget buildLoginCard({bool compact = false}) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 24 : 35,
        vertical: compact ? 19 : 29,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(32),
        border: Border.all(
          color: gold,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.23),
            blurRadius: 35,
            offset: const Offset(0, 15),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            buildWelcomeHeading(compact: compact),

            SizedBox(height: compact ? 18 : 27),

            Text(
              'EMAIL ADDRESS',
              style: headingStyle(
                size: compact ? 11 : 13,
                color: darkPurple,
              ).copyWith(letterSpacing: 1.2),
            ),

            SizedBox(height: compact ? 7 : 10),

            TextFormField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              style: bodyStyle(
                size: compact ? 13 : 15,
              ),
              decoration: inputDecoration(
                hint: 'Enter your email address',
                icon: Icons.email_outlined,
                compact: compact,
              ),
              validator: (value) {
                final email = value?.trim() ?? '';

                if (email.isEmpty) {
                  return 'Please enter your email.';
                }

                if (!RegExp(
                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                ).hasMatch(email)) {
                  return 'Please enter a valid email address.';
                }

                return null;
              },
            ),

            SizedBox(height: compact ? 14 : 21),

            Text(
              'PASSWORD',
              style: headingStyle(
                size: compact ? 11 : 13,
                color: darkPurple,
              ).copyWith(letterSpacing: 1.2),
            ),

            SizedBox(height: compact ? 7 : 10),

            TextFormField(
              controller: passwordController,
              obscureText: obscurePassword,
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              style: bodyStyle(
                size: compact ? 13 : 15,
              ),
              onFieldSubmitted: (_) {
                if (!isLoading) login();
              },
              decoration: inputDecoration(
                hint: 'Enter your password',
                icon: Icons.lock_outline_rounded,
                compact: compact,
                suffix: IconButton(
                  onPressed: () {
                    setState(() {
                      obscurePassword = !obscurePassword;
                    });
                  },
                  icon: Icon(
                    obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: primary,
                  ),
                ),
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'Please enter your password.';
                }

                return null;
              },
            ),

            SizedBox(height: compact ? 3 : 6),

            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const ForgotPasswordScreen(),
                    ),
                  );
                },
                child: Text(
                  'Forgot Password?',
                  style: bodyStyle(
                    size: compact ? 12 : 14,
                    color: primary,
                    weight: FontWeight.bold,
                  ),
                ),
              ),
            ),

            SizedBox(height: compact ? 5 : 10),

            SizedBox(
              height: compact ? 49 : 59,
              child: ElevatedButton(
                onPressed: isLoading ? null : login,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  elevation: 6,
                  shadowColor: primary.withValues(alpha: 0.35),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(19),
                    side: const BorderSide(
                      color: gold,
                      width: 1.4,
                    ),
                  ),
                ),
                child: isLoading
                    ? const SizedBox(
                        height: 23,
                        width: 23,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.login_rounded, size: 23),
                          const SizedBox(width: 12),
                          Text(
                            'Sign In',
                            style: headingStyle(
                              size: compact ? 17 : 21,
                              color: Colors.white,
                              weight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            SizedBox(height: compact ? 13 : 21),

            Row(
              children: [
                Expanded(
                  child: Divider(
                    color: primary.withValues(alpha: 0.25),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    'OR',
                    style: headingStyle(
                      size: compact ? 12 : 15,
                      color: darkPurple.withValues(alpha: 0.7),
                    ),
                  ),
                ),
                Expanded(
                  child: Divider(
                    color: primary.withValues(alpha: 0.25),
                  ),
                ),
              ],
            ),

            SizedBox(height: compact ? 8 : 13),

            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  "Don't have an account?",
                  style: bodyStyle(
                    size: compact ? 11 : 13,
                    color: darkPurple,
                  ),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const RegisterScreen(),
                      ),
                    );
                  },
                  child: Text(
                    'Register Now',
                    style: headingStyle(
                      size: compact ? 13 : 16,
                      color: primary,
                      weight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // Top right label
  Widget buildTopLabel() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 19,
        vertical: 11,
      ),
      decoration: BoxDecoration(
        color: darkPurple.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: gold),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.apartment_rounded,
            color: gold,
            size: 20,
          ),
          const SizedBox(width: 10),
          Text(
            'Book  •  Manage  •  Celebrate',
            style: headingStyle(
              size: 14,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: darkPurple,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final height = constraints.maxHeight;

            final isDesktop = width >= 950;
            final compact = height < 850;

            return Stack(
              children: [
                buildBackground(),
                buildOverlay(),

                if (isDesktop)
                  Positioned.fill(
                    child: Center(
                      child: Container(
                        constraints: const BoxConstraints(
                          maxWidth: 1550,
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: width < 1150 ? 25 : 55,
                          vertical: compact ? 8 : 22,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 6,
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: width < 1150 ? 20 : 45,
                                ),
                                child: buildBrandPanel(
                                  compact: compact,
                                ),
                              ),
                            ),

                            Expanded(
                              flex: 5,
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: 490,
                                    maxHeight: height - 16,
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: SizedBox(
                                      width: 460,
                                      child: buildLoginCard(
                                        compact: compact,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  )
                else
                  Positioned.fill(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 18,
                        vertical: 22,
                      ),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: height - 44,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            buildLogo(),

                            const SizedBox(height: 24),

                            ConstrainedBox(
                              constraints: const BoxConstraints(
                                maxWidth: 490,
                              ),
                              child: buildLoginCard(),
                            ),

                            const SizedBox(height: 22),

                            Text(
                              'BOOK  •  MANAGE  •  CELEBRATE',
                              style: headingStyle(
                                size: 13,
                                color: Colors.white,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                if (isDesktop)
                  Positioned(
                    top: 12,
                    right: 22,
                    child: buildTopLabel(),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
