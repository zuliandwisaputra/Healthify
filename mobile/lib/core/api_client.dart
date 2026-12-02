import 'package:dio/dio.dart';

import 'constants.dart';

/// Kesalahan dari API, dengan pesan yang aman ditampilkan ke pengguna.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode, this.errors = const {}});

  final String message;
  final int? statusCode;

  /// Error validasi per field (HTTP 422 bawaan Laravel).
  final Map<String, List<String>> errors;

  bool get isUnauthorized => statusCode == 401;

  @override
  String toString() => 'ApiException($statusCode): $message';
}

/// Satu-satunya pintu aplikasi ke Laravel API.
///
/// Hanya repository yang boleh memakai kelas ini (widget tidak boleh
/// memanggil HTTP langsung). Semua respons server berformat seragam
/// `{ "success": bool, "data": ..., "message": "..." }` (PRD bagian 7),
/// dan kelas ini mengembalikan isi `data`-nya saja.
class ApiClient {
  ApiClient({Dio? dio, String baseUrl = AppConstants.apiBaseUrl})
    : _dio =
          dio ??
          Dio(
            BaseOptions(
              baseUrl: baseUrl,
              connectTimeout: AppConstants.connectTimeout,
              receiveTimeout: AppConstants.receiveTimeout,
              headers: const {'Accept': 'application/json'},
            ),
          );

  final Dio _dio;

  String get baseUrl => _dio.options.baseUrl;

  /// Dipanggil saat server membalas 401 untuk request yang membawa token
  /// (token dicabut/kedaluwarsa). AuthProvider memakainya untuk logout otomatis.
  void Function()? onUnauthorized;

  /// Token Sanctum untuk header `Authorization: Bearer ...`.
  /// Diisi oleh AuthProvider setelah login (Fase 1), `null` saat logout.
  set token(String? value) {
    if (value == null) {
      _dio.options.headers.remove('Authorization');
    } else {
      _dio.options.headers['Authorization'] = 'Bearer $value';
    }
  }

  Future<Object?> get(String path, {Map<String, Object?>? query}) =>
      _send(() => _dio.get<Object?>(path, queryParameters: query));

  Future<Object?> post(String path, {Object? body}) =>
      _send(() => _dio.post<Object?>(path, data: body));

  Future<Object?> put(String path, {Object? body}) =>
      _send(() => _dio.put<Object?>(path, data: body));

  Future<Object?> patch(String path, {Object? body}) =>
      _send(() => _dio.patch<Object?>(path, data: body));

  Future<Object?> delete(String path) =>
      _send(() => _dio.delete<Object?>(path));

  Future<Object?> _send(Future<Response<Object?>> Function() request) async {
    try {
      final response = await request();
      return _unwrap(response.data);
    } on DioException catch (e) {
      final error = _toApiException(e);
      if (error.isUnauthorized &&
          e.requestOptions.headers.containsKey('Authorization')) {
        onUnauthorized?.call();
      }
      throw error;
    }
  }

  Object? _unwrap(Object? body) {
    if (body is Map<String, dynamic> && body.containsKey('success')) {
      if (body['success'] != true) {
        throw ApiException(
          body['message'] as String? ?? 'Permintaan gagal diproses.',
        );
      }
      return body['data'];
    }
    return body;
  }

  ApiException _toApiException(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(
          'Server tidak merespons. Periksa koneksi lalu coba lagi.',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          'Tidak bisa terhubung ke server. Pastikan Laravel berjalan '
          'dan alamat API sudah benar.',
        );
      case DioExceptionType.badResponse:
        return _fromBadResponse(e.response);
      case DioExceptionType.cancel:
        return const ApiException('Permintaan dibatalkan.');
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        return const ApiException('Terjadi kesalahan. Coba lagi.');
    }
  }

  ApiException _fromBadResponse(Response<Object?>? response) {
    final status = response?.statusCode;
    final body = response?.data;
    var message = switch (status) {
      401 => 'Sesi berakhir. Silakan masuk lagi.',
      403 => 'Kamu tidak punya akses ke data ini.',
      404 => 'Data tidak ditemukan.',
      422 => 'Data yang diisi belum valid.',
      _ => 'Server sedang bermasalah (kode $status). Coba lagi nanti.',
    };
    final errors = <String, List<String>>{};

    if (body is Map<String, dynamic>) {
      final serverMessage = body['message'];
      // Pesan server dipakai untuk 4xx; untuk 5xx tetap pesan umum
      // agar detail error internal tidak tampil ke pengguna.
      if (serverMessage is String &&
          serverMessage.isNotEmpty &&
          status != null &&
          status < 500) {
        message = serverMessage;
      }
      final rawErrors = body['errors'];
      if (rawErrors is Map<String, dynamic>) {
        rawErrors.forEach((field, value) {
          if (value is List) {
            errors[field] = value.map((v) => v.toString()).toList();
          }
        });
      }
    }

    return ApiException(message, statusCode: status, errors: errors);
  }
}
