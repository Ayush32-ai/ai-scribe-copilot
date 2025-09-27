import 'package:flutter/material.dart';
import '../services/recording_history_service.dart';
import '../models/recording_session.dart';

class PatientDetailsPage extends StatefulWidget {
  const PatientDetailsPage({
    super.key,
    required this.patientId,
    required this.patientName,
  });

  final String patientId;
  final String patientName;

  @override
  State<PatientDetailsPage> createState() => _PatientDetailsPageState();
}

class _PatientDetailsPageState extends State<PatientDetailsPage> {
  List<RecordingSession> _recordings = [];
  bool _loading = true;
  String? _error;
  String _selectedLanguage = 'en-US';
  String? _liveCaption; // NEW: show English subtitle after playback

  // Track if widget has been disposed (extra safety over mounted)
  bool _isDisposed = false;

  // Optional: id of currently playing audio or any handle you use
  String? _currentAudioId;

  @override
  void initState() {
    super.initState();
    _loadRecordings();
  }

  // Safe setState wrapper to avoid calling setState after dispose
  void _safeSetState(VoidCallback fn) {
    if (!mounted || _isDisposed) return;
    setState(fn);
  }

  Future<void> _loadRecordings() async {
    // Use safeSetState instead of setState directly
    _safeSetState(() {
      _loading = true;
      _error = null;
    });

    try {
      final recordings = await RecordingHistoryService.instance
          .getAllRecordings(widget.patientId);

      // safe update
      _safeSetState(() {
        _recordings = recordings..sort((a, b) => b.startTime.compareTo(a.startTime));
        _loading = false;
      });
    } catch (e) {
      _safeSetState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _formatDuration(int seconds) {
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    final secs = seconds % 60;

    if (hours > 0) {
      return '${hours}h ${minutes}m ${secs}s';
    } else if (minutes > 0) {
      return '${minutes}m ${secs}s';
    } else {
      return '${secs}s';
    }
  }

  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFDC143C),
      appBar: AppBar(
        backgroundColor: const Color(0xFFDC143C),
        foregroundColor: Colors.black,
        title: Row(
          children: [
            Text('Patient Details: ${widget.patientName}'),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.info_outline),
              onPressed: () => _showPatientHistory(context),
            ),
          ],
        ),
        actions: [
          // Language selector dropdown
          DropdownButton<String>(
            value: _selectedLanguage,
            items: [
              DropdownMenuItem(value: 'en-US', child: Text('English')),
              DropdownMenuItem(value: 'hi-IN', child: Text('Hindi')),
              // Add more languages as needed
            ],
            onChanged: (String? value) {
              setState(() {
                _selectedLanguage = value ?? 'en-US';
                // Trigger transcription update with new language
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadRecordings,
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(color: Color(0xFFDC143C)),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Patient Info Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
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
                      Row(
                        children: [
                          Container(
                            width: 60,
                            height: 60,
                            decoration: BoxDecoration(
                              color: Colors.blue,
                              borderRadius: BorderRadius.circular(30),
                            ),
                            child: const Icon(
                              Icons.person,
                              color: Colors.white,
                              size: 30,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  widget.patientName,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Patient ID: ${widget.patientId}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: _buildStatCard(
                              'Total Recordings',
                              '${_recordings.length}',
                              Icons.mic,
                              Colors.blue,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildStatCard(
                              'Total Duration',
                              _formatDuration(
                                _recordings.fold(
                                  0,
                                  (sum, r) => sum + r.duration,
                                ),
                              ),
                              Icons.timer,
                              Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Recordings List
                Text(
                  'Recording History',
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 12),

                if (_loading)
                  const Center(
                    child: CircularProgressIndicator(color: Colors.white),
                  )
                else if (_error != null)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.red.shade100,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.red.shade300),
                    ),
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  )
                else if (_recordings.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Center(
                      child: Text(
                        'No recordings found for this patient',
                        style: TextStyle(fontSize: 16, color: Colors.grey),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ListView.builder(
                      itemCount: _recordings.length,
                      itemBuilder: (context, index) {
                        final recording = _recordings[index];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.1),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: ListTile(
                            contentPadding: const EdgeInsets.all(16),
                            leading: Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: _getStatusColor(recording.status),
                                borderRadius: BorderRadius.circular(25),
                              ),
                              child: Icon(
                                _getStatusIcon(recording.status),
                                color: Colors.white,
                                size: 24,
                              ),
                            ),
                            title: Text(
                              'Recording ${index + 1}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: Colors.black,
                              ),
                            ),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: 4),
                                Text(
                                  _formatDateTime(recording.startTime),
                                  style: const TextStyle(color: Colors.grey),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Duration: ${_formatDuration(recording.duration)}',
                                  style: const TextStyle(color: Colors.grey),
                                ),
                                _buildTranscriptionWidget(recording),
                              ],
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Play button — generates transcription in English after playback
                                if (recording.localFilePath != null)
                                  IconButton(
                                    icon: Icon(
                                      _currentAudioId == recording.id
                                          ? Icons.pause_circle_filled
                                          : Icons.play_circle_fill,
                                      color: Colors.blue,
                                    ),
                                    onPressed: () => _playRecordingAudio(
                                      recording.id,
                                      recording.localFilePath ?? '',
                                    ),
                                  ),
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.chevron_right,
                                  color: Colors.grey.shade400,
                                ),
                              ],
                            ),
                            onTap: () {
                              // Navigate to recording details or playback
                              _showRecordingDetails(recording);
                            },
                          ),
                        );
                      },
                    ),
                  ),

                // Moved live caption INSIDE the Column so it's part of the body
                if (_liveCaption != null) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                    decoration: BoxDecoration(
                      color: Colors.black87,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _liveCaption!,
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showPatientHistory(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Patient History'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Diagnosis: Hypertension, Type 2 Diabetes'),
              const SizedBox(height: 8),
              Text('Current Medications:'),
              Text('- Metformin 500mg'),
              Text('- Lisinopril 10mg'),
              const SizedBox(height: 8),
              Text('Allergies:'),
              Text('- Penicillin'),
              const SizedBox(height: 8),
              Text('Last Visit: ${_formatDateTime(DateTime.now().subtract(Duration(days: 30)))}'),
              const SizedBox(height: 16),
              Text('Medical Notes:'),
              Text('Patient is responding well to current medication regimen. Blood pressure and blood sugar levels are stable.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: const TextStyle(fontSize: 12, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'completed':
        return Colors.green;
      case 'recording':
        return Colors.orange;
      case 'failed':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'completed':
        return Icons.check_circle;
      case 'recording':
        return Icons.mic;
      case 'failed':
        return Icons.error;
      default:
        return Icons.help;
    }
  }

  // Example wrapper to play audio for a recording. Ensure service uses callbacks
  // that do not call this State's setState directly; this wrapper checks mounted.
  Future<void> _playRecordingAudio(String recordingId, String audioPath) async {
    if (audioPath.isEmpty) return;

    // stop any previous audio
    RecordingHistoryService.instance.stopAllAudioOperations();

    // register current id so dispose knows what to stop
    _currentAudioId = recordingId;
    _safeSetState(() {
      _liveCaption = 'Transcribing...';
    });

    try {
      await RecordingHistoryService.instance.playAudio(
        recordingId,
        audioPath,
        onComplete: () {
          // ensure UI updates for playback end
          _safeSetState(() {
            _currentAudioId = null;
          });
        },
        onError: (error) {
          if (mounted && !_isDisposed) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Error playing audio: $error')),
            );
          }
          _safeSetState(() {
            _currentAudioId = null;
            _liveCaption = null;
          });
        },
      );

      // After playback completes, request transcription+translation (to English)
      final transcription = await RecordingHistoryService.instance
          .transcribeAndTranslate(recordingId, audioPath);

      if (transcription != null && transcription.isNotEmpty) {
        // update in-memory list and persist
        _safeSetState(() {
          _liveCaption = transcription;
          final idx = _recordings.indexWhere((r) => r.id == recordingId);
          if (idx >= 0) {
            _recordings[idx] =
                _recordings[idx].copyWith(transcription: transcription);
          }
        });
      } else {
        _safeSetState(() {
          _liveCaption = null;
        });
      }
    } catch (e) {
      if (mounted && !_isDisposed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error playing audio: $e')),
        );
      }
      _safeSetState(() {
        _currentAudioId = null;
        _liveCaption = null;
      });
    }
  }

  void _showRecordingDetails(RecordingSession recording) {
    if (!mounted || _isDisposed) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Recording Details'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Patient: ${recording.patientName}'),
              const SizedBox(height: 8),
              Text('Start Time: ${_formatDateTime(recording.startTime)}'),
              if (recording.endTime != null) ...[
                const SizedBox(height: 8),
                Text('End Time: ${_formatDateTime(recording.endTime!)}'),
              ],
              const SizedBox(height: 8),
              Text('Duration: ${_formatDuration(recording.duration)}'),
              const SizedBox(height: 8),
              Text('Status: ${recording.status}'),
              if (recording.transcription != null) ...[
                const SizedBox(height: 16),
                const Text(
                  'Transcription:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(recording.transcription!),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildTranscriptionWidget(RecordingSession recording) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (recording.transcription != null) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Transcription ($_selectedLanguage):',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  recording.transcription!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.black87,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  @override
  void dispose() {
    // mark disposed and stop audio / cancel ongoing service operations
    _isDisposed = true;
    // Ensure any audio/timers in your service are stopped
    RecordingHistoryService.instance.stopAllAudioOperations();

    // If you have other subscriptions/timers, cancel them here:
    // _myTimer?.cancel();
    super.dispose();
  }
}
