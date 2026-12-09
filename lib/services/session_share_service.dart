import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

import '../models/lecture_session.dart';
import '../models/transcript_segment.dart';
import 'ai_response_parser.dart';
import 'lecture_recorder_service.dart';

/// Shares lecture audio files (from app-private sandbox via Android FileProvider)
/// and formatted AI summaries/transcripts using the native Android share sheet.
class SessionShareService {
  const SessionShareService();

  /// Shares the raw lecture audio file of [session] with a clean readable filename.
  Future<void> shareAudio(LectureSession session) async {
    final path = session.audioPath;
    if (path.isEmpty || !await File(path).exists()) {
      throw StateError('File audio rekaman tidak ditemukan di perangkat.');
    }

    final ext = p.extension(path).toLowerCase();
    final normalizedExt = ext.isEmpty ? '.m4a' : ext;
    final mimeType = _detectMimeType(normalizedExt);
    final friendlyName = buildFriendlyFileName(session.title, normalizedExt);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: mimeType)],
        fileNameOverrides: [friendlyName],
        subject: session.title,
      ),
    );
  }

  /// Shares the formatted AI summary, glossary, action items, and transcript text.
  Future<void> shareSummaryAndTranscript({
    required LectureSession session,
    required List<TranscriptSegment> segments,
    String? courseName,
  }) async {
    final text = buildShareableNotesText(
      session: session,
      segments: segments,
      courseName: courseName,
    );
    if (text.trim().isEmpty) {
      throw StateError('Belum ada rangkuman atau transkrip untuk dibagikan.');
    }

    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: session.title,
      ),
    );
  }

  /// Builds a clean filesystem-safe filename for sharing (e.g., `Tenun_20_Nov.m4a`).
  static String buildFriendlyFileName(String title, String extension) {
    final cleaned = title
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9\s_-]'), '')
        .replaceAll(RegExp(r'\s+'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final base = cleaned.isEmpty
        ? 'Rekaman_Myako'
        : (cleaned.length > 60 ? cleaned.substring(0, 60) : cleaned);
    final ext = extension.startsWith('.') ? extension : '.$extension';
    return '$base$ext';
  }

  /// Formats structured AI summary and timestamped transcript into readable text.
  static String buildShareableNotesText({
    required LectureSession session,
    required List<TranscriptSegment> segments,
    String? courseName,
  }) {
    final buf = StringBuffer();
    buf.writeln('=== ${session.title} ===');
    if (courseName != null && courseName.trim().isNotEmpty) {
      buf.writeln('Mata Kuliah: ${courseName.trim()}');
    }
    buf.writeln(
      'Tanggal: ${DateFormat('dd MMM yyyy, HH:mm').format(session.recordedAt)}',
    );
    buf.writeln(
      'Durasi: ${LectureRecorderService.formatDurationMs(session.durationMs)}',
    );

    if (session.summaryTldr != null && session.summaryTldr!.trim().isNotEmpty) {
      buf.writeln('\n[RINGKASAN EKSEKUTIF]');
      buf.writeln(session.summaryTldr!.trim());
    }

    final points = AiResponseParser.decodeStringList(session.summaryPointsJson);
    if (points.isNotEmpty) {
      buf.writeln('\n[POIN-POIN UTAMA]');
      for (final pt in points) {
        buf.writeln('- $pt');
      }
    }

    if (session.whiteboardSynthesis != null &&
        session.whiteboardSynthesis!.trim().isNotEmpty) {
      buf.writeln('\n[PAPAN TULIS / SLIDE]');
      buf.writeln(session.whiteboardSynthesis!.trim());
    }

    final actionItems =
        AiResponseParser.decodeStringList(session.actionItemsJson);
    if (actionItems.isNotEmpty) {
      buf.writeln('\n[INFO TUGAS & UJIAN]');
      for (final item in actionItems) {
        buf.writeln('- $item');
      }
    }

    final glossary = AiResponseParser.decodeGlossary(session.glossaryJson);
    if (glossary.isNotEmpty) {
      buf.writeln('\n[GLOSARIUM]');
      for (final g in glossary) {
        buf.writeln('- ${g.term}: ${g.definition}');
      }
    }

    if (segments.isNotEmpty) {
      buf.writeln('\n[TRANSKRIP BER-TIMESTAMP]');
      for (final seg in segments) {
        final time = LectureRecorderService.formatDurationMs(seg.startMs);
        buf.writeln('[$time] ${seg.textContent}');
      }
    }

    buf.writeln('\n— Dibagikan dari Myako (Smart Lecture Notes)');
    return buf.toString();
  }

  String _detectMimeType(String ext) {
    return switch (ext) {
      '.mp3' => 'audio/mpeg',
      '.wav' => 'audio/wav',
      '.ogg' => 'audio/ogg',
      '.aac' => 'audio/aac',
      _ => 'audio/mp4',
    };
  }
}
