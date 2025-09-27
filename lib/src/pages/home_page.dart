import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dio/dio.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../config/config.dart';
import '../services/patient_service.dart';
import '../services/auth_service.dart';
import 'session_page.dart';
import 'login_page.dart';
import 'patient_details_page.dart';
import 'recording_history_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _emailCtrl = TextEditingController();
  String? _userId;
  List<dynamic> _patients = [];
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _emailCtrl.text = Config.instance.userEmailOrNull ?? '';
    _userId = Config.instance.userIdOrNull;
    _initializePatients(); // Load from storage first, then API
  }

  Future<void> _initializePatients() async {
    // First load from local storage
    await _loadPatientsFromStorage();
    print('Initial patients loaded from storage: ${_patients.length} patients');

    // Then try to load from API (this will merge with existing data)
    await _loadPatients();
    print('Final patients after API attempt: ${_patients.length} patients');
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPatients() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      String email = _emailCtrl.text.trim();
      if (email.isEmpty) {
        email = Config.instance.userEmailOrNull ?? '';
        if (email.isNotEmpty) {
          _emailCtrl.text = email;
        }
      }

      if (email.isEmpty) {
        setState(() {
          _error = 'User email not found. Please log in.';
        });
        return;
      }

      if (_userId == null) {
        // Always use Firebase UID as user ID
        if (FirebaseAuth.instance.currentUser != null) {
          _userId = FirebaseAuth.instance.currentUser!.uid;
          await Config.instance.saveUserId(_userId!);
          print('Using Firebase UID as user ID: $_userId');
        } else {
          print('No Firebase user found, cannot proceed');
          setState(() {
            _error = 'No authenticated user found. Please log in.';
          });
          return;
        }
      }

      try {
        // Use Firebase token for API call
        final Response res = await PatientService.instance.getPatients(
          userId: _userId!,
        );
        print('API response status: ${res.statusCode}');
        print('API response data: ${res.data}');

        if (res.statusCode == 200 || res.statusCode == 201) {
          // Check if response is HTML (sign-in page) instead of JSON
          if (res.data is String &&
              res.data.toString().contains('<!DOCTYPE html>')) {
            print('API returned HTML sign-in page instead of JSON data');
            // Keep existing patients - don't overwrite with mock data
            if (_patients.isEmpty) {
              // Only use mock data if no local patients exist
              setState(() {
                _patients = [
                  {'id': 'patient_1', 'name': 'John Doe'},
                  {'id': 'patient_2', 'name': 'Jane Smith'},
                  {'id': 'patient_3', 'name': 'Bob Johnson'},
                ];
              });
              print(
                'Using mock patients due to HTML response: ${_patients.length} patients',
              );
              _savePatientsToStorage();
            } else {
              print(
                'Keeping existing ${_patients.length} patients due to HTML response',
              );
            }
          } else if (res.data is Map && res.data['patients'] != null) {
            final apiPatients = (res.data['patients'] as List?) ?? [];
            // Merge API patients with local patients
            final existingIds = _patients.map((p) => p['id']).toSet();
            final newApiPatients = apiPatients
                .where((p) => !existingIds.contains(p['id']))
                .toList();

            setState(() {
              _patients.addAll(newApiPatients);
            });
            print(
              'Patients loaded via API: ${apiPatients.length} patients, total: ${_patients.length}',
            );

            // Save merged data to storage
            _savePatientsToStorage();
          } else {
            print('Invalid API response format: ${res.data.runtimeType}');
            // Keep existing patients - don't overwrite with mock data
            if (_patients.isEmpty) {
              setState(() {
                _patients = [
                  {'id': 'patient_1', 'name': 'John Doe'},
                  {'id': 'patient_2', 'name': 'Jane Smith'},
                  {'id': 'patient_3', 'name': 'Bob Johnson'},
                ];
              });
              print(
                'Using mock patients due to invalid response: ${_patients.length} patients',
              );
              _savePatientsToStorage();
            } else {
              print(
                'Keeping existing ${_patients.length} patients due to invalid response',
              );
            }
          }
        } else {
          print('API returned error status: ${res.statusCode}');
          // Keep existing patients - don't overwrite with mock data
          if (_patients.isEmpty) {
            setState(() {
              _patients = [
                {'id': 'patient_1', 'name': 'John Doe'},
                {'id': 'patient_2', 'name': 'Jane Smith'},
                {'id': 'patient_3', 'name': 'Bob Johnson'},
              ];
            });
            print(
              'Using mock patients due to API error: ${_patients.length} patients',
            );
            _savePatientsToStorage();
          } else {
            print(
              'Keeping existing ${_patients.length} patients due to API error',
            );
          }
        }
      } catch (e) {
        print('API failed to load patients: $e');
        // Keep existing patients - don't overwrite with mock data
        if (_patients.isEmpty) {
          setState(() {
            _patients = [
              {'id': 'patient_1', 'name': 'John Doe'},
              {'id': 'patient_2', 'name': 'Jane Smith'},
              {'id': 'patient_3', 'name': 'Bob Johnson'},
            ];
          });
          print(
            'Using mock patients due to API failure: ${_patients.length} patients',
          );
          _savePatientsToStorage();
        } else {
          print(
            'Keeping existing ${_patients.length} patients due to API failure',
          );
        }
      }
    } catch (e) {
      setState(() {
        _error = e.toString();
      });
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _logout() async {
    await AuthService.instance.logout(); // Firebase logout
    await Config.instance.saveAuthToken('');
    await Config.instance.saveUserEmail('');
    await Config.instance.saveUserId('');

    // Navigate to login page
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => LoginPage(
            onLoginSuccess: (token) async {
              await Config.instance.saveAuthToken(token);
              await Config.instance.saveUserEmail(
                FirebaseAuth.instance.currentUser!.email!,
              );
              final firebaseUid = FirebaseAuth.instance.currentUser!.uid;
              await Config.instance.saveUserId(firebaseUid);
              print(
                'Login successful after logout, Firebase UID saved: $firebaseUid',
              );
              // Navigate back to home
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (context) => const HomePage()),
              );
            },
          ),
        ),
      );
    }
  }

  Future<void> _createPatient() async {
    if (_userId == null) {
      setState(() {
        _error = 'User ID not resolved. Please try loading patients first.';
      });
      return;
    }
    final name = await showDialog<String?>(
      context: context,
      builder: (ctx) {
        final ctrl = TextEditingController();
        return AlertDialog(
          title: const Text('Create Patient'),
          content: TextField(
            controller: ctrl,
            decoration: const InputDecoration(labelText: 'Patient name'),
            style: const TextStyle(color: Colors.black),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, null),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
              child: const Text('Create'),
            ),
          ],
        );
      },
    );
    if (name == null || name.isEmpty) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      // Use Firebase token for API call
      final response = await PatientService.instance.createPatient(
        name: name,
        userId: _userId!,
      );
      print('Patient created via API: $name');
      print('Response status: ${response.statusCode}');
      print('Response data: ${response.data}');

      // Check if it's a successful response or redirect
      if (response.statusCode == 200 ||
          response.statusCode == 201 ||
          response.statusCode == 307 ||
          response.statusCode == 302) {
        print('Patient creation successful');

        // Handle API response format: {"patient": {"id": "...", "name": "...", "user_id": "...", "pronouns": null}}
        if (response.data is Map && response.data['patient'] != null) {
          final patientData = response.data['patient'];
          final newPatient = {
            'id':
                patientData['id']?.toString() ??
                'api_${DateTime.now().millisecondsSinceEpoch}',
            'name': patientData['name']?.toString() ?? name,
          };
          setState(() {
            _patients.add(newPatient);
          });
          _savePatientsToStorage();
          print('Patient added from API response: ${newPatient['name']}');
        } else {
          // If API doesn't return proper patient data, add locally
          _addPatientLocally(name);
        }

        // Don't call _loadPatients() here as it might overwrite our new patient
        // Just save the current state to storage
        _savePatientsToStorage();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Patient created successfully')),
          );
        }
      } else {
        print('API returned error status: ${response.statusCode}');
        // Still try to add to local list as fallback
        _addPatientLocally(name);
        // Don't call _loadPatients() here as it might overwrite our new patient
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Patient added locally (API error)')),
          );
        }
      }
    } catch (e) {
      print('API failed to create patient: $e');
      // Add patient locally as fallback
      _addPatientLocally(name);
      // Don't call _loadPatients() here as it might overwrite our new patient
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Patient added locally (API unavailable)'),
          ),
        );
      }
    } finally {
      setState(() {
        _loading = false;
      });
    }
  }

  void _addPatientLocally(String name) {
    // Add patient to local list as fallback
    final newPatient = {
      'id': 'local_${DateTime.now().millisecondsSinceEpoch}',
      'name': name,
    };
    setState(() {
      _patients.add(newPatient);
    });
    print('Patient added locally: $name');

    // Save to persistent storage
    _savePatientsToStorage();
  }

  Future<void> _savePatientsToStorage() async {
    try {
      // Save patients to Hive for persistence
      final box = await Hive.openBox<List>('patients_box');
      await box.put('patients_list', _patients);
      print('Patients saved to storage: ${_patients.length} patients');
    } catch (e) {
      print('Failed to save patients to storage: $e');
    }
  }

  Future<void> _loadPatientsFromStorage() async {
    try {
      // Load patients from Hive storage
      final box = await Hive.openBox<List>('patients_box');
      final savedPatients = box.get('patients_list');
      if (savedPatients != null) {
        setState(() {
          _patients = List<Map<String, dynamic>>.from(
            savedPatients.map((item) => Map<String, dynamic>.from(item as Map)),
          );
        });
        print('Patients loaded from storage: ${_patients.length} patients');
      }
    } catch (e) {
      print('Failed to load patients from storage: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MediNote - Patients'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const RecordingHistoryPage(),
                ),
              );
            },
          ),
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          color: Color(0xFFDC143C), // Full red background
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // User info
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Logged in as: ${Config.instance.userEmailOrNull ?? 'N/A'}',
                    ),
                    if (_userId != null) Text('User ID: $_userId (cached)'),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Refresh button
              ElevatedButton(
                onPressed: _loading ? null : _loadPatients,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.blue,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Refresh Patients'),
              ),
              const SizedBox(height: 16),

              if (_loading) const LinearProgressIndicator(),
              if (_error != null)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              const SizedBox(height: 8),

              // Patients list
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _patients.length,
                    separatorBuilder: (_, __) => const Divider(),
                    itemBuilder: (ctx, i) {
                      final p = _patients[i] as Map<String, dynamic>;
                      return ListTile(
                        title: Text(
                          p['name']?.toString() ?? 'Unknown',
                          style: const TextStyle(color: Colors.black),
                        ),
                        subtitle: Text(
                          p['id']?.toString() ?? '',
                          style: const TextStyle(color: Colors.black54),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.info_outline),
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => PatientDetailsPage(
                                      patientId: p['id']?.toString() ?? '',
                                      patientName: p['name']?.toString() ?? '',
                                    ),
                                  ),
                                );
                              },
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => SessionPage(
                                patientId: p['id']?.toString() ?? '',
                                patientName: p['name']?.toString() ?? '',
                                userId: _userId ?? '',
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: (_loading) ? null : _createPatient,
        backgroundColor: Colors.blue,
        child: const Icon(Icons.person_add, color: Colors.white),
      ),
    );
  }
}
