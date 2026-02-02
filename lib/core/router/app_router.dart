import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../screens/splash/splash_screen.dart';
import '../../screens/onboarding/onboarding_screen.dart';
import '../../screens/auth/login_screen.dart';
import '../../screens/auth/signup_screen.dart';
import '../../screens/auth/forgot_password_screen.dart';
import '../../screens/camera/camera_screen.dart';
import '../../screens/home/home_screen.dart';
import '../../screens/filter_test/filter_test_screen.dart';
import '../../screens/purchase/choose_roll_screen.dart';
import '../../screens/purchase/select_style_screen.dart';
import '../../screens/purchase/review_order_screen.dart';
import '../../screens/referral/referral_screen.dart';
import '../../screens/roll/roll_completion_screen.dart';
import '../../screens/roll/roll_photos_screen.dart';
import '../../screens/address/address_input_screen.dart';
import '../../screens/address/address_selection_screen.dart';
import '../../models/address_model.dart';
import '../../screens/orders/order_history_screen.dart';
import '../../screens/orders/order_detail_screen.dart';
import '../../screens/gallery/digital_gallery_screen.dart';
import '../../screens/gallery/my_images_screen.dart';
import '../../screens/purchase/purchases_screen.dart';
import '../../screens/admin/admin_dashboard_screen.dart';
import '../../screens/profile/profile_screen.dart';
import '../../screens/profile/edit_profile_screen.dart';
import '../../screens/roll/reprint_rolls_screen.dart';
import '../../screens/address/delivery_addresses_screen.dart';
import '../../screens/payment/payment_methods_screen.dart';
import '../../screens/payment/add_card_screen.dart';
import '../../screens/help/faqs_screen.dart';
import '../../screens/about/about_app_screen.dart';
import '../../screens/settings/account_settings_screen.dart';
import '../../screens/auth/email_verified_screen.dart';
import '../../services/referral_link_service.dart';

class AppRouter {
  static final GoRouter router = GoRouter(
    initialLocation: '/splash',
    redirect: (context, state) {
      // Handle deep links (syne://ref/ABC123XY) and Universal Links (https://synethe.app/ref/ABC123XY)
      final uri = state.uri;
      
      // Handle URL scheme: syne://ref/ABC123XY
      if (uri.scheme == 'syne' && uri.host == 'ref' && uri.pathSegments.isNotEmpty) {
        final referralCode = uri.pathSegments.first;
        return '/auth/signup?ref=$referralCode';
      }
      
      // Handle Universal Links: https://synethe.app/ref/ABC123XY
      if ((uri.scheme == 'https' && uri.host == 'synethe.app') || 
          (uri.scheme == 'https' && uri.host == 'camera-app-12a7d.web.app')) {
        if (uri.pathSegments.length >= 2 && uri.pathSegments[0] == 'ref') {
          final referralCode = uri.pathSegments[1];
          return '/auth/signup?ref=$referralCode';
        }
      }
      
      // Handle email verification deep link: syne://email-verified
      if (uri.scheme == 'syne' && uri.host == 'email-verified') {
        return '/email-verified';
      }
      
      // Handle email verification Universal Link: https://synethe.app/email-verified
      if ((uri.scheme == 'https' && uri.host == 'synethe.app') || 
          (uri.scheme == 'https' && uri.host == 'camera-app-12a7d.web.app')) {
        if (uri.pathSegments.isNotEmpty && uri.pathSegments[0] == 'email-verified') {
          return '/email-verified';
        }
      }
      
      // Simplified redirect - let splash screen handle navigation
      // This avoids accessing providers before they're ready
      if (state.matchedLocation == '/splash') {
        return null;
      }
      
      // Allow all routes for now - navigation handled in screens
      return null;
    },
    routes: [
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/auth/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/auth/signup',
        builder: (context, state) {
          // Extract referral code from query parameters or extra
          final referralCode = state.uri.queryParameters['ref'] ?? 
                              (state.extra as Map<String, dynamic>?)?['referralCode'] as String?;
          return SignUpScreen(referralCode: referralCode);
        },
      ),
      GoRoute(
        path: '/auth/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/camera',
        builder: (context, state) => const CameraScreen(),
      ),
      GoRoute(
        path: '/filter-test',
        builder: (context, state) => const FilterTestScreen(),
      ),
      GoRoute(
        path: '/purchase/choose-roll',
        builder: (context, state) => const ChooseRollScreen(),
      ),
      GoRoute(
        path: '/purchase/select-style',
        builder: (context, state) => const SelectStyleScreen(),
      ),
      GoRoute(
        path: '/purchase/review',
        builder: (context, state) => const ReviewOrderScreen(),
      ),
      GoRoute(
        path: '/referral',
        builder: (context, state) => const ReferralScreen(),
      ),
      GoRoute(
        path: '/roll/complete/:rollId',
        builder: (context, state) {
          final rollId = state.pathParameters['rollId']!;
          return RollCompletionScreen(rollId: rollId);
        },
      ),
      GoRoute(
        path: '/roll/photos/:rollId',
        builder: (context, state) {
          final rollId = state.pathParameters['rollId']!;
          return RollPhotosScreen(rollId: rollId);
        },
      ),
      GoRoute(
        path: '/address/add',
        builder: (context, state) => const AddressInputScreen(),
      ),
      GoRoute(
        path: '/address/edit',
        builder: (context, state) {
          final address = state.extra as AddressModel;
          return AddressInputScreen(existingAddress: address);
        },
      ),
      GoRoute(
        path: '/address/select',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final rollId = extra?['rollId'] ?? '';
          return AddressSelectionScreen(
            rollId: rollId,
            onAddressesSelected: (addressIds) {
              Navigator.pop(context, addressIds);
            },
          );
        },
      ),
      GoRoute(
        path: '/orders',
        builder: (context, state) => const OrderHistoryScreen(),
      ),
      GoRoute(
        path: '/orders/:orderId',
        builder: (context, state) {
          final orderId = state.pathParameters['orderId']!;
          return OrderDetailScreen(orderId: orderId);
        },
      ),
      GoRoute(
        path: '/gallery/:orderId',
        builder: (context, state) {
          final orderId = state.pathParameters['orderId']!;
          return DigitalGalleryScreen(orderId: orderId);
        },
      ),
      GoRoute(
        path: '/my-images',
        builder: (context, state) => const MyImagesScreen(),
      ),
      GoRoute(
        path: '/purchases',
        builder: (context, state) => const PurchasesScreen(),
      ),
      GoRoute(
        path: '/admin/dashboard',
        builder: (context, state) => const AdminDashboardScreen(),
      ),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/profile/edit',
        builder: (context, state) => const EditProfileScreen(),
      ),
      GoRoute(
        path: '/reprint-rolls',
        builder: (context, state) => const ReprintRollsScreen(),
      ),
      GoRoute(
        path: '/addresses',
        builder: (context, state) => const DeliveryAddressesScreen(),
      ),
      GoRoute(
        path: '/payment/methods',
        builder: (context, state) => const PaymentMethodsScreen(),
      ),
      GoRoute(
        path: '/payment/add-card',
        builder: (context, state) => const AddCardScreen(),
      ),
      GoRoute(
        path: '/help/faqs',
        builder: (context, state) => const FAQsScreen(),
      ),
      GoRoute(
        path: '/about',
        builder: (context, state) => const AboutAppScreen(),
      ),
      GoRoute(
        path: '/settings/account',
        builder: (context, state) => const AccountSettingsScreen(),
      ),
      GoRoute(
        path: '/email-verified',
        builder: (context, state) => const EmailVerifiedScreen(),
      ),
    ],
  );

}

