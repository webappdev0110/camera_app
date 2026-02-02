import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:provider/provider.dart';
import 'package:flutter_stripe/flutter_stripe.dart';
import 'core/firebase_options.dart';
import 'core/router/app_router.dart';
import 'services/auth_service.dart';
import 'services/camera_service.dart';
import 'services/roll_service.dart';
import 'services/payment_service.dart';
import 'services/referral_service.dart';
import 'services/address_service.dart';
import 'services/order_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    debugPrint('Firebase initialization error: $e');
    // Continue anyway - Firebase might work partially
  }
  
  // Initialize Stripe globally
  // The publishable key is set here, and PaymentService will use it
  // Using TEST key for testing (no real money charged)
  Stripe.publishableKey = 'pk_test_51SSJQLR1IMtJhpxNxPAThhVrJiJAlfpWDzTbPiZobWGRBEDyXoErqomUvKuZai9LUbYs5rTnajzxJDg9LQgj148900mH0kPELv';
  try {
    await Stripe.instance.applySettings();
  } catch (e) {
    debugPrint('Stripe initialization error: $e');
    // Continue anyway - payment will show error if needed
  }
  
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthService()),
        ChangeNotifierProvider(create: (_) => CameraService()),
        ChangeNotifierProvider(create: (_) => RollService()),
        ChangeNotifierProvider(
          create: (_) {
            final service = PaymentService();
            // Initialize with the key already set globally
            service.initialize();
            return service;
          },
        ),
        ChangeNotifierProvider(create: (_) => ReferralService()),
        ChangeNotifierProvider(create: (_) => AddressService()),
        ChangeNotifierProvider(create: (_) => OrderService()),
      ],
      child: MaterialApp.router(
        title: 'Syne',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xFF007AFF),
            brightness: Brightness.light,
          ),
          useMaterial3: true,
          // fontFamily: 'SF Pro Display', // Removed - not available on Android
        ),
        routerConfig: AppRouter.router,
      ),
    );
  }
}
