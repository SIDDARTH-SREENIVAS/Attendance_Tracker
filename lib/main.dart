import 'dart:math';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:email_otp/email_otp.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';


void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await dotenv.load(fileName: ".env"); // 2. Load the .env file
  runApp(const TightropeApp());
}

class TightropeApp extends StatefulWidget {
  const TightropeApp({super.key});
  @override
  State<TightropeApp> createState() => _TightropeAppState();
}

class _TightropeAppState extends State<TightropeApp> {
  final ThemeMode _themeMode = ThemeMode.dark;
  bool _isLoggedIn = false;
  bool _isSnowing = false;
  String _userName = "";

  @override
  void initState() {
    super.initState();
    _loadSession();
  }

  void _loadSession() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
      _userName = prefs.getString('userName') ?? "";
    });
  }

  void _onLoginSuccess(String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', true);
    await prefs.setString('userName', name);
    setState(() {
      _isLoggedIn = true;
      _userName = name;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: '75% Tracker',
      themeMode: _themeMode,
      darkTheme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF080810),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF483D8B),
          brightness: Brightness.dark,
          surface: const Color(0xFF121224),
        ),
        cardTheme: const CardThemeData(
          color: Color(0xFF121224),
          elevation: 0,
          margin: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF121224),
          elevation: 0,
        ),
      ),
      home: _isLoggedIn
          ? Stack(
        children: [
          MainTabController(
            userName: _userName,
            isSnowing: _isSnowing,
            onSnowToggle: () => setState(() => _isSnowing = !_isSnowing),
          ),
          if (_isSnowing) const SnowfallOverlay(),
        ],
      )
          : LoginPage(onLoginSuccess: _onLoginSuccess),
    );
  }
}

// --- LOGIN PAGE ---
class LoginPage extends StatefulWidget {
  final Function(String) onLoginSuccess;
  const LoginPage({super.key, required this.onLoginSuccess});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _userController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  bool _otpSent = false;
  bool _isLoading = false;

  void _sendOtp() async {
    if (_emailController.text.isEmpty || !_emailController.text.contains('@')) return;
    setState(() => _isLoading = true);
    EmailOTP.config(appName: "75%", otpType: OTPType.numeric, otpLength: 4);
    EmailOTP.setSMTP(
      host: 'smtp.gmail.com',
      emailPort: EmailPort.port587,
      secureType: SecureType.tls,
      username: dotenv.env['SMTP_USER'] ?? '', // Loaded from .env
      password: dotenv.env['SMTP_PASS'] ?? '', // Loaded from .env
    );
    bool result = await EmailOTP.sendOTP(email: _emailController.text);
    setState(() {
      _isLoading = false;
      if (result) _otpSent = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            children: [
              const Text("75% Tracker", style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold, color: Color(0xFF7B68EE))),
              const SizedBox(height: 40),
              TextField(
                controller: _userController,
                decoration: const InputDecoration(
                  labelText: "Username",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person_outline, color: Color(0xFF7B68EE)),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _emailController,
                decoration: const InputDecoration(
                  labelText: "Email",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.email_outlined, color: Color(0xFF7B68EE)),
                ),
              ),
              if (_otpSent) ...[
                const SizedBox(height: 16),
                TextField(
                  controller: _otpController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: "OTP Code",
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.lock_outline_rounded, color: Color(0xFF7B68EE)),
                  ),
                ),
              ],
              const SizedBox(height: 32),
              _isLoading
                  ? const CircularProgressIndicator(color: Color(0xFF7B68EE))
                  : SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF483D8B)),
                  onPressed: _otpSent
                      ? () {
                    if (EmailOTP.verifyOTP(otp: _otpController.text)) widget.onLoginSuccess(_userController.text);
                  }
                      : _sendOtp,
                  child: Text(_otpSent ? "VERIFY" : "SEND OTP", style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// --- MAIN DASHBOARD ---
class MainTabController extends StatefulWidget {
  final String userName;
  final bool isSnowing;
  final VoidCallback onSnowToggle;
  const MainTabController({super.key, required this.userName, required this.isSnowing, required this.onSnowToggle});
  @override
  State<MainTabController> createState() => _MainTabControllerState();
}

class _MainTabControllerState extends State<MainTabController> {
  final Map<String, Map<String, dynamic>> subjects = {
    'PE': {'name': 'Python for Engineers', 'absent': 0, 'total': 0},
    'OS': {'name': 'Operating Systems', 'absent': 0, 'total': 0},
    'PNSM': {'name': 'PNSM (Maths)', 'absent': 0, 'total': 0},
    'TOC': {'name': 'Theory of Computation', 'absent': 0, 'total': 0},
    'MSE': {'name': 'Software Engineering', 'absent': 0, 'total': 0},
    'COI': {'name': 'Constitution of India', 'absent': 0, 'total': 0},
    'OS LAB': {'name': 'OS Lab', 'absent': 0, 'total': 0},
  };

  final Map<String, List<String>> timetable = {
    'Mon': ['OS LAB', 'OS LAB', 'OS LAB', 'TOC', 'PNSM', 'MSE'],
    'Tue': ['TOC', 'MINOR', 'PE', 'OS', 'MSE', 'OS'],
    'Wed': ['COI', 'OS', 'PNSM', 'MSE', 'MINOR', 'PE'],
    'Thu': ['OS', 'MINOR', 'PE', 'COI', 'TOC', 'PNSM'],
    'Fri': ['PNSM', 'TOC', 'PE', 'PE LAB', 'PE LAB', 'PE LAB'],
  };

  List<Map<String, dynamic>> history = [];
  DateTime _selectedDay = DateTime.now();

  @override
  void initState() {
    super.initState();
    _calculateTotals();
  }

  String get _greeting {
    var h = DateTime.now().hour;
    if (h < 12) return "Good Morning";
    if (h < 17) return "Good Afternoon";
    return "Good Evening";
  }

  String? _getEventLabel(DateTime date) {
    int d = date.day; int m = date.month; int y = date.year;
    if (y == 2025 && m == 12) {
      if (d == 9) return "Election Holiday";
      if (d == 19) return "Christmas Celeb";
      if (d >= 22 && d <= 28) return "Christmas Holidays";
    }
    if (y == 2026) {
      if (m == 1) {
        if (d == 2) return "Mannam Jayanthi";
        if (d >= 12 && d <= 17) return "Internal Exam 1";
        if (d >= 22 && d <= 24) return "Bharatham 2026";
        if (d == 26) return "Republic Day";
      }
      if (m == 2) {
        if (d == 15) return "Sivarathri";
        if (d >= 23 && d <= 28) return "Internal Exam 2";
      }
      if (m == 3 && d >= 19) return "Semester Ends";
    }
    return null;
  }

  bool _isHoliday(DateTime date) {
    if (date.weekday == DateTime.sunday || date.weekday == DateTime.saturday) return true;
    String? label = _getEventLabel(date);
    if (label == null) return false;
    return label.contains("Holiday") || label.contains("Exam") || label.contains("Jayanthi") || label.contains("Celeb") || label.contains("Election") || label.contains("Day") || label.contains("Ends");
  }

  void _calculateTotals() {
    DateTime start = DateTime(2025, 12, 1);
    DateTime today = DateTime.now();
    DateTime end = DateTime(2026, 3, 19);
    DateTime limit = today.isBefore(end) ? today : end;
    subjects.forEach((k, v) => v['total'] = 0);
    for (int i = 0; i <= limit.difference(start).inDays; i++) {
      DateTime day = start.add(Duration(days: i));
      if (_isHoliday(day)) continue;
      String key = DateFormat('EEE').format(day);
      if (timetable.containsKey(key)) {
        for (var code in timetable[key]!) {
          String targetCode = (code == 'PE LAB') ? 'PE' : code;
          if (subjects.containsKey(targetCode)) subjects[targetCode]!['total']++;
        }
      }
    }
  }

  void _markAbsent(int pIndex, String code) {
    if (_selectedDay.isAfter(DateTime.now())) return;
    bool alreadyMarked = history.any((e) => isSameDay(e['date'], _selectedDay) && e['period'] == pIndex + 1);
    if (alreadyMarked) return;

    String targetCode = (code == 'PE LAB') ? 'PE' : code;
    setState(() {
      if (subjects.containsKey(targetCode)) subjects[targetCode]!['absent']++;
      history.insert(0, {'date': _selectedDay, 'period': pIndex + 1, 'subject': targetCode, 'displayCode': code});
    });
  }

  // NEW: CLEAR ALL LOGIC
  void _clearDayAttendance() {
    setState(() {
      // Filter out items for the selected day and update subject counts
      history.removeWhere((entry) {
        if (isSameDay(entry['date'], _selectedDay)) {
          String subject = entry['subject'];
          if (subjects.containsKey(subject)) {
            subjects[subject]!['absent']--;
          }
          return true;
        }
        return false;
      });
    });
  }

  Future<void> _launchFeedback() async {
    final Uri url = Uri.parse("https://docs.google.com/forms/d/e/1FAIpQLSdY4_o9EFpMIHmk0ObY0G7BFQB288pLkF6oiBKjQtWzTTJFLw/viewform?usp=publish-editor");
    if (!await launchUrl(url, mode: LaunchMode.externalApplication)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Could not launch feedback form")));
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text("$_greeting, ${widget.userName}", style: const TextStyle(color: Color(0xFF7B68EE), fontWeight: FontWeight.bold, fontSize: 16)),
          actions: [IconButton(icon: Icon(widget.isSnowing ? Icons.ac_unit : Icons.cloud_outlined), onPressed: widget.onSnowToggle)],
          bottom: const TabBar(indicatorColor: Color(0xFF7B68EE), labelColor: Color(0xFF7B68EE), tabs: [Tab(text: "Dashboard"), Tab(text: "Attendance")]),
        ),
        body: TabBarView(children: [_buildDashboard(), _buildAttendanceTab()]),
      ),
    );
  }

  Widget _buildDashboard() {
    List<String> ineligESE = [];
    List<String> ineligInternal = [];
    subjects.forEach((k, v) {
      int t = v['total'];
      int a = v['absent'];
      double p = t == 0 ? 100 : ((t - a) / t) * 100;
      if (p < 75 && k != 'COI') ineligESE.add("${v['name']} (${p.toStringAsFixed(1)}%)");
      if (p < 80) ineligInternal.add("${v['name']} (${p.toStringAsFixed(1)}%)");
    });

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (ineligInternal.isNotEmpty) _buildWarningCard("Ineligible for Internals (<80%)", ineligInternal, Colors.orangeAccent),
        if (ineligESE.isNotEmpty) _buildWarningCard("Ineligible for ESE (<75%)", ineligESE, Colors.redAccent),
        ...subjects.keys.map((k) {
          int t = subjects[k]!['total'];
          int a = subjects[k]!['absent'];
          double p = t == 0 ? 100 : ((t - a) / t) * 100;
          int safe = t == 0 ? 0 : ((t - a) - (0.75 * t)).floor();
          return Card(
              child: ListTile(
                  title: Text(subjects[k]!['name'], style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text("Abs: $a / Cond: $t • Safe: ${safe < 0 ? 0 : safe}"),
                  trailing: Text("${p.toStringAsFixed(1)}%", style: TextStyle(color: p < 75 ? Colors.redAccent : Colors.greenAccent, fontWeight: FontWeight.bold))));
        }).toList(),
        const SizedBox(height: 20),
        ElevatedButton.icon(
          onPressed: _launchFeedback,
          icon: const Icon(Icons.feedback),
          label: const Text("Submit Feedback"),
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF1A1A2E), foregroundColor: Colors.white),
        ),
        const SizedBox(height: 40),
      ],
    );
  }

  Widget _buildWarningCard(String title, List<String> list, Color color) {
    return Card(color: color.withOpacity(0.1), shape: RoundedRectangleBorder(side: BorderSide(color: color.withOpacity(0.4)), borderRadius: BorderRadius.circular(12)), child: Padding(padding: const EdgeInsets.all(12), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: TextStyle(color: color, fontWeight: FontWeight.bold)), const Divider(), ...list.map((i) => Text("• $i"))])));
  }

  Widget _buildAttendanceTab() {
    String day = DateFormat('EEE').format(_selectedDay);
    List<String> codes = timetable[day] ?? [];
    return Column(
      children: [
        TableCalendar(
          firstDay: DateTime(2025, 12, 1),
          lastDay: DateTime(2026, 3, 31),
          focusedDay: _selectedDay,
          selectedDayPredicate: (day) => isSameDay(_selectedDay, day),
          onDaySelected: (sel, foc) => setState(() => _selectedDay = sel),
          calendarBuilders: CalendarBuilders(markerBuilder: (context, date, events) {
            String? label = _getEventLabel(date);
            if (label == null) return null;
            return Container(margin: const EdgeInsets.only(bottom: 2), width: 7, height: 7, decoration: BoxDecoration(color: label.contains("Exam") ? Colors.red : Colors.orange, shape: BoxShape.circle));
          }),
          calendarStyle: const CalendarStyle(selectedDecoration: BoxDecoration(color: Color(0xFF7B68EE), shape: BoxShape.circle), todayDecoration: BoxDecoration(color: Color(0xFF483D8B), shape: BoxShape.circle)),
        ),
        const Divider(color: Colors.white10),
        if (_isHoliday(_selectedDay))
          Padding(padding: const EdgeInsets.all(20), child: Text(_getEventLabel(_selectedDay) ?? "Weekend", style: const TextStyle(color: Colors.orangeAccent, fontWeight: FontWeight.bold)))
        else if (_selectedDay.isAfter(DateTime.now()))
          const Padding(padding: EdgeInsets.all(20), child: Text("Future date", style: TextStyle(color: Colors.white24)))
        else ...[
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text("Select Period:"),
                      Row(
                        children: [
                          TextButton(
                              onPressed: _clearDayAttendance,
                              child: const Text("Clear All", style: TextStyle(color: Colors.white60))
                          ),
                          TextButton(
                              onPressed: () {
                                for(int i=0; i<codes.length; i++) _markAbsent(i, codes[i]);
                              },
                              child: const Text("Mark All", style: TextStyle(color: Colors.redAccent))
                          ),
                        ],
                      )
                    ])),
            SizedBox(
                height: 50,
                child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: codes.length,
                    itemBuilder: (c, i) {
                      bool marked = history.any((e) => isSameDay(e['date'], _selectedDay) && e['period'] == i + 1);
                      return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: ActionChip(
                              backgroundColor: marked ? Colors.transparent : const Color(0xFF483D8B),
                              label: Text("P${i + 1}: ${codes[i]}", style: TextStyle(color: marked ? Colors.white24 : Colors.white)),
                              onPressed: marked ? null : () => _markAbsent(i, codes[i])));
                    })),
          ],
        Expanded(
            child: ListView.builder(
                itemCount: history.length,
                itemBuilder: (c, i) => ListTile(
                    leading: const Icon(Icons.cancel, color: Colors.redAccent),
                    title: Text("${history[i]['displayCode'] ?? history[i]['subject']} (P${history[i]['period']})"),
                    subtitle: Text(DateFormat('MMM dd').format(history[i]['date'])),
                    trailing: IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => setState(() {
                          if (subjects.containsKey(history[i]['subject'])) subjects[history[i]['subject']]!['absent']--;
                          history.removeAt(i);
                        }))))),
      ],
    );
  }
}

// --- SNOWFALL EFFECT ---
class SnowfallOverlay extends StatefulWidget {
  const SnowfallOverlay({super.key});
  @override
  State<SnowfallOverlay> createState() => _SnowfallOverlayState();
}

class _SnowfallOverlayState extends State<SnowfallOverlay> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  final List<Point> _flakes = List.generate(40, (index) => Point(Random().nextDouble(), Random().nextDouble()));
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
        child: AnimatedBuilder(
            animation: _controller,
            builder: (c, child) {
              for (var f in _flakes) {
                f.y += 0.005;
                if (f.y > 1) {
                  f.y = 0;
                  f.x = Random().nextDouble();
                }
              }
              return CustomPaint(painter: SnowPainter(_flakes), size: Size.infinite);
            }));
  }
}

class Point {
  double x, y;
  Point(this.x, this.y);
}

class SnowPainter extends CustomPainter {
  final List<Point> flakes;
  SnowPainter(this.flakes);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Colors.white.withOpacity(0.5);
    for (var f in flakes) {
      canvas.drawCircle(Offset(f.x * size.width, f.y * size.height), 2.5, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}