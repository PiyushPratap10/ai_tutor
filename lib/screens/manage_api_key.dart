import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import '../provider/api_key_provider.dart';
import '../provider/user_provider.dart';

class ManageApiKeysScreen extends StatefulWidget {
  @override
  State<ManageApiKeysScreen> createState() => _ManageApiKeysScreenState();
}

class _ManageApiKeysScreenState extends State<ManageApiKeysScreen>
    with SingleTickerProviderStateMixin {
  final ValueNotifier<Set<String>> _visibleKeys = ValueNotifier({});
  late AnimationController _controller;
  late List<Particle> _particles;
  String? _deletingModelType;
  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: Colors.black87,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _particles = List.generate(35, (_) => Particle());
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    )..repeat();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final userProv = Provider.of<UserProvider>(context, listen: false);
      final apiProv = Provider.of<ApiKeyProvider>(context, listen: false);
      if (userProv.isLoggedIn) {
        apiProv.loadKey('gemini');
        apiProv.loadKey('mistral');
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _showKeyDialog({String? modelType, String? existingKey}) {
    final _formKey = GlobalKey<FormState>();
    String type = modelType ?? '';
    String key = existingKey ?? '';

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.6),
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A1A),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          modelType == null ? 'Add API Key' : 'Edit API Key',
          style: const TextStyle(color: Colors.cyanAccent),
        ),
        content: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (modelType == null)
                TextFormField(
                  style: const TextStyle(color: Colors.white),
                  decoration: _inputDecoration('Model Type'),
                  onChanged: (v) => type = v.trim(),
                  validator: (v) => v!.isEmpty ? 'Required' : null,
                ),
              TextFormField(
                style: const TextStyle(color: Colors.white),
                decoration: _inputDecoration('API Key'),
                initialValue: existingKey,
                onChanged: (v) => key = v.trim(),
                validator: (v) => v!.isEmpty ? 'Required' : null,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            child: const Text('Cancel', style: TextStyle(color: Colors.redAccent)),
            onPressed: () => Navigator.pop(context),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.cyanAccent,
              foregroundColor: Colors.black,
            ),
            onPressed: () async {
              if (_formKey.currentState!.validate()) {
                final provider = Provider.of<ApiKeyProvider>(context, listen: false);
                try {
                  if (modelType == null) {
                    await provider.registerKey(type, key);
                    _showSnack('Key added');
                  } else {
                    await provider.updateKey(type, key);
                    _showSnack('Key updated');
                  }
                  Navigator.pop(context);
                } catch (e) {
                  _showSnack('Error: $e');
                }
              }
            },
            child: Text(modelType == null ? 'Add' : 'Update'),
          ),
        ],
      ),
    );
  }

  static InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: Colors.white70),
      enabledBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.cyanAccent),
      ),
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: Colors.cyanAccent, width: 2),
      ),
    );
  }

  Widget _buildApiCard(String modelType, String keyValue) {
    bool isVisible = _visibleKeys.value.contains(modelType);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1E1E1E), Color(0xFF2A2A2A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.cyanAccent.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          const Icon(Icons.vpn_key, color: Colors.cyanAccent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(modelType,
                    style: const TextStyle(
                        color: Colors.cyanAccent, fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text(
                  isVisible ? keyValue : '••••••••••••••••••••',
                  style: const TextStyle(color: Colors.white70),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: Icon(
              isVisible ? Icons.visibility_off : Icons.visibility,
              color: Colors.white70,
            ),
            onPressed: () {
              setState(() {
                if (isVisible) {
                  _visibleKeys.value.remove(modelType);
                } else {
                  _visibleKeys.value.add(modelType);
                }
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.copy, color: Colors.greenAccent),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: keyValue));
              _showSnack('Copied to clipboard');
            },
          ),
          IconButton(
            icon: const Icon(Icons.edit, color: Colors.blueAccent),
            onPressed: () =>
                _showKeyDialog(modelType: modelType, existingKey: keyValue),
          ),
          IconButton(
  icon: _deletingModelType == modelType
      ? const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(
            color: Colors.redAccent,
            strokeWidth: 2,
          ),
        )
      : const Icon(Icons.delete, color: Colors.redAccent),
  onPressed: _deletingModelType == modelType
      ? null // disable button while deleting
      : () async {
          bool confirmDelete = await showDialog(
            context: context,
            builder: (_) => AlertDialog(
              title: const Text("Delete API Key"),
              content: const Text("Are you sure you want to delete this API key?"),
              actions: [
                TextButton(
                  child: const Text("Cancel"),
                  onPressed: () => Navigator.pop(context, false),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
                  child: const Text("Delete"),
                  onPressed: () => Navigator.pop(context, true),
                ),
              ],
            ),
          );

          if (confirmDelete == true) {
            setState(() {
              _deletingModelType = modelType; // start loading
            });

            try {
              final apiProv = Provider.of<ApiKeyProvider>(context, listen: false);

              // Optimistic UI update
              apiProv.removeKeyLocally(modelType);

              // Backend call
              await apiProv.deleteKey(modelType);

              _showSnack('Key deleted');
            } catch (e) {
              _showSnack('Error deleting key: $e');
            } finally {
              setState(() {
                _deletingModelType = null; // stop loading
              });
            }
          }
        },
)
        ],
      ),
    );
  }

  Widget _buildInfoBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline, color: Colors.cyanAccent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              "API keys are required to connect to AI models. Keep them secure and never share them.",
              style: const TextStyle(color: Colors.white70),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final apiKeyProvider = Provider.of<ApiKeyProvider>(context);
    final keys = apiKeyProvider.keys;

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Manage API Keys', style: TextStyle(color: Colors.white)),
        backgroundColor: Colors.black,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white70),
            onPressed: () async {
              final apiProv = Provider.of<ApiKeyProvider>(context, listen: false);
              final userProv = Provider.of<UserProvider>(context, listen: false);
              if (!userProv.isLoggedIn) {
                _showSnack('Please sign in to load keys');
                return;
              }
              await apiProv.loadKey('gemini');
              await apiProv.loadKey('mistral');
              _showSnack('Keys refreshed');
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.cyanAccent,
        onPressed: () => _showKeyDialog(),
        child: const Icon(Icons.add, color: Colors.black),
      ),
      body: Stack(
        children: [
          // Particle background
          AnimatedBuilder(
            animation: _controller,
            builder: (_, __) {
              return CustomPaint(
                size: Size.infinite,
                painter: ParticlePainter(_particles, _controller.value),
              );
            },
          ),
          Column(
            children: [
              _buildInfoBanner(),
              Expanded(
                child: keys.isEmpty
                    ? const Center(
                        child: Text("No API Keys yet",
                            style: TextStyle(color: Colors.white54)),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: keys.length,
                        itemBuilder: (context, i) {
                          final entry = keys.entries.elementAt(i);
                          return _buildApiCard(entry.key, entry.value);
                        },
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------ Particle System ------------------
class Particle {
  double x = Random().nextDouble();
  double y = Random().nextDouble();
  double dx = (Random().nextDouble() - 0.5) * 0.001;
  double dy = (Random().nextDouble() - 0.5) * 0.001;
  double radius = Random().nextDouble() * 2 + 1;

  void update() {
    x += dx;
    y += dy;
    if (x < 0 || x > 1) dx = -dx;
    if (y < 0 || y > 1) dy = -dy;
  }
}

class ParticlePainter extends CustomPainter {
  final List<Particle> particles;
  final double progress;
  ParticlePainter(this.particles, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.cyanAccent.withOpacity(0.4);
    for (var p in particles) {
      p.update();
      canvas.drawCircle(
        Offset(p.x * size.width, p.y * size.height),
        p.radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant ParticlePainter oldDelegate) => true;
}
