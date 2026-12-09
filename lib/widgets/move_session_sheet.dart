import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_theme.dart';
import '../models/course.dart';
import '../models/lecture_session.dart';
import '../providers/app_providers.dart';

/// Shows a bottom sheet allowing the user to move [session] (recording,
/// transcript, whiteboard photos, flashcards, and quizzes) into another course folder.
///
/// Returns the destination [Course] if moved, or `null` if cancelled.
Future<Course?> showMoveSessionSheet({
  required BuildContext context,
  required WidgetRef ref,
  required LectureSession session,
}) async {
  final sessionId = session.id;
  if (sessionId == null) return null;

  final allCourses =
      await ref.read(courseRepositoryProvider).getAllCoursesWithSemester();
  final destinations = allCourses
      .where((entry) => entry.course.id != null && entry.course.id != session.courseId)
      .toList(growable: false);

  if (!context.mounted) return null;

  if (destinations.isEmpty) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'Belum ada folder mata kuliah lain. Buat mata kuliah tujuan di Beranda terlebih dahulu.',
          ),
        ),
      );
    return null;
  }

  final selected = await showModalBottomSheet<Course>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(sheetContext).size.height * 0.65,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Pindahkan ke Folder Mata Kuliah',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Rekaman audio, transkrip, foto papan tulis, flashcard & kuis dari "${session.title}" akan ikut dipindahkan.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Theme.of(sheetContext).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
            const Divider(height: 1),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: destinations.length,
                itemBuilder: (_, index) {
                  final entry = destinations[index];
                  final course = entry.course;
                  return ListTile(
                    leading: CircleAvatar(
                      radius: 9,
                      backgroundColor: AppTheme.parseHexColor(course.colorHex),
                    ),
                    title: Text(course.name),
                    subtitle: Text(
                      course.lecturerName != null &&
                              course.lecturerName!.isNotEmpty
                          ? '${entry.semesterName} • ${course.lecturerName}'
                          : entry.semesterName,
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.drive_file_move_outlined, size: 20),
                    onTap: () => Navigator.pop(sheetContext, course),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );

  if (selected == null || selected.id == null) return null;

  final oldCourseId = session.courseId;
  await ref.read(sessionRepositoryProvider).moveSessionToCourse(
        sessionId: sessionId,
        targetCourseId: selected.id!,
      );

  ref.invalidate(courseSessionsProvider(oldCourseId));
  ref.invalidate(courseSessionsProvider(selected.id!));
  ref.invalidate(sessionByIdProvider(sessionId));
  ref.invalidate(coursesProvider);
  ref.invalidate(allCoursesWithSemesterProvider);

  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '"${session.title}" berhasil dipindahkan ke folder "${selected.name}".',
          ),
        ),
      );
  }
  return selected;
}
