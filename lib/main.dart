import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:ai_tutor_frontend/provider/api_key_provider.dart';
import 'package:ai_tutor_frontend/screens/create_session_flow.dart';
import 'package:ai_tutor_frontend/screens/manage_api_key.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';
import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:provider/provider.dart';
import 'package:ai_tutor_frontend/provider/user_provider.dart';

import 'screens/chat_screen.dart'; // adjust path if needed


// ----------------------------
// CONFIG
// ----------------------------
const String API_BASE = 'https://your-backend.example.com'; // replace

void main() {
  runApp(
    
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => UserProvider()..loadUserFromToken(),
        ),
        ChangeNotifierProvider(create: (_) => ApiKeyProvider()),
      ],
      child: AITutorApp(),
    ),
  );
}

class AITutorApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      routes:{
  '/': (_) => LandingPage(),
  '/create-session': (_) => CreateSessionScreen(),
  '/chat': (ctx) {
    final args = ModalRoute.of(ctx)!.settings.arguments as Map<String, dynamic>?;
    return ChatScreen(
      sessionId: args?['session_id'] ?? '',
      modelType: args?['model_type'] ?? 'gemini',
    );
  },
  '/apikeys': (_) => ManageApiKeysScreen(),
},
      title: 'AI Tutor',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF070912),
        textTheme: GoogleFonts.exo2TextTheme(ThemeData.dark().textTheme),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF00F6FF),
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
    );
  }
}

// ----------------------------
// Landing Page
// ----------------------------
class LandingPage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedBackground(),
          SafeArea(
            child: SingleChildScrollView(
              // 👈 Added here
              padding: const EdgeInsets.symmetric(
                horizontal: 28.0,
                vertical: 20,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TopBar(),
                  const SizedBox(height: 20),
                  HeroSection(), // no Expanded anymore
                  const SizedBox(height: 30),
                  FeaturesRow(),
                  const SizedBox(height: 20),
                  Footer(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------
// TopBar
// ----------------------------
class TopBar extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);

    return Row(
      children: [
        // Logo
        Row(
          children: [
            NeonOrb(),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'AI Tutor',
                  style: TextStyle(
                    fontSize: 20,
                    color: Color(0xFF00F6FF),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Futuristic learning assistant',
                  style: TextStyle(fontSize: 11, color: Colors.white54),
                ),
              ],
            ),
          ],
        ),
        Spacer(),
        if (userProvider.isLoading)
          CircularProgressIndicator()
        else if (!userProvider.isLoggedIn) ...[
          TextButton(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => AuthDialog(isLogin: true),
            ),
            child: Text('Sign In', style: TextStyle(color: Colors.white)),
          ),
          const SizedBox(width: 8),
          ElevatedButton(
            onPressed: () => showDialog(
              context: context,
              builder: (_) => AuthDialog(isLogin: false),
            ),
            child: Text('Sign Up'),
          ),
        ] else ...[
          PopupMenuButton(
            offset: Offset(0, 40),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            onSelected: (value) async {
              if (value == 'logout') {
                // perform logout, then clear the key provider
                await Provider.of<UserProvider>(
                  context,
                  listen: false,
                ).logout();
                Provider.of<ApiKeyProvider>(context, listen: false).clearKeys();
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'profile', child: Text("Profile")),
              PopupMenuItem(value: 'logout', child: Text("Logout")),
            ],
            child: CircleAvatar(
              backgroundColor: Color(0xFF00F6FF),
              child: Text(
                userProvider.user!.username.isNotEmpty
                    ? userProvider.user!.username[0].toUpperCase()
                    : '?',
                style: TextStyle(color: Colors.black),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class AuthDialog extends StatefulWidget {
  final bool isLogin;
  AuthDialog({required this.isLogin});

  @override
  _AuthDialogState createState() => _AuthDialogState();
}

class _AuthDialogState extends State<AuthDialog> {
  final _formKey = GlobalKey<FormState>();
  String email = '';
  String password = '';
  String username = '';
  String firstName = '';
  String lastName = '';

  @override
  Widget build(BuildContext context) {
    final userProvider = Provider.of<UserProvider>(context);

    return Dialog(
      insetPadding: EdgeInsets.all(20),
      backgroundColor: Colors.black.withOpacity(0.8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: EdgeInsets.all(20),
        width: 350,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.isLogin ? 'Sign In' : 'Sign Up',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 16),
              if (!widget.isLogin) ...[
                TextFormField(
                  decoration: InputDecoration(labelText: 'Username'),
                  onChanged: (v) => username = v,
                  validator: (v) => v!.isEmpty ? 'Username required' : null,
                ),
                TextFormField(
                  decoration: InputDecoration(labelText: 'First Name'),
                  onChanged: (v) => firstName = v,
                ),
                TextFormField(
                  decoration: InputDecoration(labelText: 'Last Name'),
                  onChanged: (v) => lastName = v,
                ),
              ],
              TextFormField(
                decoration: InputDecoration(labelText: 'Email'),
                onChanged: (v) => email = v,
                validator: (v) => v!.isEmpty ? 'Email required' : null,
              ),
              TextFormField(
                decoration: InputDecoration(labelText: 'Password'),
                obscureText: true,
                onChanged: (v) => password = v,
                validator: (v) => v!.isEmpty ? 'Password required' : null,
              ),
              SizedBox(height: 16),
              ElevatedButton(
                onPressed: userProvider.isLoading
                    ? null
                    : () async {
                        if (_formKey.currentState!.validate()) {
                          try {
                            if (widget.isLogin) {
                              await userProvider.login(email, password);
                            } else {
                              await userProvider.signup(
                                username: username,
                                firstName: firstName,
                                lastName: lastName,
                                email: email,
                                password: password,
                              );
                            }
                            Navigator.pop(context);
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(e.toString())),
                            );
                          }
                        }
                      },
                child: userProvider.isLoading
                    ? CircularProgressIndicator(color: Colors.black)
                    : Text(widget.isLogin ? 'Sign In' : 'Sign Up'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ----------------------------
// Neon Orb Logo (animated)
// ----------------------------
class NeonOrb extends StatefulWidget {
  @override
  _NeonOrbState createState() => _NeonOrbState();
}

class _NeonOrbState extends State<NeonOrb> with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  @override
  void initState() {
    _ctrl = AnimationController(vsync: this, duration: Duration(seconds: 4))
      ..repeat();
    super.initState();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (_, __) {
        double t = _ctrl.value;
        return Container(
          width: 56,
          height: 56,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                Color(0xFF00F6FF).withOpacity(0.9),
                Color(0xFF9D4EDD).withOpacity(0.2),
              ],
              stops: [0.0, 1.0],
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0xFF00F6FF).withOpacity(0.15),
                blurRadius: 18 * (0.5 + 0.5 * math.sin(2 * math.pi * t)),
              ),
            ],
          ),
          child: Center(
            child: Icon(Icons.psychology, color: Colors.white, size: 26),
          ),
        );
      },
    );
  }
}

// ----------------------------
// Animated Background - subtle floating lines + particles
// ----------------------------
class AnimatedBackground extends StatefulWidget {
  @override
  _AnimatedBackgroundState createState() => _AnimatedBackgroundState();
}

class _AnimatedBackgroundState extends State<AnimatedBackground>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  @override
  void initState() {
    _controller = AnimationController(
      vsync: this,
      duration: Duration(seconds: 12),
    )..repeat();
    super.initState();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _BackgroundPainter(_controller),
      child: Container(),
    );
  }
}

class _BackgroundPainter extends CustomPainter {
  final Animation<double> animation;
  _BackgroundPainter(this.animation) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    final Paint p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    // draw diagonal grid lines with subtle glow
    p.shader = null;
    for (double i = -size.height; i < size.width; i += 40) {
      p.color = Colors.white.withOpacity(
        0.02 + 0.02 * math.sin((i / 100) + animation.value * 2 * math.pi),
      );
      canvas.drawLine(Offset(i, 0), Offset(i + size.height, size.height), p);
    }
    // draw some moving dots
    final dotPaint = Paint();
    for (int i = 0; i < 30; i++) {
      double x =
          (size.width * ((i * 37) % 100) / 100 + animation.value * (i * 13)) %
          size.width;
      double y =
          (size.height * ((i * 17) % 100) / 100 + animation.value * (i * 7)) %
          size.height;
      dotPaint.color = Color.lerp(
        Colors.cyan,
        Colors.purple,
        (i % 10) / 10,
      )!.withOpacity(0.06);
      canvas.drawCircle(Offset(x, y), 3, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BackgroundPainter oldDelegate) => true;
}

// ----------------------------
// Hero Section
// ----------------------------
class HeroSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.of(context).size.width > 900;
    return isWide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: HeroLeft()),
              SizedBox(width: 30),
              Expanded(child: HeroRight()),
            ],
          )
        : Column(children: [HeroLeft(), SizedBox(height: 20), HeroRight()]);
  }
}

class HeroLeft extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GlassCard(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Learn Smarter. Learn Faster.',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 12),
                Text(
                  'AI Tutor combines the power of Gemini and Mistral with your course materials — ask questions, upload notes, and get structured answers.',
                  style: TextStyle(color: Colors.white70),
                ),
                SizedBox(height: 18),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  alignment: WrapAlignment.start,
                  children: [
                    ElevatedButton(
  onPressed: () => Navigator.pushNamed(context, '/create-session'),
  child: Text('Start a Session'),
),
                    OutlinedButton(
                      onPressed: () => Navigator.pushNamed(context, '/apikeys'),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.white12),
                      ),
                      child: Text(
                        'Manage API Keys',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: 18),
        // Small features strip (responsive)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FeatureChip(label: 'PDF Uploads'),
            FeatureChip(label: 'WebSocket Chat'),
            FeatureChip(label: 'Persistent Sessions'),
          ],
        ),
      ],
    );
  }
}

class HeroRight extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        // Big glass card that can contain Lottie animation + quick form
        GlassCard(
          child: Padding(
            padding: const EdgeInsets.all(18.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Lottie animation for AI avatar (replace with your asset)
                Container(
                  height: 220,
                  child: Center(
                    child: kIsWeb
                        ? Lottie.network(
                            'https://assets9.lottiefiles.com/packages/lf20_jcikwtux.json',
                            fit: BoxFit.contain,
                          )
                        : Lottie.asset(
                            'assets/ai_avatar.json',
                            fit: BoxFit.contain,
                          ),
                  ),
                ),
                SizedBox(height: 12),
                Text(
                  'Get personalized lessons — upload a PDF and ask anything.',
                  style: TextStyle(color: Colors.white70),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 12),
                // small quick form to create a session
                CreateSessionInline(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class CreateSessionInline extends StatefulWidget {
  @override
  _CreateSessionInlineState createState() => _CreateSessionInlineState();
}

class _CreateSessionInlineState extends State<CreateSessionInline> {
  String selectedModel = 'gemini';
  bool loading = false;

  Future<void> createSession() async {
    setState(() => loading = true);
    try {
      final res = await http.post(
        Uri.parse('$API_BASE/sessions/$selectedModel'),
      );
      if (res.statusCode == 200 || res.statusCode == 201) {
        String sid = res.body;
        Navigator.pushNamed(context, '/chat', arguments: {'session_id': sid});
      } else {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            title: Text('Error'),
            content: Text('Failed to create session'),
          ),
        );
      }
    } catch (e) {
      showDialog(
        context: context,
        builder: (_) =>
            AlertDialog(title: Text('Network'), content: Text(e.toString())),
      );
    } finally {
      setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        bool isSmall = constraints.maxWidth < 400;
        return isSmall
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DropdownButton<String>(
                    value: selectedModel,
                    dropdownColor: Color(0xFF0B0F1A),
                    items: [
                      DropdownMenuItem(child: Text('Gemini'), value: 'gemini'),
                      DropdownMenuItem(
                        child: Text('Mistral'),
                        value: 'mistral',
                      ),
                    ],
                    onChanged: (v) => setState(() => selectedModel = v!),
                  ),
                  SizedBox(height: 8),
                  ElevatedButton(
                    onPressed: loading ? null : createSession,
                    child: loading
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text('Create'),
                  ),
                ],
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Flexible(
                    child: DropdownButton<String>(
                      value: selectedModel,
                      dropdownColor: Color(0xFF0B0F1A),
                      items: [
                        DropdownMenuItem(
                          child: Text('Gemini'),
                          value: 'gemini',
                        ),
                        DropdownMenuItem(
                          child: Text('Mistral'),
                          value: 'mistral',
                        ),
                      ],
                      onChanged: (v) => setState(() => selectedModel = v!),
                    ),
                  ),
                  SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: loading ? null : createSession,
                    child: loading
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text('Create'),
                  ),
                ],
              );
      },
    );
  }
}

// ----------------------------
// GlassCard widget (glassmorphism)
// ----------------------------
class GlassCard extends StatelessWidget {
  final Widget child;
  final double radius;
  GlassCard({required this.child, this.radius = 18});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10.0, sigmaY: 10.0),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.03),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withOpacity(0.06)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.4),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

// ----------------------------
// Small UI bits
// ----------------------------
class FeatureChip extends StatelessWidget {
  final String label;
  FeatureChip({required this.label});
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: Colors.white.withOpacity(0.03),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_outline, size: 16, color: Colors.white70),
          SizedBox(width: 8),
          Text(label, style: TextStyle(color: Colors.white70)),
        ],
      ),
    );
  }
}

class Footer extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Divider(color: Colors.white10),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '© 2025 AI Tutor. All rights reserved.',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
              Row(
                children: [
                  TextButton(
                    onPressed: () {},
                    child: Text(
                      'Docs',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                  TextButton(
                    onPressed: () {},
                    child: Text(
                      'Privacy',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class PlaceholderPage extends StatelessWidget {
  final String title;
  const PlaceholderPage({Key? key, required this.title}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Text(
          '$title - To be implemented',
          style: TextStyle(fontSize: 20),
        ),
      ),
    );
  }
}

// ----------------------------
// Features Row (responsive)
// ----------------------------
class FeaturesRow extends StatelessWidget {
  final List<Map<String, dynamic>> items = [
    {
      'title': 'Realtime Chat',
      'desc': 'WebSocket-based interactive tutoring',
      'icon': Icons.forum,
    },
    {
      'title': 'Upload PDFs',
      'desc': 'Extract notes and ask questions',
      'icon': Icons.picture_as_pdf,
    },
    {
      'title': 'API Keys',
      'desc': 'Manage model API keys (Gemini/Mistral)',
      'icon': Icons.vpn_key,
    },
  ];

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final cross = width > 1000
        ? 3
        : width > 700
        ? 2
        : 1;
    return Wrap(
      spacing: 18,
      runSpacing: 12,
      children: items
          .map(
            (it) =>
                SizedBox(width: (width / cross) - 48, child: FeatureTile(it)),
          )
          .toList(),
    );
  }
}

class FeatureTile extends StatelessWidget {
  final Map<String, dynamic> data;
  FeatureTile(this.data);
  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(12),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color(0xFF00F6FF), Color(0xFF9D4EDD)],
                ),
              ),
              child: Icon(data['icon'], color: Colors.black),
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data['title'],
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 6),
                  Text(data['desc'], style: TextStyle(color: Colors.white70)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------
// WebSocket helper (example) - on chat page you will call this
// ----------------------------
class ChatWebSocketClient {
  final WebSocketChannel channel;
  ChatWebSocketClient(String uri)
    : channel = WebSocketChannel.connect(Uri.parse(uri));

  Stream get stream => channel.stream;
  void send(Map<String, dynamic> msg) => channel.sink.add(msg);
  void close() => channel.sink.close();
}


