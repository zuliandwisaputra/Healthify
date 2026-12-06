/// Hasil `GET /api/ping`: bukti aplikasi tersambung ke Laravel (Fase 0).
class ServerStatus {
  const ServerStatus({
    required this.app,
    required this.laravelVersion,
    required this.serverTime,
  });

  factory ServerStatus.fromJson(Map<String, dynamic> json) => ServerStatus(
    app: json['app'] as String,
    laravelVersion: json['laravel'] as String,
    serverTime: DateTime.parse(json['time'] as String),
  );

  final String app;
  final String laravelVersion;
  final DateTime serverTime;

  Map<String, dynamic> toJson() => {
    'app': app,
    'laravel': laravelVersion,
    'time': serverTime.toIso8601String(),
  };
}
