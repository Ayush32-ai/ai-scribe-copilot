import 'dart:async';
import 'dart:io';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:permission_handler/permission_handler.dart';

class BackgroundRecordingService {
  BackgroundRecordingService._();
  static final BackgroundRecordingService instance =
      BackgroundRecordingService._();

  static const String _channelName = 'background_recording';
  static const String _methodStartRecording = 'startRecording';
  static const String _methodStopRecording = 'stopRecording';
  static const String _methodIsRecording = 'isRecording';

  bool _isInitialized = false;

  // Static variables for background service
  static bool _isRecording = false;
  static AudioRecorder? _recorder;
  static String? _currentRecordingPath;
  static Timer? _chunkTimer;
  static int _chunkCounter = 0;
  static Directory? _chunksDir;

  Future<void> initialize() async {
    if (_isInitialized) return;

    final service = FlutterBackgroundService();

    // Configure the service
    await service.configure(
      androidConfiguration: AndroidConfiguration(
        onStart: onStart,
        autoStart: false,
        isForegroundMode: true,
        notificationChannelId: 'background_recording_channel',
        initialNotificationTitle: 'MediNote Recording',
        initialNotificationContent: 'Recording in progress...',
        foregroundServiceNotificationId: 888,
      ),
      iosConfiguration: IosConfiguration(
        autoStart: false,
        onForeground: onStart,
        onBackground: onIosBackground,
      ),
    );

    _isInitialized = true;
  }

  @pragma('vm:entry-point')
  static void onStart(ServiceInstance service) async {
    // This is called when the service starts
    service.on('startRecording').listen((event) async {
      if (event != null) {
        await _startRecording(service, event);
      }
    });

    service.on('stopRecording').listen((event) async {
      await _stopRecording(service);
    });

    service.on('isRecording').listen((event) async {
      service.invoke('recordingStatus', {'isRecording': _isRecording});
    });
  }

  @pragma('vm:entry-point')
  static bool onIosBackground(ServiceInstance service) {
    // iOS background handling
    return true;
  }

  static Future<void> _startRecording(
    ServiceInstance service,
    Map<String, dynamic> data,
  ) async {
    try {
      if (_isRecording) return;

      // Request permissions
      final micPermission = await Permission.microphone.request();
      if (!micPermission.isGranted) {
        service.invoke('recordingError', {
          'error': 'Microphone permission not granted',
        });
        return;
      }

      // Initialize recorder
      _recorder = AudioRecorder();

      // Create recording directory
      final dir = await getTemporaryDirectory();
      _chunksDir = Directory(
        p.join(
          dir.path,
          'background_chunks_${DateTime.now().millisecondsSinceEpoch}',
        ),
      );
      if (!await _chunksDir!.exists()) {
        await _chunksDir!.create(recursive: true);
      }

      // Start recording
      _currentRecordingPath = p.join(
        _chunksDir!.path,
        'background_recording.wav',
      );
      await _recorder!.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          numChannels: 1,
          sampleRate: 16000,
        ),
        path: _currentRecordingPath!,
      );

      _isRecording = true;
      _chunkCounter = 0;

      // Start chunk timer (every 5 seconds)
      _chunkTimer = Timer.periodic(const Duration(seconds: 5), (timer) async {
        await _processChunk(service);
      });

      service.invoke('recordingStarted', {
        'path': _currentRecordingPath,
        'timestamp': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      service.invoke('recordingError', {'error': e.toString()});
    }
  }

  static Future<void> _stopRecording(ServiceInstance service) async {
    try {
      if (!_isRecording) return;

      _chunkTimer?.cancel();
      _chunkTimer = null;

      if (_recorder != null) {
        final path = await _recorder!.stop();
        if (path != null) {
          _chunkCounter += 1;
          final chunkPath = p.join(
            _chunksDir!.path,
            'chunk_$_chunkCounter.wav',
          );
          await File(path).rename(chunkPath);
        }
        _recorder!.dispose();
        _recorder = null;
      }

      _isRecording = false;

      service.invoke('recordingStopped', {
        'path': _currentRecordingPath,
        'timestamp': DateTime.now().toIso8601String(),
        'chunks': _chunkCounter,
      });
    } catch (e) {
      service.invoke('recordingError', {'error': e.toString()});
    }
  }

  static Future<void> _processChunk(ServiceInstance service) async {
    if (!_isRecording || _recorder == null) return;

    try {
      _chunkCounter += 1;
      final chunkPath = p.join(_chunksDir!.path, 'chunk_$_chunkCounter.wav');

      final path = await _recorder!.stop();
      if (path != null) {
        await File(path).rename(chunkPath);
      }

      // Restart recording for next chunk
      await _recorder!.start(
        const RecordConfig(
          encoder: AudioEncoder.wav,
          numChannels: 1,
          sampleRate: 16000,
        ),
        path: p.join(_chunksDir!.path, 'background_recording.wav'),
      );

      service.invoke('chunkProcessed', {
        'chunkNumber': _chunkCounter,
        'path': chunkPath,
        'timestamp': DateTime.now().toIso8601String(),
      });
    } catch (e) {
      service.invoke('recordingError', {
        'error': 'Chunk processing failed: $e',
      });
    }
  }

  Future<void> startBackgroundRecording({
    required String patientId,
    required String patientName,
    required String userId,
  }) async {
    if (!_isInitialized) {
      await initialize();
    }

    final service = FlutterBackgroundService();
    service.invoke('startRecording', {
      'patientId': patientId,
      'patientName': patientName,
      'userId': userId,
    });
  }

  Future<void> stopBackgroundRecording() async {
    final service = FlutterBackgroundService();
    service.invoke('stopRecording');
  }

  Future<bool> isRecording() async {
    final service = FlutterBackgroundService();
    final response = service.invoke('isRecording');
    return false; // Simplified for now
  }

  Future<void> dispose() async {
    _chunkTimer?.cancel();
    _recorder?.dispose();
    _isRecording = false;
  }
}
