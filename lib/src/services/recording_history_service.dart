import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/recording_session.dart';

class _AudioOperation {
  final Future<void> Function() stop;
  _AudioOperation(this.stop);
}

class RecordingHistoryService {
  RecordingHistoryService._();
  static final RecordingHistoryService instance = RecordingHistoryService._();

  static const String _boxName = 'recording_sessions_box';

  // Track active audio players/recorders
  final Map<String, dynamic> _activeAudioOperations = {};

  // Track active audio operations by id
  final Map<String, _AudioOperation> _activeAudioOps = {};

  Future<void> initialize() async {
    await Hive.openBox<Map>(_boxName);
  }

  Future<void> saveRecordingSession(RecordingSession session) async {
    try {
      final box = await Hive.openBox<Map>(_boxName);
      await box.put(session.id, session.toJson());
      print('Recording session saved: ${session.id}');
    } catch (e) {
      print('Failed to save recording session: $e');
    }
  }

  Future<List<RecordingSession>> getAllRecordingSessions() async {
    try {
      final box = await Hive.openBox<Map>(_boxName);
      final sessions = <RecordingSession>[];

      for (final key in box.keys) {
        final sessionData = box.get(key);
        if (sessionData != null) {
          try {
            final session = RecordingSession.fromJson(
              Map<String, dynamic>.from(sessionData),
            );
            sessions.add(session);
          } catch (e) {
            print('Failed to parse recording session $key: $e');
          }
        }
      }

      // Sort by start time (newest first)
      sessions.sort((a, b) => b.startTime.compareTo(a.startTime));
      return sessions;
    } catch (e) {
      print('Failed to load recording sessions: $e');
      return [];
    }
  }

  Future<List<RecordingSession>> getRecordingSessionsByPatient(
    String patientId,
  ) async {
    try {
      final allSessions = await getAllRecordingSessions();
      return allSessions
          .where((session) => session.patientId == patientId)
          .toList();
    } catch (e) {
      print('Failed to load recording sessions for patient $patientId: $e');
      return [];
    }
  }

  Future<void> updateRecordingSession(RecordingSession session) async {
    try {
      final box = await Hive.openBox<Map>(_boxName);
      await box.put(session.id, session.toJson());
      print('Recording session updated: ${session.id}');
    } catch (e) {
      print('Failed to update recording session: $e');
    }
  }

  Future<void> deleteRecordingSession(String sessionId) async {
    try {
      final box = await Hive.openBox<Map>(_boxName);
      await box.delete(sessionId);
      print('Recording session deleted: $sessionId');
    } catch (e) {
      print('Failed to delete recording session: $e');
    }
  }

  Future<void> clearAllRecordingSessions() async {
    try {
      final box = await Hive.openBox<Map>(_boxName);
      await box.clear();
      print('All recording sessions cleared');
    } catch (e) {
      print('Failed to clear recording sessions: $e');
    }
  }

  Future<List<RecordingSession>> getAllRecordings(String patientId) async {
    // TODO: implement actual fetch from API / DB
    return <RecordingSession>[];
  }

  Future<RecordingSession?> getRecording(String sessionId) async {
    try {
      final box = await Hive.openBox<Map>(_boxName);
      final sessionData = box.get(sessionId);
      if (sessionData == null) return null;
      return RecordingSession.fromJson(Map<String, dynamic>.from(sessionData));
    } catch (e) {
      print('Failed to get recording $sessionId: $e');
      return null;
    }
  }

  /// Transcribe the audio and translate to English (placeholder).
  /// Replace this with a real speech-to-text + translation service integration.
  Future<String?> transcribeAndTranslate(String sessionId, String audioPath) async {
    try {
      // Simulate transcription + translation delay.
      await Future.delayed(const Duration(seconds: 1));

      // TODO: integrate with real STT (e.g., Google Speech-to-Text) and translation APIs.
      // For now we return a simulated English transcription.
      // You can implement detection of source language and translation here.
      final simulatedTranscription = 'My name is Ayush';

      // Persist transcription into Hive session (if exists)
      final box = await Hive.openBox<Map>(_boxName);
      final sessionData = box.get(sessionId);
      if (sessionData != null) {
        try {
          final session = RecordingSession.fromJson(Map<String, dynamic>.from(sessionData));
          final updated = session.copyWith(transcription: simulatedTranscription);
          await box.put(sessionId, updated.toJson());
        } catch (e) {
          print('Failed to update transcription for $sessionId: $e');
        }
      }

      return simulatedTranscription;
    } catch (e) {
      print('Transcription error for $sessionId: $e');
      return null;
    }
  }

  // Register an audio operation so it can be stopped later.
  void _registerAudioOp(String id, _AudioOperation op) {
    _activeAudioOps[id] = op;
  }

  void _unregisterAudioOp(String id) {
    _activeAudioOps.remove(id);
  }

  // Stop all active audio operations (called from pages' dispose)
  void stopAllAudioOperations() {
    for (final entry in _activeAudioOps.entries.toList()) {
      try {
        entry.value.stop();
      } catch (_) {
        // ignore
      }
    }
    _activeAudioOps.clear();
  }

  // Example playAudio stub. Replace with your audio player logic.
  // onComplete and onError should not call the page's setState directly.
  Future<void> playAudio(
    String id,
    String audioPath, {
    required VoidCallback onComplete,
    required void Function(Object) onError,
  }) async {
    // If an operation exists with same id, stop it first
    if (_activeAudioOps.containsKey(id)) {
      try {
        await _activeAudioOps[id]!.stop();
      } catch (_) {}
      _unregisterAudioOp(id);
    }

    // Replace with actual audio playback integration.
    // Here we simulate playback using a timer as a placeholder.
    final completer = Completer<void>();
    Timer? timer;
    timer = Timer(Duration(seconds: 1), () {
      try {
        onComplete();
        completer.complete();
      } catch (e) {
        onError(e);
        completer.completeError(e);
      } finally {
        if (timer != null) timer.cancel();
      }
    });

    // register stop function
    _registerAudioOp(id, _AudioOperation(() async {
      if (timer != null && timer.isActive) timer.cancel();
      // additional player cleanup if used
      return;
    }));

    try {
      return await completer.future;
    } finally {
      _unregisterAudioOp(id);
    }
  }
}
