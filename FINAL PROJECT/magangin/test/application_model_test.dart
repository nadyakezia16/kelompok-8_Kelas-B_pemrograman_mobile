import 'package:flutter_test/flutter_test.dart';
import 'package:magangin/models/application.dart';

void main() {
  group('Application model status mapping', () {
    final baseJson = {
      'id': 'application-001',
      'job_id': 'job-001',
      'student_id': 'student-001',
      'applied_at': '2026-11-29T10:00:00.000Z',
      'updated_at': '2026-11-29T10:00:00.000Z',
    };

    test('submitted dari database menjadi sent di UI', () {
      final application = Application.fromJson({
        ...baseJson,
        'status': 'submitted',
      });

      expect(application.status, 'sent');
    });

    test('reviewing dari database menjadi processing di UI', () {
      final application = Application.fromJson({
        ...baseJson,
        'status': 'reviewing',
      });

      expect(application.status, 'processing');
    });

    test('withdrawn dari database menjadi cancelled di UI', () {
      final application = Application.fromJson({
        ...baseJson,
        'status': 'withdrawn',
      });

      expect(application.status, 'cancelled');
    });

    test('sent dari UI menjadi submitted di database', () {
      final application = Application(
        id: 'application-001',
        jobId: 'job-001',
        studentId: 'student-001',
        status: 'sent',
        createdAt: DateTime.parse('2026-11-29T10:00:00.000Z'),
        updatedAt: DateTime.parse('2026-11-29T10:00:00.000Z'),
      );

      expect(application.toJson()['status'], 'submitted');
    });

    test('processing dari UI menjadi reviewing di database', () {
      final application = Application(
        id: 'application-001',
        jobId: 'job-001',
        studentId: 'student-001',
        status: 'processing',
        createdAt: DateTime.parse('2026-11-29T10:00:00.000Z'),
        updatedAt: DateTime.parse('2026-11-29T10:00:00.000Z'),
      );

      expect(application.toJson()['status'], 'reviewing');
    });

    test('cancelled dari UI menjadi withdrawn di database', () {
      final application = Application(
        id: 'application-001',
        jobId: 'job-001',
        studentId: 'student-001',
        status: 'cancelled',
        createdAt: DateTime.parse('2026-11-29T10:00:00.000Z'),
        updatedAt: DateTime.parse('2026-11-29T10:00:00.000Z'),
      );

      expect(application.toJson()['status'], 'withdrawn');
    });
  });
}
