// lib/screens/chat_screen.dart
import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../api/auth_service.dart';

class ChatScreen extends StatefulWidget {
  final String sessionId;
  final String modelType;

  ChatScreen({required this.sessionId, required this.modelType});

  @override
  _ChatScreenState createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  WebSocketChannel? channel;
  final List<_ChatMessage> messages = [];
  final TextEditingController _controller = TextEditingController();
  StreamSubscription? _sub;
  bool connected = false;
  String? lastError;

  @override
  void initState() {
    super.initState();
    _connectSocket();
  }

  Uri _buildWsUri(String sessionId) {
    final base = Uri.parse(AuthService.baseUrl);
    final scheme = base.scheme == 'https' ? 'wss' : 'ws';
    final host = base.host;
    final port = base.hasPort ? base.port : (base.scheme == 'https' ? 443 : 80);
    return Uri(scheme: scheme, host: host, port: port, path: '/api/v1/chat/ws/$sessionId');
  }

  void _connectSocket() {
    try {
      final wsUri = _buildWsUri(widget.sessionId).toString();
      channel = WebSocketChannel.connect(Uri.parse(wsUri));

      _sub = channel!.stream.listen((event) {
        try {
          final data = (event is String) ? jsonDecode(event) : event;

          if (data is Map && data['type'] == 'chat_message') {
            final msgData = data['message'];

            if (msgData is Map) {
              // Proper structured message
              setState(() {
                messages.add(
                  _ChatMessage(
                    msgData['role']?.toString() ?? 'assistant',
                    msgData['content']?.toString() ?? '',
                  ),
                );
              });
            } else if (msgData is String) {
              // Fallback: role from outer key or default
              setState(() {
                messages.add(
                  _ChatMessage(
                    data['role']?.toString() ?? 'assistant',
                    msgData,
                  ),
                );
              });
            } else {
              // Unknown format
              setState(() {
                messages.add(
                  _ChatMessage(
                    'assistant',
                    msgData?.toString() ?? '',
                  ),
                );
              });
            }
          } else if (data is String) {
            setState(() {
              messages.add(_ChatMessage('assistant', data));
            });
          } else {
            setState(() {
              messages.add(_ChatMessage('assistant', jsonEncode(data)));
            });
          }
        } catch (e) {
          setState(() {
            messages.add(_ChatMessage('system', 'Parse error: $e'));
          });
        }
      }, onDone: () {
        setState(() {
          connected = false;
          lastError = 'Connection closed';
        });
      }, onError: (err) {
        setState(() {
          lastError = err.toString();
          connected = false;
        });
      });

      setState(() => connected = true);
    } catch (e) {
      setState(() {
        lastError = 'Socket connect error: $e';
        connected = false;
      });
    }
  }

  void _sendMessage(String text) {
    if (channel == null) {
      _showLocal('Not connected');
      return;
    }
    final payload = {
      'type': 'chat_message',
      'message': {
        'role': 'user',
        'content': text,
        'model_type': widget.modelType,
      }
    };
    channel!.sink.add(jsonEncode(payload));
    setState(() {
      messages.add(_ChatMessage('user', text));
      _controller.clear();
    });
  }

  void _showLocal(String t) {
    setState(() {
      messages.add(_ChatMessage('system', t));
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    channel?.sink.close();
    super.dispose();
  }

  Widget _buildBubble(_ChatMessage m) {
    final isUser = m.role == 'user';
    final bg = isUser ? Colors.cyanAccent : Colors.white10;
    final align = isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start;
    final textColor = isUser ? Colors.black : Colors.white70;
    return Column(
      crossAxisAlignment: align,
      children: [
        Container(
          margin: EdgeInsets.symmetric(vertical: 6),
          padding: EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(m.text, style: TextStyle(color: textColor)),
        )
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Chat Session'),
        backgroundColor: Colors.black,
        actions: [
          connected
              ? Icon(Icons.cloud_done, color: Colors.greenAccent)
              : Icon(Icons.cloud_off, color: Colors.redAccent),
          SizedBox(width: 10),
        ],
      ),
      backgroundColor: Colors.black,
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.all(12),
              itemCount: messages.length,
              itemBuilder: (context, i) => _buildBubble(messages[i]),
            ),
          ),
          if (lastError != null)
            Container(
              padding: EdgeInsets.all(8),
              color: Colors.red.shade900,
              child: Text('Socket error: $lastError',
                  style: TextStyle(color: Colors.white)),
            ),
          SafeArea(
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: TextField(
                      controller: _controller,
                      style: TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: 'Ask a question...',
                        hintStyle: TextStyle(color: Colors.white54),
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.03),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none),
                      ),
                      onSubmitted: (v) {
                        if (v.trim().isNotEmpty) _sendMessage(v.trim());
                      },
                    ),
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.send, color: Colors.cyanAccent),
                  onPressed: () {
                    final t = _controller.text.trim();
                    if (t.isNotEmpty) _sendMessage(t);
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ChatMessage {
  final String role;
  final String text;
  _ChatMessage(this.role, this.text);
}
