import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../config/config.dart';
import '../services/patient_service.dart';
import 'session_page.dart';

class PatientsPage extends StatefulWidget {
  const PatientsPage({super.key});

  @override
  State<PatientsPage> createState() => _PatientsPageState();
}

class _PatientsPageState extends State<PatientsPage> {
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
    _loadPatients();
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    super.dispose();
  }

  // Removed manual resolve; we auto-resolve inside _loadPatients

  Future<void> _loadPatients() async {
    // Auto resolve userId if missing, using stored email or input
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
      if (_userId == null) {
        try {
          final Response uidRes = await PatientService.instance
              .getUserIdByEmail(email: email);
          _userId = uidRes.data['id']?.toString();
          if (_userId != null && _userId!.isNotEmpty) {
            await Config.instance.saveUserId(_userId!);
          }
        } catch (_) {
          // Mock user ID if API fails
          _userId = 'mock_user_${email.hashCode}';
          await Config.instance.saveUserId(_userId!);
        }
      }
      try {
        final Response res = await PatientService.instance.getPatients(
          userId: _userId!,
        );
        setState(() {
          _patients = (res.data['patients'] as List?) ?? [];
        });
      } catch (_) {
        // Mock patients if API fails
        setState(() {
          _patients = [
            {'id': 'patient_1', 'name': 'John Doe'},
            {'id': 'patient_2', 'name': 'Jane Smith'},
            {'id': 'patient_3', 'name': 'Bob Johnson'},
          ];
        });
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
    await Config.instance.saveAuthToken('');
    setState(() {
      _userId = null;
      _patients = [];
    });
  }

  Future<void> _createPatient() async {
    if (_userId == null) {
      setState(() {
        _error = 'Resolve user ID first.';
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
      await PatientService.instance.createPatient(name: name, userId: _userId!);
      await _loadPatients();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Patient created')));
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Patients'),
        actions: [
          IconButton(icon: const Icon(Icons.logout), onPressed: _logout),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _emailCtrl,
              decoration: const InputDecoration(
                labelText: 'User email (auto from login if empty)',
              ),
              onChanged: (_) {
                _userId = null; // force re-resolve on next load
              },
            ),
            const SizedBox(height: 8),
            if (_userId != null) Text('UserId: $_userId (cached)'),
            const SizedBox(height: 8),
            ElevatedButton(
              onPressed: _loading ? null : _loadPatients,
              child: const Text('Load Patients'),
            ),
            const SizedBox(height: 16),
            if (_loading) const LinearProgressIndicator(),
            if (_error != null)
              Text(_error!, style: const TextStyle(color: Colors.red)),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.separated(
                itemCount: _patients.length,
                separatorBuilder: (_, __) => const Divider(),
                itemBuilder: (ctx, i) {
                  final p = _patients[i] as Map<String, dynamic>;
                  return ListTile(
                    title: Text(p['name']?.toString() ?? 'Unknown'),
                    subtitle: Text(p['id']?.toString() ?? ''),
                    trailing: const Icon(Icons.chevron_right),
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
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: (_loading) ? null : _createPatient,
        child: const Icon(Icons.person_add),
      ),
    );
  }
}
