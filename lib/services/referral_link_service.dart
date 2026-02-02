import 'package:flutter/foundation.dart';

/// Service for generating referral links
/// Uses URL scheme format: syne://ref/{code}
/// Can be upgraded to use custom domain with App Links/Universal Links later
class ReferralLinkService {
  // URL scheme for deep linking (works when app is installed)
  static const String _urlScheme = 'syne://ref';
  
  // Optional: Custom domain for web links (set this when you have a website)
  // Example: 'https://synethe.app/ref'
  static const String? _customDomain = 'https://synethe.app/ref'; // Custom domain configured
  
  /// Generate a referral link for a referral code
  /// Format: syne://ref/{code} (or https://synethe.app/ref/{code} if domain is set)
  static String generateReferralLink(String referralCode) {
    if (referralCode.isEmpty) {
      debugPrint('Warning: Empty referral code provided');
      return '';
    }
    
    // Use custom domain if available, otherwise use URL scheme
    if (_customDomain != null) {
      final link = '$_customDomain/$referralCode';
      debugPrint('Generated referral link (custom domain): $link');
      return link;
    } else {
      // Format: syne://ref/ABC123XY
      final link = '$_urlScheme/$referralCode';
      debugPrint('Generated referral link (URL scheme): $link');
      return link;
    }
  }
  
  /// Extract referral code from a referral link
  /// Handles formats like:
  /// - syne://ref/ABC123XY (URL scheme)
  /// - https://synethe.app/ref/ABC123XY (custom domain)
  /// - https://synethe.app/ref/ABC123XY?param=value (with query params)
  static String? extractReferralCode(String link) {
    if (link.isEmpty) return null;
    
    try {
      // Handle URL scheme format: syne://ref/ABC123XY
      if (link.startsWith('syne://ref/')) {
        final code = link.replaceFirst('syne://ref/', '').split('?').first.split('#').first.trim();
        if (code.isNotEmpty) {
          return code.toUpperCase();
        }
      }
      
      // Handle custom domain format: https://synethe.app/ref/ABC123XY
      if (link.contains('/ref/')) {
        final parts = link.split('/ref/');
        if (parts.length > 1) {
          final code = parts[1].split('?').first.split('#').first.trim();
          if (code.isNotEmpty) {
            return code.toUpperCase();
          }
        }
      }
      
      // Handle plain code (if user just pastes the code)
      final trimmed = link.trim().toUpperCase();
      if (trimmed.length == 8 && RegExp(r'^[A-Z0-9]+$').hasMatch(trimmed)) {
        return trimmed;
      }
      
      return null;
    } catch (e) {
      debugPrint('Error extracting referral code from link: $e');
      return null;
    }
  }
  
  /// Get a shareable message with referral code
  /// Includes both the link and plain code for flexibility
  static String getShareMessage(String referralCode) {
    final link = generateReferralLink(referralCode);
    return '📸 Hey! Check out Syne - it\'s like having a disposable camera on your phone!\n\n'
           '🎁 Get a FREE roll when you sign up!\n\n'
           'Use my referral code: $referralCode\n\n'
           'Or click this link: $link\n\n'
           'Download Syne and start capturing memories! 📷';
  }
}

