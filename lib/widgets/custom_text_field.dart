import 'package:flutter/material.dart';

class CustomTextField extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool obscureText;
  const CustomTextField({super.key, required this.label, required this.icon, this.obscureText = false});
  @override
  Widget build(BuildContext context) => TextField(obscureText: obscureText, decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)));
}