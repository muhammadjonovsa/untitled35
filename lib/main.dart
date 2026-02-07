import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz.initializeTimeZones();
  runApp(const MyApp());
}

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
FlutterLocalNotificationsPlugin();

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Qaytaruvchi Ustoz',
      theme: ThemeData(primarySwatch: Colors.deepPurple),
      home: const HomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TextEditingController _controller = TextEditingController();
  List<Map<String, dynamic>> words = [];

  @override
  void initState() {
    super.initState();
    _requestPermissionsAndInit();
    _loadWords();
  }

  Future<void> _requestPermissionsAndInit() async {
    // Android 13+ uchun bildirishnoma ruxsati
    if (await Permission.notification.isDenied) {
      await Permission.notification.request();
    }

    const AndroidInitializationSettings android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const InitializationSettings settings = InitializationSettings(android: android);
    await flutterLocalNotificationsPlugin.initialize(settings);

    // Kanal yaratish (Android 8+)
    const AndroidNotificationChannel channel = AndroidNotificationChannel(
      'repeat_channel',
      'Takrorlash eslatmalari',
      description: 'Yodlash uchun oraliq bilan eslatmalar',
      importance: Importance.max,
      playSound: true,
    );
    await flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(channel);
  }

  Future<void> _loadWords() async {
    final prefs = await SharedPreferences.getInstance();
    final String? data = prefs.getString('words');
    if (data != null) {
      setState(() {
        words = List<Map<String, dynamic>>.from(json.decode(data));
      });
    }
  }

  Future<void> _saveWords() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('words', json.encode(words));
  }

  Future<void> _addWord(String text) async {
    if (text.trim().isEmpty) return;

    final now = DateTime.now();
    final word = {
      'text': text.trim(),
      'added': now.toIso8601String(),
    };

    words.add(word);
    _saveWords();
    setState(() {});

    final intervals = [
      const Duration(hours: 1),
      const Duration(hours: 4),
      const Duration(hours: 12),
      const Duration(days: 3),
      const Duration(days: 7),
      const Duration(days: 30),
      const Duration(days: 90),
      const Duration(days: 180),
    ];

    for (int i = 0; i < intervals.length; i++) {
      final scheduledDate = now.add(intervals[i]);
      await _scheduleNotification(text.trim(), i + 1, scheduledDate);
    }

    _controller.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('"$text" qo‘shildi va eslatmalar yoqildi!')),
    );
  }

  Future<void> _scheduleNotification(String word, int id, DateTime date) async {
    await flutterLocalNotificationsPlugin.zonedSchedule(
      word.hashCode + id,
      'Qaytarish vaqti keldi!',
      'Esingizdami? → "$word"',
      tz.TZDateTime.from(date, tz.local),
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'repeat_channel',
          'Takrorlash eslatmalari',
          importance: Importance.max,
          priority: Priority.high,
          playSound: true,
          enableVibration: true,
          icon: '@mipmap/ic_launcher',
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Qaytaruvchi Ustoz', style: TextStyle(fontWeight: FontWeight.bold)),
        centerTitle: true,
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            TextField(
              controller: _controller,
              decoration: InputDecoration(
                labelText: 'Yodlash uchun so‘z/matn kiriting',
                hintText: 'masalan: democracy = demokratiya',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
                filled: true,
                fillColor: Colors.grey[100],
                suffixIcon: IconButton(
                  icon: const Icon(Icons.send, color: Colors.deepPurple),
                  onPressed: () => _addWord(_controller.text),
                ),
              ),
              onSubmitted: _addWord,
            ),
            const SizedBox(height: 25),
            const Text('Qo‘shilganlar:', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            Expanded(
              child: words.isEmpty
                  ? Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lightbulb_outline, size: 80, color: Colors.grey[400]),
                    const SizedBox(height: 16),
                    Text('Hozircha hech narsa yo‘q...', style: TextStyle(fontSize: 18, color: Colors.grey[600])),
                  ],
                ),
              )
                  : ListView.builder(
                itemCount: words.length,
                itemBuilder: (ctx, i) {
                  final w = words[i];
                  return Card(
                    elevation: 3,
                    margin: const EdgeInsets.symmetric(vertical: 6),
                    child: ListTile(
                      title: Text(w['text'], style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('Qo‘shilgan: ${w['added'].substring(0, 16).replaceAll('T', ' ')}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete, color: Colors.red),
                        onPressed: () {
                          setState(() => words.removeAt(i));
                          _saveWords();
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}