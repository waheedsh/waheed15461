
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'login_screen.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState
    extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();

  bool isLoading = false;
  bool emailSent = false;

  static const Color primary = Color(0xFF7816A8);
  static const Color darkPurple = Color(0xFF351044);
  static const Color gold = Color(0xFFE9BD57);
  static const Color cream = Color(0xFFFFFCF7);

  TextStyle headingStyle({
    double size = 25,
    Color color = darkPurple,
    FontWeight weight = FontWeight.bold,
  }) {
    return GoogleFonts.playfairDisplay(
      fontSize: size,
      color: color,
      fontWeight: weight,
    );
  }

  TextStyle bodyStyle({
    double size = 14,
    Color color = darkPurple,
  }) {
    return GoogleFonts.lora(
      fontSize: size,
      color: color,
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    super.dispose();
  }

  String? validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Please enter your email address.';
    }

    final emailRegex = RegExp(
      r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
    );

    if (!emailRegex.hasMatch(email)) {
      return 'Please enter a valid email address.';
    }

    return null;
  }

  // ACTUAL FIREBASE PASSWORD RESET
  Future<void> sendResetLink() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      isLoading = true;
      emailSent = false;
    });

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: emailController.text.trim().toLowerCase(),
      );

      if (!mounted) return;

      setState(() {
        emailSent = true;
      });

      _showMessage(
        'If an account exists for this email, a password reset link has been sent. Please check your inbox and spam folder.',
        isError: false,
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message;

      switch (e.code) {
        case 'invalid-email':
          message = 'Please enter a valid email address.';
          break;

        case 'user-not-found':
          message = 'No account was found with this email address.';
          break;

        case 'too-many-requests':
          message =
              'Too many requests. Please wait and try again later.';
          break;

        case 'network-request-failed':
          message =
              'Network error. Please check your internet connection.';
          break;

        case 'operation-not-allowed':
          message =
              'Password reset is not enabled in Firebase Authentication.';
          break;

        default:
          message = e.message ??
              'Unable to send reset email. Please try again.';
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
          backgroundColor:
              isError ? Colors.red.shade700 : Colors.green.shade700,
          duration: const Duration(seconds: 5),
          content: Text(
            message,
            style: bodyStyle(
              color: Colors.white,
              size: 12,
            ),
          ),
        ),
      );
  }

  Widget _buildEmailField() {
    return TextFormField(
      controller: emailController,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.done,
      style: bodyStyle(size: 15),
      onChanged: (_) {
        if (emailSent) {
          setState(() {
            emailSent = false;
          });
        }
      },
      onFieldSubmitted: (_) {
        if (!isLoading) sendResetLink();
      },
      decoration: InputDecoration(
        hintText: 'Enter your registered email',
        hintStyle: bodyStyle(
          size: 13,
          color: darkPurple.withValues(alpha: 0.45),
        ),
        prefixIcon: const Icon(
          Icons.email_outlined,
          color: primary,
        ),
        filled: true,
        fillColor: cream,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 19,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: gold.withValues(alpha: 0.6),
          ),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(
            color: gold.withValues(alpha: 0.6),
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(
            color: primary,
            width: 1.5,
          ),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: Colors.red),
        ),
      ),
      validator: validateEmail,
    );
  }

  Widget _buildResetCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(
          color: gold,
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 25,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 75,
              width: 75,
              decoration: BoxDecoration(
                color: primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: gold),
              ),
              child: const Icon(
                Icons.lock_reset_rounded,
                color: primary,
                size: 40,
              ),
            ),

            const SizedBox(height: 22),

            Text(
              'Forgot Password?',
              textAlign: TextAlign.center,
              style: headingStyle(
                size: 34,
              ),
            ),

            const SizedBox(height: 10),

            Text(
              'No worries! Enter your registered email and '
              'we will help you reset your password.',
              textAlign: TextAlign.center,
              style: bodyStyle(
                size: 14,
                color: darkPurple.withValues(alpha: 0.7),
              ),
            ),

            const SizedBox(height: 32),

            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Email Address',
                style: headingStyle(
                  size: 15,
                ),
              ),
            ),

            const SizedBox(height: 10),

            _buildEmailField(),

            const SizedBox(height: 25),

            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: isLoading ? null : sendResetLink,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor:
                      primary.withValues(alpha: 0.6),
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: const BorderSide(
                      color: gold,
                      width: 1.2,
                    ),
                  ),
                ),
                child: isLoading
                    ? const SizedBox(
                        height: 24,
                        width: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.send_rounded),
                          const SizedBox(width: 10),
                          Text(
                            'Send Reset Link',
                            style: headingStyle(
                              size: 18,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            if (emailSent) ...[
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: Colors.green.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: Colors.green.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  'Reset request submitted. Check your email inbox '
                  'and spam folder.',
                  textAlign: TextAlign.center,
                  style: bodyStyle(
                    size: 12,
                    color: Colors.green.shade800,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 22),

            TextButton.icon(
              onPressed: () {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const LoginScreen(),
                  ),
                );
              },
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: primary,
              ),
              label: Text(
                'Back to Login',
                style: headingStyle(
                  size: 15,
                  color: primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: darkPurple,
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFFF8F4FC),
                    Color(0xFFFFFCF7),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(
                      Icons.arrow_back_rounded,
                      size: 28,
                      color: darkPurple,
                    ),
                  ),
                ),

                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 20,
                      ),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: 550,
                        ),
                        child: _buildResetCard(),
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
}
