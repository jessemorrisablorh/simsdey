class Validators {
  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email address is required';
    }
    final emailRegex = RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$');
    if (!emailRegex.hasMatch(value.trim())) {
      return 'Please enter a valid email address';
    }
    return null;
  }

  static String? validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      return 'Password is required';
    }
    if (value.length < 8) {
      return 'Password must be at least 8 characters';
    }
    return null;
  }

  static String? validateRequired(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName is required';
    }
    return null;
  }

  static String? validateAmount(String? value, {double min = 1.0, double max = 10000.0}) {
    if (value == null || value.trim().isEmpty) {
      return 'Please enter an amount';
    }
    final parsed = double.tryParse(value.trim());
    if (parsed == null) {
      return 'Please enter a valid numerical amount';
    }
    if (parsed < min) {
      return 'Minimum amount is \$${min.toStringAsFixed(2)}';
    }
    if (parsed > max) {
      return 'Maximum amount is \$${max.toStringAsFixed(2)}';
    }
    return null;
  }

  static String? validatePhoneNumber(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Phone number is required';
    }
    // Must start with + or digits and have between 7 to 16 characters
    final phoneRegex = RegExp(r'^\+?[0-9\s\-\(\)]{7,18}$');
    if (!phoneRegex.hasMatch(value.trim())) {
      return 'Please enter a valid phone number (e.g. +1234567890)';
    }
    return null;
  }
}

