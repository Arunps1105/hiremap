import 'dart:convert';
import 'dart:math';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:image_picker/image_picker.dart';

// ─────────────────────────────────────────────────────────────
// CONFIG
// ─────────────────────────────────────────────────────────────

class Config {
  static const String baseUrl = 'http://192.168.1.5:8000';
  static String get apiBase        => '$baseUrl/api';
  static String get registerUrl    => '$apiBase/register/';
  static String get loginUrl       => '$apiBase/login/';
  static String get applicationsUrl=> '$apiBase/applications/';
  static String applicationUrl(int id) => '$apiBase/applications/$id/';
  static String get statsUrl       => '$apiBase/stats/';
  static String get profileUrl     => '$apiBase/profile/';
}

// ─────────────────────────────────────────────────────────────
// THEME — GREEN
// ─────────────────────────────────────────────────────────────

class AppTheme {
  // Primary green colors
  static const Color primary      = Color(0xFF2E7D32); // dark green
  static const Color primaryLight = Color(0xFF43A047); // medium green
  static const Color accent       = Color(0xFF00C853); // bright green
  static const Color background   = Color(0xFFF1F8F1); // light green tint
  static const Color darkBg       = Color(0xFF0D1F0D); // dark green bg
  static const Color darkCard     = Color(0xFF1A2E1A); // dark green card

  static ThemeData light() => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: primary, brightness: Brightness.light),
    scaffoldBackgroundColor: background,
    cardColor: Colors.white,
  );

  static ThemeData dark() => ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: primary, brightness: Brightness.dark),
    scaffoldBackgroundColor: darkBg,
    cardColor: darkCard,
  );
}

// ─────────────────────────────────────────────────────────────
// MODELS
// ─────────────────────────────────────────────────────────────

class Application {
  final int? id;
  final String companyName, role, package, location, status, appliedDate;
  final String? interviewDate, notes;

  Application({
    this.id,
    required this.companyName,
    required this.role,
    required this.package,
    required this.location,
    required this.status,
    required this.appliedDate,
    this.interviewDate,
    this.notes,
  });

  factory Application.fromJson(Map<String, dynamic> j) => Application(
    id: j['id'], companyName: j['company_name'] ?? '', role: j['role'] ?? '',
    package: j['package'] ?? '', location: j['location'] ?? '',
    status: j['status'] ?? 'Applied', appliedDate: j['applied_date'] ?? '',
    interviewDate: j['interview_date'], notes: j['notes'],
  );

  Map<String, dynamic> toJson() => {
    'company_name': companyName, 'role': role, 'package': package,
    'location': location, 'status': status, 'applied_date': appliedDate,
    if (interviewDate != null && interviewDate!.isNotEmpty) 'interview_date': interviewDate,
    'notes': notes ?? '',
  };

  Color get statusColor {
    switch (status) {
      case 'Applied':   return const Color(0xFF1976D2);
      case 'Test':      return const Color(0xFFF57C00);
      case 'Interview': return const Color(0xFF7B1FA2);
      case 'Selected':  return const Color(0xFF2E7D32);
      case 'Rejected':  return const Color(0xFFC62828);
      default:          return Colors.grey;
    }
  }

  IconData get statusIcon {
    switch (status) {
      case 'Applied':   return Icons.send_rounded;
      case 'Test':      return Icons.quiz_rounded;
      case 'Interview': return Icons.people_rounded;
      case 'Selected':  return Icons.check_circle_rounded;
      case 'Rejected':  return Icons.cancel_rounded;
      default:          return Icons.circle;
    }
  }

  Color get companyColor {
    final colors = [
      const Color(0xFF2E7D32), const Color(0xFF1565C0), const Color(0xFF6A1B9A),
      const Color(0xFFE65100), const Color(0xFF00695C), const Color(0xFFC62828),
      const Color(0xFF283593), const Color(0xFF558B2F),
    ];
    int hash = 0;
    for (var c in companyName.codeUnits) { hash = (hash * 31 + c) & 0xFFFFFFFF; }
    return colors[hash % colors.length];
  }
}

// ─────────────────────────────────────────────────────────────
// API SERVICE
// ─────────────────────────────────────────────────────────────

class ApiService {
  static String? _token;

  static Future<void> _loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token');
  }

  static Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    if (_token != null) 'Authorization': 'Token $_token',
  };

  static Future<Map<String, dynamic>> register(String username, String password, String email, String name) async {
    try {
      final res = await http.post(Uri.parse(Config.registerUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password, 'email': email, 'name': name}),
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(res.body);
      if (res.statusCode == 201 && data['token'] != null) {
        _token = data['token'];
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', _token!);
        await prefs.setString('username', data['username']);
        await prefs.setString('name', data['name'] ?? username);
        return {'success': true, 'username': data['username'], 'name': data['name'] ?? username};
      }
      return {'success': false, 'message': data['message'] ?? 'Registration failed'};
    } catch (e) { return {'success': false, 'message': 'Cannot connect to server'}; }
  }

  static Future<Map<String, dynamic>> login(String username, String password) async {
    try {
      final res = await http.post(Uri.parse(Config.loginUrl),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      ).timeout(const Duration(seconds: 10));
      final data = jsonDecode(res.body);
      if (res.statusCode == 200 && data['token'] != null) {
        _token = data['token'];
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('token', _token!);
        await prefs.setString('username', data['username']);
        await prefs.setString('name', data['name'] ?? username);
        return {'success': true, 'username': data['username'], 'name': data['name'] ?? username};
      }
      return {'success': false, 'message': data['message'] ?? 'Invalid credentials'};
    } catch (e) { return {'success': false, 'message': 'Cannot connect to server. Check WiFi.'}; }
  }

  static Future<void> logout() async {
    _token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    await prefs.remove('username');
    await prefs.remove('name');
    await prefs.remove('profile_image');
  }

  static Future<bool> isLoggedIn() async { await _loadToken(); return _token != null; }

  static Future<List<Application>> getApplications({String? status, String? search}) async {
    await _loadToken();
    String url = Config.applicationsUrl;
    final params = <String, String>{};
    if (status != null && status != 'All') params['status'] = status;
    if (search != null && search.isNotEmpty) params['search'] = search;
    if (params.isNotEmpty) url += '?${Uri(queryParameters: params).query}';
    try {
      final res = await http.get(Uri.parse(url), headers: _headers).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) { final List data = jsonDecode(res.body); return data.map((j) => Application.fromJson(j)).toList(); }
      return [];
    } catch (e) { return []; }
  }

  static Future<bool> createApplication(Application app) async {
    await _loadToken();
    try {
      final res = await http.post(Uri.parse(Config.applicationsUrl), headers: _headers, body: jsonEncode(app.toJson())).timeout(const Duration(seconds: 10));
      return res.statusCode == 201;
    } catch (e) { return false; }
  }

  static Future<bool> updateApplication(int id, Application app) async {
    await _loadToken();
    try {
      final res = await http.put(Uri.parse(Config.applicationUrl(id)), headers: _headers, body: jsonEncode(app.toJson())).timeout(const Duration(seconds: 10));
      return res.statusCode == 200;
    } catch (e) { return false; }
  }

  static Future<bool> deleteApplication(int id) async {
    await _loadToken();
    try {
      final res = await http.delete(Uri.parse(Config.applicationUrl(id)), headers: _headers).timeout(const Duration(seconds: 10));
      return res.statusCode == 204;
    } catch (e) { return false; }
  }

  static Future<Map<String, dynamic>> getStats() async {
    await _loadToken();
    try {
      final res = await http.get(Uri.parse(Config.statsUrl), headers: _headers).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return jsonDecode(res.body);
      return {};
    } catch (e) { return {}; }
  }

  static Future<Map<String, dynamic>> getProfile() async {
    await _loadToken();
    try {
      final res = await http.get(Uri.parse(Config.profileUrl), headers: _headers).timeout(const Duration(seconds: 10));
      if (res.statusCode == 200) return jsonDecode(res.body);
      return {};
    } catch (e) { return {}; }
  }
}

// ─────────────────────────────────────────────────────────────
// SESSION & THEME
// ─────────────────────────────────────────────────────────────

class Session { static String? username, name; }

class ThemeNotifier extends ChangeNotifier {
  bool _isDark = false;
  bool get isDark => _isDark;
  void toggle() { _isDark = !_isDark; notifyListeners(); }
}

final themeNotifier = ThemeNotifier();

// ─────────────────────────────────────────────────────────────
// MAIN
// ─────────────────────────────────────────────────────────────

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PlaceTrackApp());
}

class PlaceTrackApp extends StatefulWidget {
  const PlaceTrackApp({super.key});
  @override
  State<PlaceTrackApp> createState() => _PlaceTrackAppState();
}

class _PlaceTrackAppState extends State<PlaceTrackApp> {
  @override
  void initState() { super.initState(); themeNotifier.addListener(() => setState(() {})); }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'HireMap',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeNotifier.isDark ? ThemeMode.dark : ThemeMode.light,
      home: const SplashScreen(),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// SPLASH SCREEN
// ─────────────────────────────────────────────────────────────

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late AnimationController _ctrl, _textCtrl;
  late Animation<double> _scale, _fade, _textFade, _slide;

  @override
  void initState() {
    super.initState();
    _ctrl     = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
    _textCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
    _scale    = Tween<double>(begin: 0.0, end: 1.0).animate(CurvedAnimation(parent: _ctrl, curve: Curves.elasticOut));
    _fade     = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _textFade = CurvedAnimation(parent: _textCtrl, curve: Curves.easeIn);
    _slide    = Tween<double>(begin: 30, end: 0).animate(CurvedAnimation(parent: _textCtrl, curve: Curves.easeOut));
    _ctrl.forward().then((_) => _textCtrl.forward());
    _checkLogin();
  }

  Future<void> _checkLogin() async {
    await Future.delayed(const Duration(seconds: 3));
    final loggedIn = await ApiService.isLoggedIn();
    if (loggedIn) {
      final prefs = await SharedPreferences.getInstance();
      Session.username = prefs.getString('username') ?? 'User';
      Session.name     = prefs.getString('name') ?? Session.username;
    }
    if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => loggedIn ? const MainNav() : const AuthScreen()));
  }

  @override
  void dispose() { _ctrl.dispose(); _textCtrl.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(gradient: LinearGradient(
          colors: [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF43A047), Color(0xFF00C853)],
          begin: Alignment.topLeft, end: Alignment.bottomRight)),
        child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          ScaleTransition(scale: _scale, child: FadeTransition(opacity: _fade,
            child: Container(width: 110, height: 110,
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30),
                boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 25, offset: const Offset(0, 10))]),
              child: const Icon(Icons.work_rounded, color: Color(0xFF2E7D32), size: 65)))),
          const SizedBox(height: 30),
          AnimatedBuilder(animation: _textCtrl, builder: (_, __) => Transform.translate(
            offset: Offset(0, _slide.value),
            child: FadeTransition(opacity: _textFade, child: Column(children: const [
              Text('HireMap', style: TextStyle(fontSize: 38, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 2)),
              SizedBox(height: 8),
              Text('Your Placement Journey', style: TextStyle(fontSize: 15, color: Colors.white70, letterSpacing: 0.5)),
            ])))),
          const SizedBox(height: 60),
          const SizedBox(width: 40, height: 40, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)),
        ])),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// AUTH SCREEN
// ─────────────────────────────────────────────────────────────

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with SingleTickerProviderStateMixin {
  late TabController _tab;
  @override
  void initState() { super.initState(); _tab = TabController(length: 2, vsync: this); }
  @override
  void dispose() { _tab.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(children: [
        Container(
          width: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(colors: [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF43A047)], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.only(bottomLeft: Radius.circular(40), bottomRight: Radius.circular(40))),
          padding: const EdgeInsets.fromLTRB(24, 60, 24, 30),
          child: Column(children: [
            Container(width: 80, height: 80,
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
              child: const Icon(Icons.work_rounded, color: Colors.white, size: 50)),
            const SizedBox(height: 16),
            const Text('HireMap', style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold, color: Colors.white, letterSpacing: 1)),
            const SizedBox(height: 4),
            const Text('Track every step of your placement', style: TextStyle(color: Colors.white70, fontSize: 13)),
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(color: Colors.white.withOpacity(0.15), borderRadius: BorderRadius.circular(30)),
              child: TabBar(
                controller: _tab,
                indicator: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30)),
                labelColor: const Color(0xFF2E7D32), unselectedLabelColor: Colors.white,
                labelStyle: const TextStyle(fontWeight: FontWeight.bold),
                tabs: const [Tab(text: 'Login'), Tab(text: 'Register')])),
          ])),
        Expanded(child: TabBarView(controller: _tab, children: const [LoginTab(), RegisterTab()])),
      ]),
    );
  }
}

// ─── LOGIN TAB ───────────────────────────────────────────────

class LoginTab extends StatefulWidget {
  const LoginTab({super.key});
  @override
  State<LoginTab> createState() => _LoginTabState();
}

class _LoginTabState extends State<LoginTab> {
  final _userCtrl = TextEditingController(), _passCtrl = TextEditingController();
  bool _loading = false, _obscure = true;

  Future<void> _login() async {
    if (_userCtrl.text.isEmpty || _passCtrl.text.isEmpty) { _snack('Fill all fields', Colors.red); return; }
    setState(() => _loading = true);
    final result = await ApiService.login(_userCtrl.text.trim(), _passCtrl.text);
    setState(() => _loading = false);
    if (result['success'] == true) {
      Session.username = result['username']; Session.name = result['name'];
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNav()));
    } else { _snack(result['message'] ?? 'Login failed', Colors.red); }
  }

  void _snack(String msg, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: c, behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(padding: const EdgeInsets.all(28), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 20),
      const Text('Welcome back!', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      Text('Login to continue tracking', style: TextStyle(color: Colors.grey.shade600)),
      const SizedBox(height: 28),
      _lbl('Username'), _txt(_userCtrl, 'Enter username', Icons.person_rounded),
      const SizedBox(height: 16),
      _lbl('Password'),
      TextField(controller: _passCtrl, obscureText: _obscure,
        decoration: _dec('Enter password', Icons.lock_rounded).copyWith(
          suffixIcon: IconButton(icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off, color: Colors.grey), onPressed: () => setState(() => _obscure = !_obscure))),
        onSubmitted: (_) => _login()),
      const SizedBox(height: 28),
      SizedBox(width: double.infinity, child: ElevatedButton(
        onPressed: _loading ? null : _login,
        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2E7D32), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), elevation: 4),
        child: _loading ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Login', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)))),
    ]));
  }

  Widget _lbl(String t) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)));
  Widget _txt(TextEditingController c, String hint, IconData icon) => TextField(controller: c, decoration: _dec(hint, icon), onSubmitted: (_) => _login());
  InputDecoration _dec(String hint, IconData icon) => InputDecoration(hintText: hint, prefixIcon: Icon(icon, color: const Color(0xFF2E7D32)), filled: true, fillColor: Theme.of(context).colorScheme.surface,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.grey.shade300)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF2E7D32), width: 2)));
}

// ─── REGISTER TAB ────────────────────────────────────────────

class RegisterTab extends StatefulWidget {
  const RegisterTab({super.key});
  @override
  State<RegisterTab> createState() => _RegisterTabState();
}

class _RegisterTabState extends State<RegisterTab> {
  final _nameCtrl = TextEditingController(), _userCtrl = TextEditingController(),
        _emailCtrl = TextEditingController(), _passCtrl = TextEditingController(), _confirmCtrl = TextEditingController();
  bool _loading = false, _obscure = true;

  Future<void> _register() async {
    if ([_nameCtrl, _userCtrl, _passCtrl, _confirmCtrl].any((c) => c.text.isEmpty)) { _snack('Fill all required fields', Colors.red); return; }
    if (_passCtrl.text != _confirmCtrl.text) { _snack('Passwords do not match', Colors.red); return; }
    if (_passCtrl.text.length < 6) { _snack('Password must be at least 6 characters', Colors.red); return; }
    setState(() => _loading = true);
    final result = await ApiService.register(_userCtrl.text.trim(), _passCtrl.text, _emailCtrl.text.trim(), _nameCtrl.text.trim());
    setState(() => _loading = false);
    if (result['success'] == true) {
      Session.username = result['username']; Session.name = result['name'];
      if (mounted) Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MainNav()));
    } else { _snack(result['message'] ?? 'Registration failed', Colors.red); }
  }

  void _snack(String msg, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: c, behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(padding: const EdgeInsets.all(28), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SizedBox(height: 20),
      const Text('Create Account', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      Text('Start tracking your placements', style: TextStyle(color: Colors.grey.shade600)),
      const SizedBox(height: 24),
      _lbl('Full Name *'),      _txt(_nameCtrl,  'Enter your full name',  Icons.badge_rounded),                                  const SizedBox(height: 14),
      _lbl('Username *'),       _txt(_userCtrl,  'Choose a username',     Icons.person_rounded),                                 const SizedBox(height: 14),
      _lbl('Email (optional)'), _txt(_emailCtrl, 'Enter email address',   Icons.email_rounded, type: TextInputType.emailAddress), const SizedBox(height: 14),
      _lbl('Password *'),
      TextField(controller: _passCtrl, obscureText: _obscure,
        decoration: _dec('Min 6 characters', Icons.lock_rounded).copyWith(
          suffixIcon: IconButton(icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off, color: Colors.grey), onPressed: () => setState(() => _obscure = !_obscure)))),
      const SizedBox(height: 14),
      _lbl('Confirm Password *'),
      TextField(controller: _confirmCtrl, obscureText: _obscure, decoration: _dec('Re-enter password', Icons.lock_rounded)),
      const SizedBox(height: 28),
      SizedBox(width: double.infinity, child: ElevatedButton(
        onPressed: _loading ? null : _register,
        style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2E7D32), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), elevation: 4),
        child: _loading ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : const Text('Create Account', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)))),
      const SizedBox(height: 20),
    ]));
  }

  Widget _lbl(String t) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)));
  Widget _txt(TextEditingController c, String hint, IconData icon, {TextInputType type = TextInputType.text}) => TextField(controller: c, keyboardType: type, decoration: _dec(hint, icon));
  InputDecoration _dec(String hint, IconData icon) => InputDecoration(hintText: hint, prefixIcon: Icon(icon, color: const Color(0xFF2E7D32)), filled: true, fillColor: Theme.of(context).colorScheme.surface,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.grey.shade300)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF2E7D32), width: 2)));
}

// ─────────────────────────────────────────────────────────────
// MAIN NAVIGATION
// ─────────────────────────────────────────────────────────────

class MainNav extends StatefulWidget {
  const MainNav({super.key});
  @override
  State<MainNav> createState() => _MainNavState();
}

class _MainNavState extends State<MainNav> {
  int _idx = 0;
  @override
  Widget build(BuildContext context) {
    final pages = [const DashboardScreen(), const ApplicationsScreen(), const ProfileScreen()];
    return Scaffold(
      body: pages[_idx],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _idx, onDestinationSelected: (i) => setState(() => _idx = i),
        indicatorColor: const Color(0xFF2E7D32).withOpacity(0.15),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard_rounded, color: Color(0xFF2E7D32)), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.list_alt_outlined),  selectedIcon: Icon(Icons.list_alt_rounded,  color: Color(0xFF2E7D32)), label: 'Applications'),
          NavigationDestination(icon: Icon(Icons.person_outline),     selectedIcon: Icon(Icons.person_rounded,    color: Color(0xFF2E7D32)), label: 'Profile'),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// DASHBOARD SCREEN
// ─────────────────────────────────────────────────────────────

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Map<String, dynamic> _stats = {};
  List<Application> _recent = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final stats = await ApiService.getStats();
    final apps  = await ApiService.getApplications();
    if (mounted) setState(() { _stats = stats; _recent = apps.take(3).toList(); _loading = false; });
  }

  @override
  Widget build(BuildContext context) {
    final total    = _stats['total']    ?? 0;
    final selected = _stats['selected'] ?? 0;
    final pending  = _stats['pending']  ?? 0;
    final rejected = _stats['rejected'] ?? 0;

    return Scaffold(
      body: SafeArea(child: RefreshIndicator(color: const Color(0xFF2E7D32), onRefresh: _load, child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(children: [
          // Green gradient header
          Container(
            decoration: const BoxDecoration(gradient: LinearGradient(
              colors: [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF43A047)],
              begin: Alignment.topLeft, end: Alignment.bottomRight)),
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Hello, ${Session.name ?? 'User'} 👋', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
                  const Text('Track your placement progress', style: TextStyle(color: Colors.white70, fontSize: 13)),
                ]),
                Row(children: [
                  IconButton(icon: Icon(themeNotifier.isDark ? Icons.light_mode : Icons.dark_mode, color: Colors.white), onPressed: () => themeNotifier.toggle()),
                  Container(width: 42, height: 42,
                    decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(21)),
                    child: Center(child: Text((Session.name ?? 'U')[0].toUpperCase(), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)))),
                ]),
              ]),
              const SizedBox(height: 20),
              Row(children: [
                _topStat('$total',    'Total'),
                _topStat('$selected', 'Selected'),
                _topStat('$pending',  'Pending'),
                _topStat('$rejected', 'Rejected'),
              ]),
            ])),

          Padding(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Status Overview', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            _loading ? const Center(child: CircularProgressIndicator(color: Color(0xFF2E7D32)))
            : GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: 1.6,
                children: [
                  _statusCard('${_stats['applied']   ?? 0}', 'Applied',    const Color(0xFF1976D2), Icons.send_rounded),
                  _statusCard('${_stats['test']      ?? 0}', 'Tests',      const Color(0xFFF57C00), Icons.quiz_rounded),
                  _statusCard('${_stats['interview'] ?? 0}', 'Interviews', const Color(0xFF7B1FA2), Icons.people_rounded),
                  _statusCard('${_stats['selected']  ?? 0}', 'Selected',   const Color(0xFF2E7D32), Icons.check_circle_rounded),
                ]),
            const SizedBox(height: 24),

            if (!_loading && _stats.isNotEmpty) ...[
              const Text('Applications Chart', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              _BarChart(stats: _stats),
              const SizedBox(height: 24),
            ],

            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Text('Recent Applications', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              GestureDetector(
                onTap: () { final nav = context.findAncestorStateOfType<_MainNavState>(); nav?.setState(() => nav._idx = 1); },
                child: const Text('View All', style: TextStyle(color: Color(0xFF2E7D32), fontSize: 13, fontWeight: FontWeight.w600))),
            ]),
            const SizedBox(height: 10),
            if (!_loading)
              _recent.isEmpty ? _emptyCard() : Column(children: _recent.map((a) => _RecentCard(app: a)).toList()),
          ])),
        ]),
      ))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditScreen())).then((_) => _load()),
        backgroundColor: const Color(0xFF2E7D32), foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Application', style: TextStyle(fontWeight: FontWeight.bold))),
    );
  }

  Widget _topStat(String val, String label) => Expanded(child: Column(children: [
    Text(val, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
    Text(label, style: const TextStyle(fontSize: 10, color: Colors.white70))]));

  Widget _statusCard(String count, String label, Color color, IconData icon) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.2))),
    child: Row(children: [
      Container(padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: color.withOpacity(0.15), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: color, size: 20)),
      const SizedBox(width: 10),
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(count, style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
        Text(label, style: TextStyle(fontSize: 11, color: color.withOpacity(0.8))),
      ])]));

  Widget _emptyCard() => Container(width: double.infinity, padding: const EdgeInsets.all(30),
    decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16)),
    child: Column(children: const [Icon(Icons.inbox_rounded, size: 50, color: Colors.grey), SizedBox(height: 10), Text('No applications yet', style: TextStyle(color: Colors.grey))]));
}

// ─────────────────────────────────────────────────────────────
// BAR CHART
// ─────────────────────────────────────────────────────────────

class _BarChart extends StatelessWidget {
  final Map<String, dynamic> stats;
  const _BarChart({required this.stats});

  @override
  Widget build(BuildContext context) {
    final data = [
      ('Applied',   stats['applied']   ?? 0, const Color(0xFF1976D2)),
      ('Test',      stats['test']      ?? 0, const Color(0xFFF57C00)),
      ('Interview', stats['interview'] ?? 0, const Color(0xFF7B1FA2)),
      ('Selected',  stats['selected']  ?? 0, const Color(0xFF2E7D32)),
      ('Rejected',  stats['rejected']  ?? 0, const Color(0xFFC62828)),
    ];
    final maxVal = data.map((d) => d.$2 as int).reduce(max).toDouble();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)]),
      child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, crossAxisAlignment: CrossAxisAlignment.end,
        children: data.map((d) {
          final height = maxVal > 0 ? ((d.$2 as int) / maxVal * 100).toDouble() : 0.0;
          return Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            Text('${d.$2}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: d.$3)),
            const SizedBox(height: 4),
            AnimatedContainer(duration: const Duration(milliseconds: 800), curve: Curves.easeOut, width: 36, height: height.clamp(4, 100), decoration: BoxDecoration(color: d.$3, borderRadius: BorderRadius.circular(6))),
            const SizedBox(height: 6),
            Text(d.$1.substring(0, 3), style: const TextStyle(fontSize: 10, color: Colors.grey)),
          ]);
        }).toList()),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// RECENT CARD
// ─────────────────────────────────────────────────────────────

class _RecentCard extends StatelessWidget {
  final Application app;
  const _RecentCard({required this.app});
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)]),
    child: Row(children: [
      Container(width: 46, height: 46, decoration: BoxDecoration(color: app.companyColor, borderRadius: BorderRadius.circular(12)),
        child: Center(child: Text((app.companyName.isNotEmpty ? app.companyName[0] : '?').toUpperCase(), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)))),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(app.companyName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        Text(app.role, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ])),
      Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: app.statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
        child: Text(app.status, style: TextStyle(fontSize: 11, color: app.statusColor, fontWeight: FontWeight.w600))),
    ]));
}

// ─────────────────────────────────────────────────────────────
// APPLICATIONS SCREEN
// ─────────────────────────────────────────────────────────────

class ApplicationsScreen extends StatefulWidget {
  const ApplicationsScreen({super.key});
  @override
  State<ApplicationsScreen> createState() => _ApplicationsScreenState();
}

class _ApplicationsScreenState extends State<ApplicationsScreen> {
  List<Application> _apps = []; bool _loading = true; String _filter = 'All';
  final _searchCtrl = TextEditingController();
  final _statuses = ['All', 'Applied', 'Test', 'Interview', 'Selected', 'Rejected'];

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    setState(() => _loading = true);
    final apps = await ApiService.getApplications(status: _filter, search: _searchCtrl.text);
    if (mounted) setState(() { _apps = apps; _loading = false; });
  }

  Future<void> _delete(int id, String name) async {
    final ok = await ApiService.deleteApplication(id);
    if (ok) { _snack('$name removed', Colors.green); _load(); }
    else { _snack('Failed to delete', Colors.red); }
  }

  void _snack(String msg, Color c) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), backgroundColor: c, behavior: SnackBarBehavior.floating));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Applications', style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF2E7D32), foregroundColor: Colors.white, elevation: 0, automaticallyImplyLeading: false,
        actions: [IconButton(icon: const Icon(Icons.add_rounded), onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditScreen())).then((_) => _load()))],
      ),
      body: Column(children: [
        Container(color: const Color(0xFF2E7D32), padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: TextField(controller: _searchCtrl, onChanged: (_) => _load(), style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(hintText: 'Search company, role...', hintStyle: const TextStyle(color: Colors.white60),
              prefixIcon: const Icon(Icons.search_rounded, color: Colors.white70),
              suffixIcon: _searchCtrl.text.isNotEmpty ? IconButton(icon: const Icon(Icons.clear, color: Colors.white70, size: 18), onPressed: () { _searchCtrl.clear(); _load(); }) : null,
              filled: true, fillColor: Colors.white.withOpacity(0.15),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none)))),
        Container(color: Theme.of(context).cardColor, padding: const EdgeInsets.symmetric(vertical: 10),
          child: SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: _statuses.map((s) {
              final sel = s == _filter;
              return Padding(padding: const EdgeInsets.only(right: 8), child: FilterChip(
                label: Text(s), selected: sel, onSelected: (_) { setState(() => _filter = s); _load(); },
                selectedColor: const Color(0xFF2E7D32).withOpacity(0.15), checkmarkColor: const Color(0xFF2E7D32),
                labelStyle: TextStyle(color: sel ? const Color(0xFF2E7D32) : null, fontWeight: sel ? FontWeight.bold : FontWeight.normal)));
            }).toList()))),
        Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 4), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text('${_apps.length} result(s)', style: const TextStyle(color: Colors.grey, fontSize: 13)),
          if (_filter != 'All' || _searchCtrl.text.isNotEmpty)
            GestureDetector(onTap: () { _searchCtrl.clear(); setState(() => _filter = 'All'); _load(); },
              child: const Text('Clear', style: TextStyle(color: Color(0xFF2E7D32), fontSize: 12, fontWeight: FontWeight.w600))),
        ])),
        Expanded(child: _loading ? const Center(child: CircularProgressIndicator(color: Color(0xFF2E7D32)))
          : _apps.isEmpty ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: const [Icon(Icons.inbox_rounded, size: 60, color: Colors.grey), SizedBox(height: 12), Text('No applications found', style: TextStyle(color: Colors.grey))]))
          : RefreshIndicator(color: const Color(0xFF2E7D32), onRefresh: _load, child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 80), itemCount: _apps.length,
              itemBuilder: (_, i) => _AppCard(app: _apps[i],
                onEdit: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditScreen(app: _apps[i]))).then((_) => _load()),
                onDelete: () => _delete(_apps[i].id!, _apps[i].companyName))))),
      ]),
      floatingActionButton: FloatingActionButton(onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddEditScreen())).then((_) => _load()),
        backgroundColor: const Color(0xFF2E7D32), foregroundColor: Colors.white, child: const Icon(Icons.add_rounded)),
    );
  }
}

// ─────────────────────────────────────────────────────────────
// APP CARD
// ─────────────────────────────────────────────────────────────

class _AppCard extends StatelessWidget {
  final Application app; final VoidCallback onEdit, onDelete;
  const _AppCard({required this.app, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AppDetailScreen(app: app))),
    child: Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 2))]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 50, height: 50, decoration: BoxDecoration(color: app.companyColor, borderRadius: BorderRadius.circular(14)),
            child: Center(child: Text((app.companyName.isNotEmpty ? app.companyName[0] : '?').toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(app.companyName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
            Text(app.role, style: const TextStyle(fontSize: 13, color: Colors.grey)),
          ])),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(color: app.statusColor.withOpacity(0.1), borderRadius: BorderRadius.circular(20), border: Border.all(color: app.statusColor.withOpacity(0.3))),
            child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(app.statusIcon, size: 12, color: app.statusColor), const SizedBox(width: 4), Text(app.status, style: TextStyle(fontSize: 11, color: app.statusColor, fontWeight: FontWeight.w600))])),
        ]),
        const SizedBox(height: 12),
        Divider(height: 1, color: Colors.grey.shade200),
        const SizedBox(height: 10),
        Row(children: [
          Icon(Icons.location_on_rounded, size: 13, color: Colors.grey.shade500), const SizedBox(width: 3),
          Text(app.location, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          const SizedBox(width: 12),
          Icon(Icons.currency_rupee_rounded, size: 13, color: Colors.grey.shade500),
          Text(app.package.isEmpty ? 'N/A' : app.package, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
          const Spacer(),
          GestureDetector(onTap: onEdit, child: Container(padding: const EdgeInsets.all(7), decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.edit_rounded, size: 15, color: Colors.blue))),
          const SizedBox(width: 8),
          GestureDetector(onTap: () => showDialog(context: context, builder: (_) => AlertDialog(title: const Text('Delete'), content: Text('Remove ${app.companyName}?'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), TextButton(onPressed: () { Navigator.pop(context); onDelete(); }, child: const Text('Delete', style: TextStyle(color: Colors.red)))])),
            child: Container(padding: const EdgeInsets.all(7), decoration: BoxDecoration(color: Colors.red.shade50, borderRadius: BorderRadius.circular(8)), child: const Icon(Icons.delete_rounded, size: 15, color: Colors.red))),
        ]),
      ])));
}

// ─────────────────────────────────────────────────────────────
// APP DETAIL SCREEN
// ─────────────────────────────────────────────────────────────

class AppDetailScreen extends StatelessWidget {
  final Application app;
  const AppDetailScreen({super.key, required this.app});

  @override
  Widget build(BuildContext context) {
    final stages = ['Applied', 'Test', 'Interview', 'Selected'];
    final currentIdx = stages.indexOf(app.status);

    return Scaffold(
      appBar: AppBar(title: Text(app.companyName), backgroundColor: const Color(0xFF2E7D32), foregroundColor: Colors.white, elevation: 0,
        actions: [IconButton(icon: const Icon(Icons.edit_rounded), onPressed: () { Navigator.pop(context); Navigator.push(context, MaterialPageRoute(builder: (_) => AddEditScreen(app: app))); })]),
      body: SingleChildScrollView(child: Column(children: [
        Container(width: double.infinity,
          decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF43A047)])),
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 32), child: Column(children: [
            Container(width: 72, height: 72, decoration: BoxDecoration(color: app.companyColor, borderRadius: BorderRadius.circular(20)),
              child: Center(child: Text((app.companyName.isNotEmpty ? app.companyName[0] : '?').toUpperCase(), style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)))),
            const SizedBox(height: 12),
            Text(app.companyName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
            Text(app.role, style: const TextStyle(color: Colors.white70, fontSize: 14)),
            const SizedBox(height: 12),
            Container(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7), decoration: BoxDecoration(color: app.statusColor, borderRadius: BorderRadius.circular(20)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(app.statusIcon, color: Colors.white, size: 16), const SizedBox(width: 6), Text(app.status, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))])),
          ])),

        if (app.status != 'Rejected')
          Padding(padding: const EdgeInsets.all(20), child: Container(padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Progress', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 16),
              Row(children: List.generate(stages.length * 2 - 1, (i) {
                if (i.isOdd) {
                  final isCompleted = currentIdx > i ~/ 2;
                  return Expanded(child: Container(height: 3, color: isCompleted ? const Color(0xFF2E7D32) : Colors.grey.shade300));
                }
                final stageIdx = i ~/ 2; final isCompleted = currentIdx >= stageIdx; final isCurrent = currentIdx == stageIdx;
                return Column(children: [
                  Container(width: 32, height: 32, decoration: BoxDecoration(color: isCompleted ? const Color(0xFF2E7D32) : Colors.grey.shade300, borderRadius: BorderRadius.circular(16), border: isCurrent ? Border.all(color: const Color(0xFF2E7D32), width: 3) : null),
                    child: Icon(isCompleted ? Icons.check_rounded : Icons.circle, color: Colors.white, size: 16)),
                  const SizedBox(height: 4),
                  Text(stages[stageIdx], style: TextStyle(fontSize: 9, color: isCompleted ? const Color(0xFF2E7D32) : Colors.grey, fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal)),
                ]);
              })),
            ]))),

        Padding(padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), child: Container(
          decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16)),
          child: Column(children: [
            _dr(context, Icons.business_rounded,      'Company',       app.companyName), _dv(),
            _dr(context, Icons.work_rounded,           'Role',          app.role),        _dv(),
            _dr(context, Icons.currency_rupee_rounded, 'Package',       app.package.isEmpty ? 'Not specified' : app.package), _dv(),
            _dr(context, Icons.location_on_rounded,    'Location',      app.location),    _dv(),
            _dr(context, Icons.calendar_today_rounded, 'Applied Date',  app.appliedDate),
            if (app.interviewDate != null && app.interviewDate!.isNotEmpty) ...[_dv(), _dr(context, Icons.event_rounded, 'Interview Date', app.interviewDate!)],
            if (app.notes != null && app.notes!.isNotEmpty) ...[_dv(), _dr(context, Icons.notes_rounded, 'Notes', app.notes!)],
          ]))),
      ])),
    );
  }

  Widget _dr(BuildContext ctx, IconData icon, String label, String value) =>
    Padding(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: const Color(0xFF2E7D32), size: 20), const SizedBox(width: 14),
        Text(label, style: const TextStyle(color: Colors.grey, fontSize: 13)), const Spacer(),
        Flexible(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14), textAlign: TextAlign.right))]));
  Widget _dv() => Divider(height: 1, color: Colors.grey.shade100);
}

// ─────────────────────────────────────────────────────────────
// ADD / EDIT SCREEN
// ─────────────────────────────────────────────────────────────

class AddEditScreen extends StatefulWidget {
  final Application? app;
  const AddEditScreen({super.key, this.app});
  @override
  State<AddEditScreen> createState() => _AddEditScreenState();
}

class _AddEditScreenState extends State<AddEditScreen> {
  final _companyCtrl = TextEditingController(), _roleCtrl = TextEditingController(),
        _packageCtrl = TextEditingController(), _locationCtrl = TextEditingController(), _notesCtrl = TextEditingController();
  String _status = 'Applied';
  String _appliedDate = DateFormat('yyyy-MM-dd').format(DateTime.now());
  String? _interviewDate;
  bool _loading = false;
  final _statuses = ['Applied', 'Test', 'Interview', 'Selected', 'Rejected'];
  bool get _isEdit => widget.app != null;

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      final a = widget.app!;
      _companyCtrl.text = a.companyName; _roleCtrl.text = a.role;
      _packageCtrl.text = a.package;     _locationCtrl.text = a.location;
      _notesCtrl.text   = a.notes ?? ''; _status = a.status;
      _appliedDate = a.appliedDate;       _interviewDate = a.interviewDate;
    }
  }

  Future<void> _pickDate(bool isInterview) async {
    final picked = await showDatePicker(context: context, initialDate: DateTime.now(), firstDate: DateTime(2020), lastDate: DateTime(2030),
      builder: (ctx, child) => Theme(data: ThemeData(colorScheme: const ColorScheme.light(primary: Color(0xFF2E7D32))), child: child!));
    if (picked != null) { final f = DateFormat('yyyy-MM-dd').format(picked); setState(() { if (isInterview) { _interviewDate = f; } else { _appliedDate = f; } }); }
  }

  Future<void> _save() async {
    if (_companyCtrl.text.isEmpty || _roleCtrl.text.isEmpty || _locationCtrl.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Fill company, role and location'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating)); return;
    }
    setState(() => _loading = true);
    final app = Application(companyName: _companyCtrl.text.trim(), role: _roleCtrl.text.trim(), package: _packageCtrl.text.trim(), location: _locationCtrl.text.trim(), status: _status, appliedDate: _appliedDate, interviewDate: _interviewDate, notes: _notesCtrl.text.trim());
    final bool ok = _isEdit ? await ApiService.updateApplication(widget.app!.id!, app) : await ApiService.createApplication(app);
    setState(() => _loading = false);
    if (ok && mounted) { ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_isEdit ? '✅ Updated!' : '✅ Added!'), backgroundColor: Colors.green, behavior: SnackBarBehavior.floating)); Navigator.pop(context); }
    else if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Failed. Check connection.'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Edit Application' : 'Add Application'), backgroundColor: const Color(0xFF2E7D32), foregroundColor: Colors.white, elevation: 0),
      body: SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _section('🏢 Company Info'),
        _lbl('Company Name *'), _txt(_companyCtrl, 'e.g. Google',           Icons.business_rounded),       const SizedBox(height: 14),
        _lbl('Role *'),         _txt(_roleCtrl,    'e.g. Software Engineer', Icons.work_rounded),           const SizedBox(height: 14),
        _lbl('Package'),        _txt(_packageCtrl, 'e.g. 12 LPA',           Icons.currency_rupee_rounded),  const SizedBox(height: 14),
        _lbl('Location *'),     _txt(_locationCtrl,'e.g. Bangalore',         Icons.location_on_rounded),     const SizedBox(height: 20),
        _section('📊 Status'),
        Wrap(spacing: 8, runSpacing: 8, children: _statuses.map((s) {
          final sel = s == _status;
          final t = Application(companyName: '', role: '', package: '', location: '', status: s, appliedDate: '');
          return GestureDetector(onTap: () => setState(() => _status = s),
            child: AnimatedContainer(duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
              decoration: BoxDecoration(color: sel ? t.statusColor : t.statusColor.withOpacity(0.08), borderRadius: BorderRadius.circular(22), border: Border.all(color: sel ? t.statusColor : t.statusColor.withOpacity(0.3))),
              child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(t.statusIcon, color: sel ? Colors.white : t.statusColor, size: 14), const SizedBox(width: 5), Text(s, style: TextStyle(color: sel ? Colors.white : t.statusColor, fontWeight: FontWeight.w600, fontSize: 13))])));
        }).toList()),
        const SizedBox(height: 20),
        _section('📅 Dates'),
        _lbl('Applied Date'),
        _DatePicker(date: _appliedDate, icon: Icons.calendar_today_rounded, onTap: () => _pickDate(false)),
        const SizedBox(height: 14),
        _lbl('Interview Date (optional)'),
        _DatePicker(date: _interviewDate ?? 'Select date', icon: Icons.event_rounded, onTap: () => _pickDate(true),
          trailing: _interviewDate != null ? GestureDetector(onTap: () => setState(() => _interviewDate = null), child: const Icon(Icons.clear, size: 16, color: Colors.grey)) : null),
        const SizedBox(height: 20),
        _section('📝 Notes'),
        TextField(controller: _notesCtrl, maxLines: 3, decoration: _dec('Add notes, preparation tips...', Icons.notes_rounded)),
        const SizedBox(height: 30),
        SizedBox(width: double.infinity, child: ElevatedButton.icon(
          onPressed: _loading ? null : _save,
          icon: _loading ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) : Icon(_isEdit ? Icons.save_rounded : Icons.add_rounded),
          label: Text(_loading ? 'Saving...' : (_isEdit ? 'Save Changes' : 'Add Application'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2E7D32), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 16), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), elevation: 4))),
        const SizedBox(height: 30),
      ])),
    );
  }

  Widget _section(String t) => Padding(padding: const EdgeInsets.only(bottom: 14), child: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)));
  Widget _lbl(String t) => Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)));
  Widget _txt(TextEditingController c, String hint, IconData icon, {TextInputType type = TextInputType.text}) => TextField(controller: c, keyboardType: type, decoration: _dec(hint, icon));
  InputDecoration _dec(String hint, IconData icon) => InputDecoration(hintText: hint, prefixIcon: Icon(icon, color: const Color(0xFF2E7D32)), filled: true, fillColor: Theme.of(context).cardColor,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: Colors.grey.shade300)),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: Color(0xFF2E7D32), width: 2)));
}

class _DatePicker extends StatelessWidget {
  final String date; final IconData icon; final VoidCallback onTap; final Widget? trailing;
  const _DatePicker({required this.date, required this.icon, required this.onTap, this.trailing});
  @override
  Widget build(BuildContext context) => GestureDetector(onTap: onTap, child: Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(14), border: Border.all(color: Colors.grey.shade300)),
    child: Row(children: [Icon(icon, color: const Color(0xFF2E7D32), size: 18), const SizedBox(width: 10), Expanded(child: Text(date, style: const TextStyle(fontSize: 14))), trailing ?? const Icon(Icons.edit_calendar_rounded, size: 16, color: Colors.grey)])));
}

// ─────────────────────────────────────────────────────────────
// PROFILE SCREEN
// ─────────────────────────────────────────────────────────────

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic> _profile = {}; bool _loading = true;
  File? _profileImage;
  final _picker = ImagePicker();

  @override
  void initState() { super.initState(); _load(); _loadImage(); }

  Future<void> _load() async {
    final p = await ApiService.getProfile();
    if (mounted) setState(() { _profile = p; _loading = false; });
  }

  Future<void> _loadImage() async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString('profile_image_${Session.username}');
    if (path != null && File(path).existsSync()) {
      if (mounted) setState(() => _profileImage = File(path));
    }
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 80, maxWidth: 500);
      if (picked != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('profile_image_${Session.username}', picked.path);
        if (mounted) setState(() => _profileImage = File(picked.path));
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('✅ Profile picture updated!'), backgroundColor: Colors.green, behavior: SnackBarBehavior.floating));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not pick image'), backgroundColor: Colors.red, behavior: SnackBarBehavior.floating));
    }
  }

  void _showImageOptions() {
    showModalBottomSheet(context: context, shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Container(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
        const SizedBox(height: 16),
        const Text('Change Profile Picture', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 20),
        Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
          _ImageOption(Icons.photo_library_rounded, 'Gallery', const Color(0xFF2E7D32), () { Navigator.pop(context); _pickImage(ImageSource.gallery); }),
          _ImageOption(Icons.camera_alt_rounded, 'Camera', Colors.teal, () { Navigator.pop(context); _pickImage(ImageSource.camera); }),
          if (_profileImage != null)
            _ImageOption(Icons.delete_rounded, 'Remove', Colors.red, () async {
              Navigator.pop(context);
              final prefs = await SharedPreferences.getInstance();
              await prefs.remove('profile_image_${Session.username}');
              if (mounted) setState(() => _profileImage = null);
            }),
        ]),
        const SizedBox(height: 10),
      ])));
  }

  @override
  Widget build(BuildContext context) {
    final name     = _profile['name']             ?? Session.name     ?? 'User';
    final username = _profile['username']          ?? Session.username ?? '';
    final email    = _profile['email']             ?? '';
    final total    = _profile['total_applications']?? 0;
    final selected = _profile['selected']          ?? 0;
    final joined   = _profile['date_joined']       ?? '';

    return Scaffold(
      body: SafeArea(child: SingleChildScrollView(child: Column(children: [
        Container(width: double.infinity,
          decoration: const BoxDecoration(gradient: LinearGradient(colors: [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF43A047)], begin: Alignment.topLeft, end: Alignment.bottomRight)),
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              IconButton(icon: Icon(themeNotifier.isDark ? Icons.light_mode : Icons.dark_mode, color: Colors.white), onPressed: () => themeNotifier.toggle()),
            ]),
            GestureDetector(
              onTap: _showImageOptions,
              child: Stack(children: [
                Container(width: 90, height: 90,
                  decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 10)]),
                  child: ClipOval(child: _profileImage != null
                    ? Image.file(_profileImage!, fit: BoxFit.cover, width: 90, height: 90)
                    : Container(color: Colors.white.withOpacity(0.25), child: Center(child: Text((name.isNotEmpty ? name[0] : 'U').toUpperCase(), style: const TextStyle(fontSize: 38, fontWeight: FontWeight.bold, color: Colors.white)))))),
                Positioned(bottom: 0, right: 0,
                  child: Container(width: 28, height: 28,
                    decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: const Color(0xFF2E7D32), width: 2)),
                    child: const Icon(Icons.camera_alt_rounded, size: 15, color: Color(0xFF2E7D32)))),
              ])),
            const SizedBox(height: 12),
            Text(name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white)),
            if (username.isNotEmpty) Text('@$username', style: const TextStyle(color: Colors.white70, fontSize: 13)),
            if (email.isNotEmpty) Text(email, style: const TextStyle(color: Colors.white60, fontSize: 12)),
            const SizedBox(height: 4),
            const Text('Tap photo to change', style: TextStyle(color: Colors.white38, fontSize: 11)),
            const SizedBox(height: 16),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _pillStat('$total', 'Applications'),
              const SizedBox(width: 12),
              _pillStat('$selected', 'Selected'),
              if (joined.isNotEmpty) ...[const SizedBox(width: 12), _pillStat(joined, 'Joined')],
            ]),
          ])),

        Padding(padding: const EdgeInsets.all(20), child: Column(children: [
          _MenuTile(Icons.list_alt_rounded, 'My Applications', 'View all your applications', const Color(0xFF2E7D32), () { final nav = context.findAncestorStateOfType<_MainNavState>(); nav?.setState(() => nav._idx = 1); }),
          const SizedBox(height: 12),
          _MenuTile(Icons.bar_chart_rounded, 'Statistics', 'Detailed placement stats', Colors.purple, () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StatsScreen()))),
          const SizedBox(height: 12),
          _MenuTile(themeNotifier.isDark ? Icons.light_mode : Icons.dark_mode, themeNotifier.isDark ? 'Light Mode' : 'Dark Mode', 'Toggle app theme', Colors.teal, () => themeNotifier.toggle()),
          const SizedBox(height: 12),
          _MenuTile(Icons.info_outline_rounded, 'About', 'PlaceTrack v2.0 — Flutter + Django', const Color(0xFF2E7D32), () => showAboutDialog(context: context, applicationName: 'PlaceTrack', applicationVersion: '2.0.0')),
          const SizedBox(height: 20),
          SizedBox(width: double.infinity, child: OutlinedButton.icon(
            onPressed: () async { await ApiService.logout(); if (mounted) setState(() => _profileImage = null); if (context.mounted) Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (_) => const AuthScreen()), (_) => false); },
            icon: const Icon(Icons.logout_rounded), label: const Text('Logout', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            style: OutlinedButton.styleFrom(foregroundColor: Colors.red, side: const BorderSide(color: Colors.red, width: 1.5), padding: const EdgeInsets.symmetric(vertical: 14), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))))),
        ])),
      ]))),
    );
  }

  Widget _pillStat(String val, String label) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), borderRadius: BorderRadius.circular(20)),
    child: Column(children: [Text(val, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)), Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10))]));
}

// ─────────────────────────────────────────────────────────────
// IMAGE OPTION WIDGET
// ─────────────────────────────────────────────────────────────

class _ImageOption extends StatelessWidget {
  final IconData icon; final String label; final Color color; final VoidCallback onTap;
  const _ImageOption(this.icon, this.label, this.color, this.onTap);
  @override
  Widget build(BuildContext context) => GestureDetector(onTap: onTap, child: Column(children: [
    Container(width: 60, height: 60, decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(16), border: Border.all(color: color.withOpacity(0.3))), child: Icon(icon, color: color, size: 28)),
    const SizedBox(height: 8),
    Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w500, fontSize: 13)),
  ]));
}

// ─────────────────────────────────────────────────────────────
// MENU TILE
// ─────────────────────────────────────────────────────────────

class _MenuTile extends StatelessWidget {
  final IconData icon; final Color color; final String title, sub; final VoidCallback onTap;
  const _MenuTile(this.icon, this.title, this.sub, this.color, this.onTap);
  @override
  Widget build(BuildContext context) => GestureDetector(onTap: onTap, child: Container(
    padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8)]),
    child: Row(children: [
      Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(10)), child: Icon(icon, color: color, size: 22)),
      const SizedBox(width: 14),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)), Text(sub, style: const TextStyle(fontSize: 12, color: Colors.grey))])),
      Icon(Icons.arrow_forward_ios_rounded, size: 13, color: Colors.grey.shade400),
    ])));
}

// ─────────────────────────────────────────────────────────────
// STATS SCREEN
// ─────────────────────────────────────────────────────────────

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  Map<String, dynamic> _stats = {}; bool _loading = true;
  @override
  void initState() { super.initState(); _load(); }
  Future<void> _load() async { final s = await ApiService.getStats(); if (mounted) setState(() { _stats = s; _loading = false; }); }

  @override
  Widget build(BuildContext context) {
    final total = _stats['total'] ?? 0;
    final data = [
      ('Applied',   _stats['applied']   ?? 0, const Color(0xFF1976D2), Icons.send_rounded),
      ('Test',      _stats['test']      ?? 0, const Color(0xFFF57C00), Icons.quiz_rounded),
      ('Interview', _stats['interview'] ?? 0, const Color(0xFF7B1FA2), Icons.people_rounded),
      ('Selected',  _stats['selected']  ?? 0, const Color(0xFF2E7D32), Icons.check_circle_rounded),
      ('Rejected',  _stats['rejected']  ?? 0, const Color(0xFFC62828), Icons.cancel_rounded),
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Statistics'), backgroundColor: const Color(0xFF2E7D32), foregroundColor: Colors.white, elevation: 0),
      body: _loading ? const Center(child: CircularProgressIndicator(color: Color(0xFF2E7D32)))
        : SingleChildScrollView(padding: const EdgeInsets.all(20), child: Column(children: [
            Container(width: double.infinity, padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF1B5E20), Color(0xFF2E7D32), Color(0xFF43A047)], begin: Alignment.topLeft, end: Alignment.bottomRight), borderRadius: BorderRadius.circular(20)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Total Applications', style: TextStyle(color: Colors.white70, fontSize: 13)),
                Text('$total', style: const TextStyle(color: Colors.white, fontSize: 52, fontWeight: FontWeight.bold)),
                if (total > 0) Text('${((_stats['selected'] ?? 0) / total * 100).toStringAsFixed(1)}% selection rate', style: const TextStyle(color: Colors.white70, fontSize: 13)),
              ])),
            const SizedBox(height: 20),
            if (total > 0) ...[
              Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Visual Overview', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 16), _BarChart(stats: _stats)])),
              const SizedBox(height: 20),
            ],
            const Align(alignment: Alignment.centerLeft, child: Text('Breakdown', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
            const SizedBox(height: 12),
            ...data.map((d) {
              final pct = total > 0 ? (d.$2 as int) / total : 0.0;
              return Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(14)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: d.$3.withOpacity(0.1), borderRadius: BorderRadius.circular(8)), child: Icon(d.$4, color: d.$3, size: 16)),
                    const SizedBox(width: 10), Text(d.$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)), const Spacer(),
                    Text('${d.$2}  (${(pct * 100).toStringAsFixed(1)}%)', style: TextStyle(color: d.$3, fontWeight: FontWeight.bold)),
                  ]),
                  const SizedBox(height: 10),
                  ClipRRect(borderRadius: BorderRadius.circular(6), child: LinearProgressIndicator(value: pct, minHeight: 10, backgroundColor: Colors.grey.shade100, valueColor: AlwaysStoppedAnimation<Color>(d.$3))),
                ]));
            }),
          ])),
    );
  }
}