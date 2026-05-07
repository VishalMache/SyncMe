class Validators {
  // Length limits
  static const int maxGroupNameLength = 50;
  static const int maxRoomNameLength = 50;
  static const int maxBioLength = 200;
  static const int maxDescriptionLength = 500;
  static const int maxPinLabelLength = 30;
  static const int maxPinNoteLength = 200;

  // Group name validator
  static String? validateGroupName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Group name is required';
    }
    if (value.length > maxGroupNameLength) {
      return 'Group name must be $maxGroupNameLength characters or less';
    }
    if (RegExp(r'[<>]').hasMatch(value)) {
      return 'Group name cannot contain < or >';
    }
    return null;
  }

  // Display name validator (for users)
  static String? validateDisplayName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Display name is required';
    }
    if (value.length > 50) {
      return 'Display name must be 50 characters or less';
    }
    if (RegExp(r'[<>]').hasMatch(value)) {
      return 'Display name cannot contain < or >';
    }
    return null;
  }

  // Room name validator
  static String? validateRoomName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Room name is required';
    }
    if (value.length > maxRoomNameLength) {
      return 'Room name must be $maxRoomNameLength characters or less';
    }
    if (RegExp(r'[<>]').hasMatch(value)) {
      return 'Room name cannot contain < or >';
    }
    return null;
  }

  // Bio validator
  static String? validateBio(String? value) {
    if (value != null && value.length > maxBioLength) {
      return 'Bio must be $maxBioLength characters or less';
    }
    if (value != null && RegExp(r'[<>]').hasMatch(value)) {
      return 'Bio cannot contain < or >';
    }
    return null;
  }

  // Description validator
  static String? validateDescription(String? value) {
    if (value != null && value.length > maxDescriptionLength) {
      return 'Description must be $maxDescriptionLength characters or less';
    }
    if (value != null && RegExp(r'[<>]').hasMatch(value)) {
      return 'Description cannot contain < or >';
    }
    return null;
  }

  // Invite code validator
  static String? validateInviteCode(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Invite code is required';
    }
    final cleaned = value.trim().toUpperCase();
    if (cleaned.length != 6) {
      return 'Invite code must be exactly 6 characters';
    }
    if (!RegExp(r'^[A-Z0-9]{6}$').hasMatch(cleaned)) {
      return 'Invalid invite code format';
    }
    return null;
  }

  // Room code validator (same as invite code)
  static String? validateRoomCode(String? value) {
    return validateInviteCode(value);
  }

  // Pin label validator
  static String? validatePinLabel(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Label is required';
    }
    if (value.length > maxPinLabelLength) {
      return 'Label must be $maxPinLabelLength characters or less';
    }
    if (RegExp(r'[<>]').hasMatch(value)) {
      return 'Label cannot contain < or >';
    }
    return null;
  }

  // Pin note validator
  static String? validatePinNote(String? value) {
    if (value != null && value.length > maxPinNoteLength) {
      return 'Note must be $maxPinNoteLength characters or less';
    }
    if (value != null && RegExp(r'[<>]').hasMatch(value)) {
      return 'Note cannot contain < or >';
    }
    return null;
  }

  // Phone validator
  static String? validatePhone(String? value) {
    if (value != null && value.trim().isNotEmpty) {
      final phoneRegex = RegExp(r'^\+?[0-9\s-]{10,20}$');
      if (!phoneRegex.hasMatch(value.trim())) {
        return 'Invalid phone number format';
      }
    }
    return null;
  }

  // Email validator (optional - Google Sign-In handles this)
  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email is required';
    }
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$',
    );
    if (!emailRegex.hasMatch(value)) {
      return 'Invalid email format';
    }
    return null;
  }

  // Chat message validator
  static const int maxChatMessageLength = 2000;

  static String? validateChatMessage(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Message cannot be empty';
    }
    if (value.length > maxChatMessageLength) {
      return 'Message must be $maxChatMessageLength characters or less';
    }
    return null;
  }

  // ── Input sanitization ──────────────────────────────────────────────────
  // Strips potentially dangerous content from user inputs.
  // Used as a second layer of defense beyond server-side RLS.

  /// Removes HTML/script tags and trims whitespace.
  static String sanitize(String input) {
    // Strip HTML tags
    String sanitized = input.replaceAll(RegExp(r'<[^>]*>'), '');
    // Remove null bytes
    sanitized = sanitized.replaceAll('\x00', '');
    return sanitized.trim();
  }

  /// Returns true if the input contains suspicious patterns.
  static bool containsSuspiciousContent(String input) {
    final patterns = [
      RegExp(r'<script', caseSensitive: false),
      RegExp(r'javascript:', caseSensitive: false),
      RegExp(r'on\w+\s*=', caseSensitive: false), // onclick=, onerror=, etc.
      RegExp(r'data:text/html', caseSensitive: false),
    ];
    return patterns.any((p) => p.hasMatch(input));
  }
}
