import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../services/referral_service.dart';
import '../../services/auth_service.dart';
import '../../services/referral_link_service.dart';
import '../../services/roll_service.dart';
import '../../models/roll_model.dart';

class ReferralScreen extends StatefulWidget {
  const ReferralScreen({super.key});

  @override
  State<ReferralScreen> createState() => _ReferralScreenState();
}

class _ReferralScreenState extends State<ReferralScreen> {
  String? _referralCode;
  Map<String, dynamic>? _stats;
  bool _isLoading = true;
  int _availableFreeRolls = 0;

  @override
  void initState() {
    super.initState();
    _loadReferralData();
  }

  Future<void> _loadReferralData() async {
    try {
      final authService = Provider.of<AuthService>(context, listen: false);
      final referralService = Provider.of<ReferralService>(context, listen: false);
      final user = authService.user;

      if (user == null) {
        if (mounted) {
          context.go('/auth/login');
        }
        return;
      }

      debugPrint('Loading referral data for user: ${user.uid}');

      // Load referral code and stats with retry
      String? code;
      int retries = 0;
      const maxRetries = 3;

      while (code == null && retries < maxRetries) {
        code = await referralService.getUserReferralCode(user.uid);
        if (code == null) {
          retries++;
          debugPrint('Retry $retries/$maxRetries for referral code');
          await Future.delayed(Duration(seconds: retries)); // Exponential backoff
        }
      }

      final stats = await referralService.getReferralStats(user.uid);

      if (mounted) {
        setState(() {
          _referralCode = code; // Don't set to 'ERROR', keep null if failed
          _stats = stats;
          _isLoading = false;
        });
      }

      // If code is still null after retries, show error
      if (code == null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to load referral code. Please check your internet connection and try again.'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 5),
          ),
        );
      } else if (code != null) {
        debugPrint('Successfully loaded referral code: $code');
      }
    } catch (e) {
      debugPrint('Error loading referral data: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _referralCode = null; // Don't show 'ERROR' text
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    }
  }

  Future<void> _shareReferralLink() async {
    if (_referralCode == null) return;

    final message = ReferralLinkService.getShareMessage(_referralCode!);
    await Share.share(message);
  }

  Future<void> _copyReferralLink() async {
    if (_referralCode == null) return;

    final link = ReferralLinkService.generateReferralLink(_referralCode!);
    await Clipboard.setData(ClipboardData(text: link));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Referral link copied to clipboard!')),
      );
    }
  }

  Future<void> _claimFreeRoll() async {
    final authService = Provider.of<AuthService>(context, listen: false);
    final referralService = Provider.of<ReferralService>(context, listen: false);
    final rollService = Provider.of<RollService>(context, listen: false);
    final user = authService.user;

    if (user == null || _availableFreeRolls == 0) return;

    // Show style selection dialog
    PhotoMode? selectedPhotoMode;
    FilterType? selectedFilterType;

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Claim Free Roll'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Choose your photo style for your free roll:'),
            const SizedBox(height: 16),
            DropdownButtonFormField<PhotoMode>(
              decoration: const InputDecoration(labelText: 'Photo Mode'),
              value: PhotoMode.color,
              items: PhotoMode.values.map((mode) {
                return DropdownMenuItem(
                  value: mode,
                  child: Text(mode == PhotoMode.color ? 'Color' : 'Black & White'),
                );
              }).toList(),
              onChanged: (value) => selectedPhotoMode = value,
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<FilterType>(
              decoration: const InputDecoration(labelText: 'Filter Type'),
              value: FilterType.standard,
              items: FilterType.values.map((filter) {
                return DropdownMenuItem(
                  value: filter,
                  child: Text(filter == FilterType.standard ? 'Standard' : 'Vintage'),
                );
              }).toList(),
              onChanged: (value) => selectedFilterType = value,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context, {
                'photoMode': selectedPhotoMode ?? PhotoMode.color,
                'filterType': selectedFilterType ?? FilterType.standard,
              });
            },
            child: const Text('Claim'),
          ),
        ],
      ),
    );

    if (result != null) {
      try {
        // Show loading indicator
        if (mounted) {
          showDialog(
            context: context,
            barrierDismissible: false,
            builder: (context) => const Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // Create the free roll
        final roll = await rollService.createRoll(
          userId: user.uid,
          photoMode: result['photoMode'] as PhotoMode,
          filterType: result['filterType'] as FilterType,
          photoCount: 20, // Free rolls are always 20 photos
        );

        // Mark the free roll as claimed
        await referralService.markFreeRollClaimed(user.uid);

        // Reload stats
        final stats = await referralService.getReferralStats(user.uid);
        final availableRolls = await referralService.getAvailableFreeRolls(user.uid);

        if (mounted) {
          Navigator.of(context).pop(); // Close loading dialog
          setState(() {
            _stats = stats;
            _availableFreeRolls = availableRolls;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Free roll claimed successfully! You can start taking photos now.${_availableFreeRolls > 0 ? " ($_availableFreeRolls more available)" : ""}'),
              backgroundColor: Colors.green,
              duration: const Duration(seconds: 4),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          Navigator.of(context).pop(); // Close loading dialog
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error claiming free roll: $e'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final completed = _stats?['completed'] ?? 0;
    final needed = _stats?['needed'] ?? 10;
    final remaining = _stats?['remaining'] ?? 10;
    final progress = _stats?['progress'] ?? 0.0;
    final canClaim = _stats?['canClaimFreeRoll'] ?? false;

    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        title: const Text(
          'Referral Program',
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
      ),
      backgroundColor: Colors.grey[50],
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Progress Card
              Container(
                padding: const EdgeInsets.all(24.0),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF007AFF),
                      const Color(0xFF007AFF).withOpacity(0.8),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF007AFF).withOpacity(0.3),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.card_giftcard,
                            color: Colors.white,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Text(
                            'Referrals Earned',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          '$completed',
                          style: const TextStyle(
                            fontSize: 56,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Text(
                          '/$needed',
                          style: TextStyle(
                            fontSize: 24,
                            color: Colors.white.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: progress,
                        backgroundColor: Colors.white.withOpacity(0.3),
                        minHeight: 10,
                        valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _availableFreeRolls > 0
                          ? '🎉 Congratulations! You can claim $_availableFreeRolls free roll${_availableFreeRolls > 1 ? 's' : ''}!'
                          : remaining > 0
                              ? 'You are $remaining referrals away from your next free roll!'
                              : 'Keep referring friends to earn free rolls!',
                      style: const TextStyle(
                        fontSize: 15,
                        color: Colors.white,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              // Referral Link Card
              Container(
                padding: const EdgeInsets.all(24.0),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.link, color: Colors.blue[700], size: 24),
                        const SizedBox(width: 8),
                        const Text(
                          'Your Referral Link',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey[200]!),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _referralCode != null && _referralCode != 'ERROR'
                                  ? ReferralLinkService.generateReferralLink(_referralCode!)
                                  : _isLoading
                                      ? 'Loading...'
                                      : 'Failed to load. Pull down to refresh.',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 13,
                                color: Colors.grey[800],
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton(
                            icon: Icon(Icons.copy, color: Colors.blue[700]),
                            onPressed: _copyReferralLink,
                            tooltip: 'Copy link',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _shareReferralLink,
                        icon: const Icon(Icons.share),
                        label: const Text('Share Link'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF007AFF),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              // Claim Free Roll Button
              if (_availableFreeRolls > 0)
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.orange[400]!,
                        Colors.orange[600]!,
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.orange.withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: _claimFreeRoll,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      padding: const EdgeInsets.symmetric(vertical: 18),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: Text(
                      _availableFreeRolls > 1 
                        ? 'Claim Free Roll ($_availableFreeRolls available)'
                        : 'Claim Free Roll',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

