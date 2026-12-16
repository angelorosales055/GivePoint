import 'package:flutter/material.dart';
import '../constants/app_messages.dart';

class Validators {
  Validators._();

  static final RegExp _emailRegex = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$',
  );

  // Accepts Philippine mobile (09XXXXXXXXX or +639XXXXXXXXX) and landline ((02) XXXX-XXXX, 0XX XXX XXXX)
  static final RegExp _phPhoneRegex = RegExp(
    r'^(?:\+63|0)(?:9\d{9}|2\d{7,8}|[3-8]\d{7,8})$',
  );

  static String? requiredField(String? value, {String label = 'This field'}) {
    if (value == null || value.trim().isEmpty) {
      return '$label is required.';
    }
    return null;
  }

  static String? email(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Email address is required.';
    }
    if (!_emailRegex.hasMatch(trimmed)) {
      return 'Enter a valid email address.';
    }
    return null;
  }

  static String? password(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required.';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters.';
    }
    return null;
  }

  static String? confirmPassword(String? value, String original) {
    if (value == null || value.isEmpty) {
      return 'Please confirm your password.';
    }
    if (value != original) {
      return 'Passwords do not match.';
    }
    return null;
  }

  static String? phPhone(String? value) {
    final trimmed = value?.trim() ?? '';
    if (trimmed.isEmpty) {
      return 'Contact number is required.';
    }
    final digitsOnly = trimmed.replaceAll(RegExp(r'[\s\-\(\)]'), '');
    if (!_phPhoneRegex.hasMatch(digitsOnly)) {
      return 'Enter a valid Philippine mobile or landline number.';
    }
    return null;
  }

  static String? operatingHoursRange(TimeOfDay opensAt, TimeOfDay closesAt) {
    final openMinutes = opensAt.hour * 60 + opensAt.minute;
    final closeMinutes = closesAt.hour * 60 + closesAt.minute;
    if (closeMinutes <= openMinutes) {
      return AppMessages.invalidOperatingHours;
    }
    return null;
  }
}
