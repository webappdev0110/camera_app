import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web - '
        'you can reconfigure this by running the FlutterFire CLI again.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCydYiGR9ttnkCQqaB5H4CasG1ldQBXlyY',
    appId: '1:701430581899:android:06305e5b8f0e23a9c6e28e',
    messagingSenderId: '701430581899',
    projectId: 'camera-app-12a7d',
    storageBucket: 'camera-app-12a7d.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBR1K01U8lMZSI7pivrNxuXEO90wG2yHlE',
    appId: '1:701430581899:ios:57c971678d21eb26c6e28e',
    messagingSenderId: '701430581899',
    projectId: 'camera-app-12a7d',
    storageBucket: 'camera-app-12a7d.firebasestorage.app',
    iosBundleId: 'com.alessandro.cameraapp',
  );
}

