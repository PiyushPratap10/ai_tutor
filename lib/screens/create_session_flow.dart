// lib/screens/create_session_flow.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import '../api/auth_service.dart';
import '../provider/api_key_provider.dart';
import '../provider/user_provider.dart';

class CreateSessionScreen extends StatefulWidget {
  final String? preselectedModel;
  CreateSessionScreen({this.preselectedModel});

  @override
  _CreateSessionScreenState createState() => _CreateSessionScreenState();
}

class _CreateSessionScreenState extends State<CreateSessionScreen> {
  String selectedModel = 'gemini';
  bool creating = false;
  bool uploading = false;
  String? sessionId;
  String? uploadedFilename;
  String? errorMsg;

  @override
  void initState() {
    super.initState();
    if (widget.preselectedModel != null) selectedModel = widget.preselectedModel!;
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _createSession() async {
    final userProv = Provider.of<UserProvider>(context, listen: false);
    if (!userProv.isLoggedIn) {
      _showSnack('Please sign in first');
      return;
    }

    final apiProv = Provider.of<ApiKeyProvider>(context, listen: false);
    final key = apiProv.getKey(selectedModel);
    if (key == null) {
      final choice = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text('No API Key'),
          content: Text('No API key registered for "$selectedModel". Create session anyway? (AI responses will fail without a key)'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Cancel')),
            ElevatedButton(onPressed: () => Navigator.pop(context, true), child: Text('Proceed')),
          ],
        ),
      );
      if (choice != true) return;
    }

    setState(() {
      creating = true;
      errorMsg = null;
    });

    try {
      final token = await AuthService.getAccessToken();
      if (token == null) throw Exception('Not authenticated');

      final uri = Uri.parse('${AuthService.baseUrl}/api/v1/chat/sessions/$selectedModel');
      final res = await http.post(uri, headers: {'Authorization': 'Bearer $token'});

      if (res.statusCode == 200 || res.statusCode == 201) {
  String sid;
  try {
    final decoded = jsonDecode(res.body);
    // If backend returns JSON string: sid = decoded
    // If backend returns object: sid = decoded['session_id']
    if (decoded is String) {
      sid = decoded;
    } else if (decoded is Map && decoded.containsKey('session_id')) {
      sid = decoded['session_id'];
    } else {
      throw Exception('Unexpected session response format: ${res.body}');
    }
  } catch (_) {
    // fallback if it's plain text
    sid = res.body.trim();
  }

  setState(() => sessionId = sid);
        _showSnack('Session created');
      } else {
        throw Exception('Create session failed: ${res.statusCode} ${res.body}');
      }
    } catch (e) {
      setState(() => errorMsg = e.toString());
      _showSnack('Error: $e');
    } finally {
      setState(() => creating = false);
    }
  }

  Future<void> _pickAndUploadFile() async {
    if (sessionId == null) {
      _showSnack('Create a session first');
      return;
    }

    setState(() {
      uploading = true;
      errorMsg = null;
    });

    try {
      final result = await FilePicker.platform.pickFiles(withData: true);
      if (result == null || result.files.isEmpty) {
        setState(() => uploading = false);
        return;
      }

      final file = result.files.first;
      final bytes = file.bytes;
      final filename = file.name;

      if (bytes == null) {
        throw Exception('Could not read file bytes. On mobile add `withData: true` or use file path handling.');
      }

      final token = await AuthService.getAccessToken();
      if (token == null) throw Exception('Not authenticated');

      final uri = Uri.parse('${AuthService.baseUrl}/api/v1/chat/sessions/$sessionId/upload');
      final request = http.MultipartRequest('POST', uri);
      request.headers['Authorization'] = 'Bearer $token';
      request.files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));

      final streamed = await request.send();
      final resp = await http.Response.fromStream(streamed);

      if (resp.statusCode == 201 || resp.statusCode == 200) {
        setState(() {
          uploadedFilename = filename;
        });
        _showSnack('File uploaded');
        // Move to chat after upload
        Navigator.pushNamed(context, '/chat', arguments: {'session_id': sessionId, 'model_type': selectedModel});
      } else {
        throw Exception('Upload failed: ${resp.statusCode} ${resp.body}');
      }
    } catch (e) {
      setState(() => errorMsg = e.toString());
      _showSnack('Upload error: $e');
    } finally {
      setState(() => uploading = false);
    }
  }

  void _proceedToChat() {
    if (sessionId == null) return;
    Navigator.pushNamed(context, '/chat', arguments: {'session_id': sessionId, 'model_type': selectedModel});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Create Session'),
        backgroundColor: Colors.black,
      ),
      backgroundColor: Colors.black,
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // model select
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: selectedModel,
                    dropdownColor: Color(0xFF0B0F1A),
                    decoration: InputDecoration(labelText: 'Model', labelStyle: TextStyle(color: Colors.white70)),
                    items: [
                      DropdownMenuItem(child: Text('Gemini'), value: 'gemini'),
                      DropdownMenuItem(child: Text('Mistral'), value: 'mistral'),
                    ],
                    onChanged: (v) => setState(() => selectedModel = v!),
                  ),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: creating ? null : _createSession,
                  child: creating
                      ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text('Create'),
                )
              ],
            ),
            const SizedBox(height: 16),

            if (sessionId != null) ...[
              Card(
                color: Color(0xFF111216),
                child: ListTile(
                  title: Text('Session ID', style: TextStyle(color: Colors.cyanAccent)),
                  subtitle: Text(sessionId!, style: TextStyle(color: Colors.white70)),
                  trailing: ElevatedButton(
                    onPressed: _proceedToChat,
                    child: Text('Proceed to Chat'),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text('Upload course file (optional) — this will be used as the session context.', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 8),
              Row(
                children: [
                  ElevatedButton.icon(
                    onPressed: uploading ? null : _pickAndUploadFile,
                    icon: uploading ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : Icon(Icons.upload_file),
                    label: Text(uploading ? 'Uploading...' : 'Upload File'),
                  ),
                  const SizedBox(width: 12),
                  TextButton(
                    onPressed: _proceedToChat,
                    child: Text('Skip Upload & Chat'),
                  ),
                ],
              ),
              if (uploadedFilename != null) Text('Uploaded: $uploadedFilename', style: TextStyle(color: Colors.greenAccent)),
            ],

            if (errorMsg != null) ...[
              const SizedBox(height: 12),
              Text('Error: $errorMsg', style: TextStyle(color: Colors.redAccent)),
            ],
          ],
        ),
      ),
    );
  }
}
