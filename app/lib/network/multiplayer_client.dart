import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

class MultiplayerClient {
  MultiplayerClient({this.baseUrl = 'http://127.0.0.1:8088'});

  String baseUrl;
  WebSocketChannel? _channel;
  final _messages = StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get messages => _messages.stream;
  bool get isConnected => _channel != null;

  String get _wsUrl {
    if (baseUrl.startsWith('https://')) {
      return 'wss://${baseUrl.substring(8)}';
    }
    if (baseUrl.startsWith('http://')) {
      return 'ws://${baseUrl.substring(7)}';
    }
    return 'ws://$baseUrl';
  }

  Future<void> connect({required String playerId, required String name}) async {
    await disconnect();
    final ch = WebSocketChannel.connect(Uri.parse(_wsUrl));
    _channel = ch;
    ch.stream.listen(
      (event) {
        try {
          final decoded = jsonDecode(event.toString()) as Map<String, dynamic>;
          _messages.add(decoded);
        } catch (_) {}
      },
      onDone: () => _channel = null,
      onError: (_) => _channel = null,
    );
    send({'type': 'hello', 'playerId': playerId, 'name': name});
  }

  void send(Map<String, dynamic> payload) {
    _channel?.sink.add(jsonEncode(payload));
  }

  Future<void> disconnect() async {
    await _channel?.sink.close();
    _channel = null;
  }

  Future<List<Map<String, dynamic>>> fetchLeaderboard() async {
    final res = await http.get(Uri.parse('$baseUrl/api/leaderboard'));
    if (res.statusCode != 200) return [];
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return List<Map<String, dynamic>>.from(data['leaderboard'] ?? const []);
  }

  Future<List<Map<String, dynamic>>> fetchTournaments() async {
    final res = await http.get(Uri.parse('$baseUrl/api/tournaments'));
    if (res.statusCode != 200) return [];
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return List<Map<String, dynamic>>.from(data['tournaments'] ?? const []);
  }

  Future<bool> createTournament(String name, String gtype, int hours) async {
    final res = await http.post(
      Uri.parse('$baseUrl/api/tournaments'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'name': name, 'gtype': gtype, 'durationHours': hours}),
    );
    return res.statusCode == 201;
  }

  Future<List<Map<String, dynamic>>> fetchDailyRanking() async {
    final res = await http.get(Uri.parse('$baseUrl/api/daily-ranking'));
    if (res.statusCode != 200) return [];
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    return List<Map<String, dynamic>>.from(data['ranking'] ?? const []);
  }

  Future<void> submitDailyScore(String name, int scoreSec, int mistakes) async {
    await http.post(
      Uri.parse('$baseUrl/api/daily-ranking'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'name': name, 'scoreSec': scoreSec, 'mistakes': mistakes}),
    );
  }
}
