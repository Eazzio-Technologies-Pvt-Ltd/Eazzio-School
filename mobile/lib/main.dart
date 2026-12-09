import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/config/app_config.dart';
import 'core/config/app_router.dart';
import 'core/services/notification_service.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/models/auth_user.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/student/presentation/student_main_screen.dart';

/// Entry point of the Eazzio-School mobile application.
///
/// Ensures Flutter engine bindings are initialized, configures local/remote
/// push notification handlers, and wraps the app in a Riverpod [ProviderScope].
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.initialize();
  runApp(
    const ProviderScope(
      child: EazzioSchoolApp(),
    ),
  );
}

/// Root application widget that configures GoRouter and the global Material theme.
class EazzioSchoolApp extends ConsumerWidget {
  /// Creates the root [EazzioSchoolApp] widget instance.
  const EazzioSchoolApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    NotificationService.onNotificationTap = (data) {
      final type = data['type']?.toString().toLowerCase();
      final role = ref.read(authNotifierProvider).user?.role;
      final isStaff = role == UserRole.teacher ||
          role == UserRole.admin ||
          role == UserRole.principal;

      if (type == 'attendance') {
        if (isStaff) {
          router.go('/teacher');
        } else {
          ref.read(studentTabIndexProvider.notifier).state = 1;
          router.go('/student');
        }
      } else if (type == 'notice' || type == 'notices') {
        final noticeId = data['noticeId']?.toString();
        final suffix = (noticeId != null && noticeId.isNotEmpty)
            ? '?noticeId=$noticeId'
            : '';
        if (isStaff) {
          router.go('/teacher/notices$suffix');
        } else {
          router.go('/student/notices$suffix');
        }
      }
    };

    return MaterialApp.router(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      routerConfig: router,
    );
  }
}
