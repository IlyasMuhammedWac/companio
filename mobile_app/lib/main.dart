import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_app/core/services/notification_service.dart';
import 'package:mobile_app/core/widgets/aura_loader.dart';
import 'package:mobile_app/features/home/presentation/home_screen.dart';
import 'package:mobile_app/features/onboarding/data/onboarding_repository.dart';
import 'package:mobile_app/features/onboarding/presentation/onboarding_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final notificationService = NotificationService();
  await notificationService.init();
  // await notificationService.scheduleDailyReminder();

  runApp(const ProviderScope(child: MyApp()));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'AI Companion',
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.blue,
      ),
      home: const Initializer(),
    );
  }
}

final onboardingStatusProvider = FutureProvider<Map<String, dynamic>>((
  ref,
) async {
  final repo = ref.watch(onboardingRepositoryProvider);
  return repo.checkProfile();
});

class Initializer extends ConsumerWidget {
  const Initializer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // We use ref.watch to get the current state
    final onboardingStatus = ref.watch(onboardingStatusProvider);

    // If we have data, use it immediately to prevent flicker
    if (onboardingStatus.hasValue) {
      final onboarded = (onboardingStatus.value!['onboarded'] == true);
      if (onboarded) {
        return const HomeScreen();
      } else {
        return const OnboardingScreen();
      }
    }

    // Only show the loader on the VERY first startup load
    return onboardingStatus.when(
      data: (data) {
        final onboarded = (data['onboarded'] == true);
        if (onboarded) {
          return const HomeScreen();
        } else {
          return const OnboardingScreen();
        }
      },
      loading: () => const Scaffold(
        backgroundColor: Color(0xFF0F172A),
        body: Center(child: AuraLoader(size: 80)),
      ),
      error: (err, stack) => const OnboardingScreen(),
    );
  }
}
