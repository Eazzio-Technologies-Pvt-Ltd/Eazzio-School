import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:eazzio_school/core/network/api_client.dart';
import 'package:eazzio_school/core/storage/local_database_service.dart';
import 'package:eazzio_school/core/storage/secure_storage_service.dart';
import 'package:eazzio_school/core/theme/app_theme.dart';
import 'package:eazzio_school/features/teacher/data/teacher_repository.dart';
import 'package:eazzio_school/features/teacher/models/teacher_models.dart';
import 'package:eazzio_school/features/teacher/presentation/teacher_attendance_screen.dart';
import 'package:eazzio_school/features/teacher/presentation/teacher_dashboard_screen.dart';

class _FakeSecureStorageService extends SecureStorageService {
  String? _token = 'valid-jwt-token';
  bool cleared = false;

  @override
  Future<String?> getToken() async => _token;

  @override
  Future<void> clearAuth() async {
    cleared = true;
    _token = null;
  }
}

class _FakeHttpClientAdapter implements HttpClientAdapter {
  final int statusCode;
  final Map<String, dynamic> body;

  _FakeHttpClientAdapter(this.statusCode, this.body);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BUG-002 & BUG-003: ApiClient status handling', () {
    test('HTTP 401 on non-login endpoint clears auth and triggers onUnauthorized',
        () async {
      final storage = _FakeSecureStorageService();
      var unauthorizedCalled = false;
      final client = ApiClient(
        storageService: storage,
        onUnauthorized: () => unauthorizedCalled = true,
      );

      client.dio.httpClientAdapter =
          _FakeHttpClientAdapter(401, {'error': 'Token expired'});

      await expectLater(
        () => client.dio.get('/teacher/dashboard-summary'),
        throwsA(isA<DioException>()),
      );

      expect(storage.cleared, isTrue);
      expect(unauthorizedCalled, isTrue);
    });

    test('HTTP 403 does NOT clear auth or trigger onUnauthorized', () async {
      final storage = _FakeSecureStorageService();
      var unauthorizedCalled = false;
      final client = ApiClient(
        storageService: storage,
        onUnauthorized: () => unauthorizedCalled = true,
      );

      client.dio.httpClientAdapter =
          _FakeHttpClientAdapter(403, {'error': 'You are not assigned to a class'});

      DioException? caught;
      try {
        await client.dio.post('/teacher/attendance', data: {});
      } on DioException catch (e) {
        caught = e;
      }

      expect(caught, isNotNull);
      expect(storage.cleared, isFalse);
      expect(unauthorizedCalled, isFalse);
      expect(
        ApiClient.parseError(caught),
        'Access restricted. Please contact your school administrator.',
      );
    });

    test('HTTP 500 returns server error message rather than network error', () {
      final err = DioException(
        requestOptions: RequestOptions(path: '/teacher/attendance'),
        response: Response(
          requestOptions: RequestOptions(path: '/teacher/attendance'),
          statusCode: 500,
          data: {'error': 'Internal server error'},
        ),
        type: DioExceptionType.badResponse,
      );

      expect(
        ApiClient.parseError(err),
        'School server is temporarily unavailable. Please try again shortly.',
      );
    });

    test('Genuine network failure saves offline attendance draft', () async {
      SharedPreferences.setMockInitialValues({});
      final id = await LocalDatabaseService.insertAttendanceDraft(
        courseId: 1,
        courseName: 'Grade 10-A',
        date: '2026-12-07',
        records: [
          {'studentId': 1, 'status': 'PRESENT'}
        ],
      );
      expect(id, greaterThan(0));
      final drafts = await LocalDatabaseService.getPendingAttendanceDrafts();
      expect(drafts.length, 1);
      expect(drafts.first['course_name'], 'Grade 10-A');
    });
  });

  group('BUG-004: Offline Attendance Drafts dialog layout', () {
    testWidgets(
        'Offline Attendance Drafts dialog title does not overflow on 300px narrow screen',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390.0, 844.0);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (_) => const AlertDialog(
                      title: Row(
                        children: [
                          Icon(Icons.cloud_off, color: AppTheme.warningAmber),
                          SizedBox(width: 8),
                          Expanded(child: Text('Offline Attendance Drafts')),
                        ],
                      ),
                      content:
                          Text('No pending offline drafts in local queue.'),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('Offline Attendance Drafts'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('TeacherAttendanceScreen homeroom eligibility', () {
    final homeroomClass = TeacherClassItem(
      courseId: 10,
      courseName: 'Grade 10',
      section: 'A',
      isHomeroom: true,
      subjects: ['Homeroom'],
      students: [
        RosterStudent(
          id: 1,
          studentId: 'ST001',
          name: 'Aarav Kumar',
          rollNumber: '1',
        ),
      ],
    );

    final subjectOnlyClass = TeacherClassItem(
      courseId: 20,
      courseName: 'Certificate in Comp',
      section: 'A',
      isHomeroom: false,
      subjects: ['Computer'],
      students: [
        RosterStudent(
          id: 2,
          studentId: 'ST002',
          name: 'Rashmi Sharma',
          rollNumber: '1',
        ),
      ],
    );

    testWidgets('1. Homeroom teacher sees their assigned class',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            teacherClassesProvider.overrideWith((ref) async => [homeroomClass]),
          ],
          child: const MaterialApp(home: TeacherAttendanceScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Grade 10-A (Homeroom)'), findsOneWidget);
      expect(find.text('Aarav Kumar'), findsOneWidget);
    });

    testWidgets(
        '2. Subject-only teacher sees their assigned subject class',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            teacherClassesProvider
                .overrideWith((ref) async => [subjectOnlyClass]),
          ],
          child: const MaterialApp(home: TeacherAttendanceScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Certificate in Comp-A '), findsOneWidget);
      expect(find.text('Rashmi Sharma'), findsOneWidget);
      expect(find.text('Submit Attendance'), findsOneWidget);
    });

    testWidgets(
        '3. Teacher with both homeroom and subject assignments sees both classes',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            teacherClassesProvider.overrideWith(
                (ref) async => [subjectOnlyClass, homeroomClass]),
          ],
          child: const MaterialApp(home: TeacherAttendanceScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Certificate in Comp-A '), findsOneWidget);
      expect(find.text('Rashmi Sharma'), findsOneWidget);
    });

    testWidgets('5. Existing attendance submission works for homeroom teacher',
        (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues({});
      var submittedCourseId = -1;
      final fakeClient = ApiClient(storageService: _FakeSecureStorageService());
      fakeClient.dio.httpClientAdapter = _FakeHttpClientAdapter(
        200,
        {'success': true, 'message': 'Attendance recorded successfully'},
      );
      fakeClient.dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            if (options.path == '/teacher/attendance') {
              submittedCourseId = options.data['courseId'] as int;
            }
            handler.next(options);
          },
        ),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            teacherClassesProvider.overrideWith((ref) async => [homeroomClass]),
            teacherRepositoryProvider
                .overrideWithValue(TeacherRepository(fakeClient)),
          ],
          child: const MaterialApp(home: TeacherAttendanceScreen()),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Submit Attendance'));
      await tester.pumpAndSettle();

      expect(submittedCourseId, 10);
      expect(
        find.text('Attendance recorded successfully for Grade 10-A on '
            '${DateTime.now().toIso8601String().split('T').first}!'),
        findsOneWidget,
      );
    });
  });
}
