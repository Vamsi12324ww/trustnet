import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart';

void main() => runApp(const TrustNetApp());

class TrustNetApp extends StatelessWidget {
  const TrustNetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TRUSTNET',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(useMaterial3: true, colorSchemeSeed: Colors.blue),
      home: const VerifyScreen(),
    );
  }
}

class AppConfig {
  static const String _keyBaseUrl = "baseUrl";
  static const String defaultBaseUrl = "http://127.0.0.1:8001";

  static Future<String> getBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_keyBaseUrl) ?? defaultBaseUrl;
  }

  static Future<void> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyBaseUrl, url);
  }
}

class HistoryStore {
  static const String _key = "history";
  static const int maxItems = 20;

  static Future<List<Map<String, dynamic>>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    return List<Map<String, dynamic>>.from(
      decoded.map((e) => Map<String, dynamic>.from(e)),
    );
  }

  static Future<void> save(List<Map<String, dynamic>> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(items));
  }

  static Future<void> add(Map<String, dynamic> item) async {
    final items = await load();
    items.insert(0, item);
    if (items.length > maxItems) {
      items.removeRange(maxItems, items.length);
    }
    await save(items);
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

class VerifyScreen extends StatefulWidget {
  const VerifyScreen({super.key});

  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  final TextEditingController controller = TextEditingController();

  bool loading = false;
  Map<String, dynamic>? result;
  String? error;
  String baseUrl = AppConfig.defaultBaseUrl;

  @override
  void initState() {
    super.initState();
    _loadBaseUrl();
  }

  Future<void> _loadBaseUrl() async {
    final url = await AppConfig.getBaseUrl();
    setState(() => baseUrl = url);
  }

  Future<void> _openSettings() async {
    final updated = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(initialBaseUrl: baseUrl),
      ),
    );
    if (updated != null) setState(() => baseUrl = updated);
  }

  Future<void> _openHistory() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const HistoryScreen()));
  }

  ({String label, IconData icon, Color color}) riskBadge(int score) {
    if (score >= 80) {
      return (label: "Safe", icon: Icons.verified, color: Colors.green);
    } else if (score >= 40) {
      return (
        label: "Warning",
        icon: Icons.warning_amber_rounded,
        color: Colors.orange,
      );
    } else {
      return (label: "Scam", icon: Icons.block, color: Colors.red);
    }
  }

  Future<void> verifyContent() async {
    final content = controller.text.trim();
    if (content.isEmpty) {
      setState(() => error = "Please paste some text to verify.");
      return;
    }

    setState(() {
      loading = true;
      result = null;
      error = null;
    });

    try {
      final res = await http.post(
        Uri.parse("$baseUrl/verify"),
        headers: {"Content-Type": "application/json"},
        body: jsonEncode({"content": content}),
      );

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        setState(() => result = decoded);

        // Save to history
        await HistoryStore.add({
          "timestamp": DateTime.now().toIso8601String(),
          "content": content,
          "trust_score": decoded["trust_score"],
          "label": decoded["label"],
          "reasons": decoded["reasons"],
        });
      } else {
        setState(() => error = "Server error ${res.statusCode}: ${res.body}");
      }
    } catch (e) {
      setState(() => error = "Connection failed: $e");
    }

    setState(() => loading = false);
  }

  Future<void> copyResult() async {
    if (result == null) return;
    final score = result!["trust_score"];
    final label = result!["label"];
    final reasons = (result!["reasons"] as List).join(", ");
    final text =
        "TRUSTNET Result\nScore: $score\nLabel: $label\nReasons: $reasons";
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text("Copied result to clipboard")));
  }

  @override
  Widget build(BuildContext context) {
    final score = result?["trust_score"] as int?;
    final badge = score == null ? null : riskBadge(score);

    return Scaffold(
      appBar: AppBar(
        title: const Text("TRUSTNET Verifier"),
        actions: [
          IconButton(
            tooltip: "History",
            onPressed: _openHistory,
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: "Settings",
            onPressed: _openSettings,
            icon: const Icon(Icons.settings),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Backend: $baseUrl",
                style: const TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(height: 10),
            const Align(
              alignment: Alignment.centerLeft,
              child: Text(
                "Paste message / link to verify",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: controller,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText: "Paste WhatsApp/SMS/email message here...",
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: loading ? null : verifyContent,
                    child: const Text("Verify"),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: result == null ? null : copyResult,
                  child: const Text("Copy"),
                ),
              ],
            ),
            const SizedBox(height: 18),
            if (loading) const CircularProgressIndicator(),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(error!, style: const TextStyle(color: Colors.red)),
              ),
            if (result != null)
              Card(
                margin: const EdgeInsets.only(top: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (badge != null)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: badge.color.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: badge.color.withOpacity(0.35),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    badge.icon,
                                    size: 18,
                                    color: badge.color,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    badge.label,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: badge.color,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          const Spacer(),
                          Text(
                            "Score: ${result!['trust_score']}",
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        "${result!['label']}",
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Divider(height: 20),
                      const Text(
                        "Reasons:",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      ...List<Widget>.from(
                        (result!["reasons"] as List).map((r) => Text("• $r")),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  final String initialBaseUrl;
  const SettingsScreen({super.key, required this.initialBaseUrl});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController urlController;
  String? error;

  @override
  void initState() {
    super.initState();
    urlController = TextEditingController(text: widget.initialBaseUrl);
  }

  bool _isValidUrl(String url) {
    final u = Uri.tryParse(url.trim());
    if (u == null) return false;
    if (!(u.scheme == "http" || u.scheme == "https")) return false;
    if (u.host.isEmpty) return false;
    return true;
  }

  Future<void> _save() async {
    final url = urlController.text.trim();
    if (!_isValidUrl(url)) {
      setState(
        () => error = "Enter a valid URL (example: http://172.20.10.6:8001)",
      );
      return;
    }
    await AppConfig.setBaseUrl(url);
    if (!mounted) return;
    Navigator.of(context).pop(url);
  }

  Future<void> _reset() async {
    await AppConfig.setBaseUrl(AppConfig.defaultBaseUrl);
    if (!mounted) return;
    Navigator.of(context).pop(AppConfig.defaultBaseUrl);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Settings")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Backend Base URL",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: urlController,
              decoration: const InputDecoration(
                hintText: "http://172.20.10.6:8001",
                border: OutlineInputBorder(),
              ),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(error!, style: const TextStyle(color: Colors.red)),
              ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _save,
                    child: const Text("Save"),
                  ),
                ),
                const SizedBox(width: 12),
                OutlinedButton(onPressed: _reset, child: const Text("Reset")),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              "Tip: If your laptop IP changes (Wi-Fi/Hotspot), update it here.",
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Map<String, dynamic>> items = [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final loaded = await HistoryStore.load();
    setState(() {
      items = loaded;
      loading = false;
    });
  }

  Future<void> _clear() async {
    await HistoryStore.clear();
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("History"),
        actions: [
          IconButton(
            tooltip: "Clear history",
            onPressed: _clear,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : items.isEmpty
          ? const Center(child: Text("No history yet"))
          : ListView.separated(
              padding: const EdgeInsets.all(12),
              itemCount: items.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, i) {
                final it = items[i];
                final ts = it["timestamp"] ?? "";
                final score = it["trust_score"];
                final label = it["label"];
                final content = (it["content"] as String).replaceAll("\n", " ");
                return ListTile(
                  title: Text("$label • Score $score"),
                  subtitle: Text(
                    "$ts\n${content.length > 120 ? content.substring(0, 120) + '…' : content}",
                  ),
                  isThreeLine: true,
                  onTap: () {
                    // Show full details
                    showDialog(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: Text("$label • Score $score"),
                        content: SingleChildScrollView(
                          child: Text(
                            "Message:\n${it["content"]}\n\nReasons:\n- ${(it["reasons"] as List).join("\n- ")}",
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () async {
                              final text =
                                  "TRUSTNET Result\nScore: $score\nLabel: $label\nReasons: ${(it["reasons"] as List).join(", ")}\n\nMessage:\n${it["content"]}";
                              await Clipboard.setData(
                                ClipboardData(text: text),
                              );
                              if (context.mounted) {
                                Navigator.pop(context);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text("Copied history item"),
                                  ),
                                );
                              }
                            },
                            child: const Text("Copy"),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text("Close"),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
