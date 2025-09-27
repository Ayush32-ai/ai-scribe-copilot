import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:record/record.dart';

import '../services/recording_service.dart';
import '../services/recording_history_service.dart';
import '../services/background_recording_service.dart';
import '../services/transcription_service.dart';
import '../models/recording_session.dart';

class SessionPage extends StatefulWidget {
  const SessionPage({
    super.key,
    required this.patientId,
    required this.patientName,
    required this.userId,
  });

  final String patientId;
  final String patientName;
  final String userId;

  @override
  State<SessionPage> createState() => _SessionPageState();
}

class _SessionPageState extends State<SessionPage> {
  final AudioRecorder _recorder = AudioRecorder();
  String? _sessionId;
  bool _recording = false;
  String? _error;
  Timer? _chunkTimer;
  int _chunkCounter = 0;
  String _mimeType = 'audio/wav';
  Directory? _chunksDir;
  RecordingSession? _currentSession;
  DateTime? _recordingStartTime;

  @override
  void dispose() {
    _chunkTimer?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  Future<void> _ensurePermissions() async {
    final mic = await Permission.microphone.request();
    if (!mic.isGranted) {
      throw Exception('Microphone permission not granted');
    }
  }

  Future<void> _startSessionAndRecord() async {
    setState(() {
      _error = null;
    });
    try {
      await _ensurePermissions();
      final now = DateTime.now().toUtc().toIso8601String();

      // Use Firebase token for API call
      final Response createRes = await RecordingService.instance.createSession(
        patientId: widget.patientId,
        userId: widget.userId,
        patientName: widget.patientName,
        startTimeIso: now,
        templateId: 'new_patient_visit',
      );

      print('Session creation response status: ${createRes.statusCode}');
      print('Session creation response data: ${createRes.data}');

      String? sessionId;

      // Check if response is HTML (sign-in page) instead of JSON
      if (createRes.data is String &&
          createRes.data.toString().contains('<!DOCTYPE html>')) {
        print('API returned HTML sign-in page instead of JSON data');
        // Generate a local session ID as fallback
        sessionId = 'local_session_${DateTime.now().millisecondsSinceEpoch}';
        print('Using local session ID as fallback: $sessionId');
      } else if (createRes.data is Map && createRes.data['id'] != null) {
        sessionId = createRes.data['id']?.toString();
        print('Session created with Firebase token: $sessionId');
      } else {
        print('Invalid API response format: ${createRes.data.runtimeType}');
        // Generate a local session ID as fallback
        sessionId = 'local_session_${DateTime.now().millisecondsSinceEpoch}';
        print('Using local session ID as fallback: $sessionId');
      }

      if (sessionId == null || sessionId.isEmpty) {
        throw Exception('No session id available');
      }
      _sessionId = sessionId;

      final dir = await getTemporaryDirectory();
      _chunksDir = Directory(p.join(dir.path, 'chunks_$sessionId'));
      if (!await _chunksDir!.exists())
        await _chunksDir!.create(recursive: true);

      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          numChannels: 1,
          sampleRate: 16000,
        ),
        path: p.join(_chunksDir!.path, 'live.wav'),
      );

      _recordingStartTime = DateTime.now();

      // Create recording session for history
      final recordingId = 'recording_${DateTime.now().millisecondsSinceEpoch}';
      final finalRecordingPath = p.join(_chunksDir!.path, '${recordingId}.wav');
      _currentSession = RecordingSession(
        id: recordingId,
        patientId: widget.patientId,
        patientName: widget.patientName,
        userId: widget.userId,
        startTime: _recordingStartTime!,
        duration: 0,
        chunkCount: 0,
        status: 'recording',
        localFilePath: finalRecordingPath,
        sessionId: sessionId,
      );

      print('Recording session created with file path: $finalRecordingPath');

      // Save to history
      await RecordingHistoryService.instance.saveRecordingSession(
        _currentSession!,
      );

      setState(() {
        _recording = true;
      });

      // Start background recording service
      await BackgroundRecordingService.instance.startBackgroundRecording(
        patientId: widget.patientId,
        patientName: widget.patientName,
        userId: widget.userId,
      );

      // Don't start chunk timer for continuous recording
      // _chunkTimer = Timer.periodic(
      //   const Duration(seconds: 5),
      //   (_) => _cutAndUploadChunk(),
      // );
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    }
  }

  Future<void> _cutAndUploadChunk() async {
    if (!_recording || _sessionId == null) return;
    try {
      _chunkCounter += 1;
      final chunkPath = p.join(_chunksDir!.path, 'chunk_$_chunkCounter.wav');

      final path = await _recorder.stop();
      if (path == null) return;
      await File(path).rename(chunkPath);
      await _recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          numChannels: 1,
          sampleRate: 16000,
        ),
        path: p.join(_chunksDir!.path, 'live.wav'),
      );

      final bytes = await File(chunkPath).readAsBytes();

      try {
        final presigned = await RecordingService.instance.getPresignedUrl(
          sessionId: _sessionId!,
          chunkNumber: _chunkCounter,
          mimeType: _mimeType,
        );

        print('Presigned URL response status: ${presigned.statusCode}');
        print('Presigned URL response data: ${presigned.data}');

        // Safely access response data
        final responseData = presigned.data;
        if (responseData is Map<String, dynamic>) {
          final url = responseData['url']?.toString() ?? '';
          final gcsPath = responseData['gcsPath']?.toString() ?? '';
          final publicUrl = responseData['publicUrl']?.toString() ?? '';

          print(
            'Presigned URL data: url=$url, gcsPath=$gcsPath, publicUrl=$publicUrl',
          );

          if (url.isNotEmpty) {
            await RecordingService.instance.uploadChunkToPresignedUrl(
              url: url,
              bytes: bytes,
              mimeType: _mimeType,
            );

            await RecordingService.instance.notifyChunkUploaded(
              sessionId: _sessionId!,
              gcsPath: gcsPath,
              chunkNumber: _chunkCounter,
              isLast: false,
              totalChunksClient: _chunkCounter,
              publicUrl: publicUrl,
              mimeType: _mimeType,
              selectedTemplate: 'New Patient Visit',
              selectedTemplateId: 'new_patient_visit',
            );
          } else {
            print('No presigned URL received, skipping upload');
          }
        } else {
          print('Invalid response data format: ${responseData.runtimeType}');
          print('Skipping chunk upload due to invalid response format');
        }
      } catch (e) {
        print('Failed to get presigned URL: $e');
        print('Skipping chunk upload due to API error');
        // Continue recording even if upload fails
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    }
  }

  Future<void> _stopRecording() async {
    _chunkTimer?.cancel();

    // Stop background recording service
    await BackgroundRecordingService.instance.stopBackgroundRecording();

    if (_recording) {
      final path = await _recorder.stop();
      if (path != null) {
        _chunkCounter += 1;
        final chunkPath = p.join(_chunksDir!.path, 'chunk_$_chunkCounter.wav');
        await File(path).rename(chunkPath);

        // Copy the final chunk to the main recording file
        if (_currentSession != null) {
          try {
            await File(chunkPath).copy(_currentSession!.localFilePath!);
            print(
              'Final recording saved to: ${_currentSession!.localFilePath}',
            );
          } catch (e) {
            print('Failed to copy final recording: $e');
          }
        }
      }

      // Update recording session with final data
      if (_currentSession != null && _recordingStartTime != null) {
        final endTime = DateTime.now();
        final duration = endTime.difference(_recordingStartTime!).inSeconds;

        // Generate transcription for the recording
        String? transcription;
        if (_currentSession!.localFilePath != null) {
          try {
            transcription = await TranscriptionService.instance.transcribeAudio(
              _currentSession!.localFilePath!,
            );
            print('Transcription generated: $transcription');
          } catch (e) {
            print('Failed to generate transcription: $e');
            transcription = 'Transcription failed: ${e.toString()}';
          }
        }

        final updatedSession = _currentSession!.copyWith(
          endTime: endTime,
          duration: duration,
          chunkCount: _chunkCounter,
          status: 'completed',
          transcription: transcription,
        );

        await RecordingHistoryService.instance.updateRecordingSession(
          updatedSession,
        );
        _currentSession = updatedSession;
        print('Recording completed: ${updatedSession.localFilePath}');
      }
    }
    setState(() {
      _recording = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(
        0xFFDC143C,
      ), // Red background to match home page
      appBar: AppBar(
        backgroundColor: const Color(0xFFDC143C), // Red app bar
        foregroundColor: Colors.black, // Black text
        title: Text('Session: ${widget.patientName}'),
      ),
      body: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFDC143C), // Full red background
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Session info card
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white, // White box
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.2),
                        blurRadius: 6,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_sessionId != null)
                        Text(
                          'Session ID: $_sessionId',
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 16,
                          ),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        'Chunks sent: $_chunkCounter',
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // Error message
                if (_error != null)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.red.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade300),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                if (_error != null) const SizedBox(height: 16),

                // Recording buttons
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _recording ? null : _startSessionAndRecord,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue, // Blue button
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: const Text(
                          'Start Recording',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _recording ? _stopRecording : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _recording
                              ? Colors.red
                              : Colors
                                    .grey, // Red when recording, grey when disabled
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: const Text(
                          'Stop Recording',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Recording status
                if (_recording)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: const Row(
                      children: [
                        Icon(Icons.mic, color: Colors.green),
                        SizedBox(width: 8),
                        Text(
                          'Recording in progress...',
                          style: TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
