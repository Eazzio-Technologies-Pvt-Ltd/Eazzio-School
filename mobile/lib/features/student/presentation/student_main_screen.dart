import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:eazzio_school/core/theme/app_theme.dart';
import 'package:eazzio_school/core/theme/app_icons.dart';
import 'student_dashboard_screen.dart';
import 'student_attendance_screen.dart';
import 'student_routine_screen.dart';
import 'student_assignments_screen.dart';
import 'student_fees_screen.dart';
import 'student_results_screen.dart';
import 'student_profile_screen.dart';

/// Persistent root shell and navigation scaffold for the Student module.
///
/// Houses an [IndexedStack] preserving the state of seven tab destinations:
/// - Index 0: [StudentDashboardScreen] (Overview, statistics, and quick actions)
/// - Index 1: [StudentAttendanceScreen] (Attendance logs and calendar filters)
/// - Index 2: [StudentRoutineScreen] (Weekly class routine timetable)
/// - Index 3: [StudentAssignmentsScreen] (Homework and course tasks)
/// - Index 4: [StudentFeesScreen] (Invoices, receipts, and Razorpay payments)
/// - Index 5: [StudentResultsScreen] (Exam results and upcoming schedules)
/// - Index 6: [StudentProfileScreen] (Personal records, password management, and logout)
final studentTabIndexProvider = StateProvider<int>((ref) => 0);

class StudentMainScreen extends ConsumerStatefulWidget {
  /// Creates a new [StudentMainScreen] instance.
  const StudentMainScreen({super.key});

  @override
  ConsumerState<StudentMainScreen> createState() => _StudentMainScreenState();
}

class _StudentMainScreenState extends ConsumerState<StudentMainScreen> {
  /// Ordered view list kept alive within the [IndexedStack].
  final List<Widget> _screens = const [
    StudentDashboardScreen(),
    StudentAttendanceScreen(),
    StudentRoutineScreen(),
    StudentAssignmentsScreen(),
    StudentFeesScreen(),
    StudentResultsScreen(),
    StudentProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(studentTabIndexProvider);
    return Scaffold(
      extendBody: false,
      body: IndexedStack(
        index: currentIndex,
        children: _screens,
      ),
      bottomNavigationBar: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.78),
              border: Border(
                top: BorderSide(
                  color: Colors.white.withValues(alpha: 0.6),
                  width: 1,
                ),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.06),
                  blurRadius: 16,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: NavigationBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              selectedIndex: currentIndex,
              height: 66,
              indicatorColor: AppTheme.studentAccent.withValues(alpha: 0.16),
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              onDestinationSelected: (index) {
                ref.read(studentTabIndexProvider.notifier).state = index;
              },
        destinations: [
          NavigationDestination(
            icon: AppIcons.render(AppIcons.studentPortal, size: 22),
            selectedIcon: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: AppTheme.studentAccent.withValues(alpha: 0.2),
              ),
              child: AppIcons.render(AppIcons.studentPortal, size: 22),
            ),
            label: 'Home',
          ),
          NavigationDestination(
            icon: AppIcons.render(AppIcons.attendance, size: 22),
            selectedIcon: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: AppTheme.studentAccent.withValues(alpha: 0.2),
              ),
              child: AppIcons.render(AppIcons.attendance, size: 22),
            ),
            label: 'Roll',
          ),
          NavigationDestination(
            icon: AppIcons.render(AppIcons.routine, size: 22),
            selectedIcon: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: AppTheme.studentAccent.withValues(alpha: 0.2),
              ),
              child: AppIcons.render(AppIcons.routine, size: 22),
            ),
            label: 'Routine',
          ),
          NavigationDestination(
            icon: AppIcons.render(AppIcons.assignments, size: 22),
            selectedIcon: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: AppTheme.studentAccent.withValues(alpha: 0.2),
              ),
              child: AppIcons.render(AppIcons.assignments, size: 22),
            ),
            label: 'Tasks',
          ),
          NavigationDestination(
            icon: AppIcons.render(AppIcons.fees, size: 22),
            selectedIcon: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: AppTheme.studentAccent.withValues(alpha: 0.2),
              ),
              child: AppIcons.render(AppIcons.fees, size: 22),
            ),
            label: 'Fees',
          ),
          NavigationDestination(
            icon: AppIcons.render(AppIcons.results, size: 22),
            selectedIcon: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: AppTheme.studentAccent.withValues(alpha: 0.2),
              ),
              child: AppIcons.render(AppIcons.results, size: 22),
            ),
            label: 'Results',
          ),
          NavigationDestination(
            icon: AppIcons.render(AppIcons.profile, size: 22),
            selectedIcon: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: AppTheme.studentAccent.withValues(alpha: 0.2),
              ),
              child: AppIcons.render(AppIcons.profile, size: 22),
            ),
            label: 'Profile',
          ),
        ],
      ),
    ),
  ),
),
    );
  }
}
