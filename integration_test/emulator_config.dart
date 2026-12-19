import 'package:firebase_core/firebase_core.dart';

const emulatorOptions = FirebaseOptions(
  apiKey: 'AIzaSy000000000000000000000000000000000',
  appId: '1:1234567890:android:0123456789abcdef012345',
  messagingSenderId: '1234567890',
  projectId: 'demo-keks',
);
const emulatorHost = String.fromEnvironment(
  'KEKS_FIREBASE_HOST',
  defaultValue: '10.0.2.2',
);
