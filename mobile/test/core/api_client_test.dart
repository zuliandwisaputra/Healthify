import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/api_client.dart';

/// Membuat [ApiClient] yang tidak benar-benar mengakses jaringan:
/// setiap request dijawab oleh [handler].
ApiClient _client(
  void Function(RequestOptions options, RequestInterceptorHandler handler)
  handler, {
  void Function(RequestOptions options)? onRequest,
}) {
  final dio = Dio(BaseOptions(baseUrl: 'http://10.0.2.2:8000/api'));
  dio.interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, h) {
        onRequest?.call(options);
        handler(options, h);
      },
    ),
  );
  return ApiClient(dio: dio);
}

Response<Object?> _response(RequestOptions o, int status, Object? data) =>
    Response<Object?>(requestOptions: o, statusCode: status, data: data);

void main() {
  test('menggabungkan baseUrl dan path, lalu mengembalikan isi data', () async {
    Uri? uri;
    final api = _client(
      (o, h) => h.resolve(
        _response(o, 200, {
          'success': true,
          'data': {'app': 'Healthify'},
          'message': 'OK',
        }),
      ),
      onRequest: (o) => uri = o.uri,
    );

    final data = await api.get('/ping');

    expect(uri.toString(), 'http://10.0.2.2:8000/api/ping');
    expect(data, {'app': 'Healthify'});
  });

  test('token Sanctum dipasang dan dihapus dari header', () async {
    final headers = <Map<String, dynamic>>[];
    final api = _client(
      (o, h) => h.resolve(_response(o, 200, {'success': true, 'data': null})),
      onRequest: (o) => headers.add(Map.of(o.headers)),
    );

    api.token = 'abc123';
    await api.get('/me');
    api.token = null;
    await api.get('/me');

    expect(headers[0]['Authorization'], 'Bearer abc123');
    expect(headers[1].containsKey('Authorization'), isFalse);
  });

  test('error validasi 422 membawa pesan dan error per field', () async {
    final api = _client(
      (o, h) => h.reject(
        DioException(
          requestOptions: o,
          type: DioExceptionType.badResponse,
          response: _response(o, 422, {
            'message': 'Nama wajib diisi.',
            'errors': {
              'name': ['Nama wajib diisi.'],
            },
          }),
        ),
      ),
    );

    await expectLater(
      api.post('/medications', body: {}),
      throwsA(
        isA<ApiException>()
            .having((e) => e.statusCode, 'statusCode', 422)
            .having((e) => e.message, 'message', 'Nama wajib diisi.')
            .having((e) => e.errors['name'], 'errors', ['Nama wajib diisi.']),
      ),
    );
  });

  test('error 500 tidak membocorkan pesan internal server', () async {
    final api = _client(
      (o, h) => h.reject(
        DioException(
          requestOptions: o,
          type: DioExceptionType.badResponse,
          response: _response(o, 500, {'message': 'SQLSTATE[HY000] ...'}),
        ),
      ),
    );

    await expectLater(
      api.get('/ping'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          isNot(contains('SQLSTATE')),
        ),
      ),
    );
  });

  test('gagal koneksi diubah jadi pesan bahasa Indonesia', () async {
    final api = _client(
      (o, h) => h.reject(
        DioException(requestOptions: o, type: DioExceptionType.connectionError),
      ),
    );

    await expectLater(
      api.get('/ping'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          contains('Tidak bisa terhubung'),
        ),
      ),
    );
  });

  test('respons success=false dianggap gagal', () async {
    final api = _client(
      (o, h) => h.resolve(
        _response(o, 200, {'success': false, 'message': 'Kode tidak valid.'}),
      ),
    );

    await expectLater(
      api.post('/circles/join'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.message,
          'message',
          'Kode tidak valid.',
        ),
      ),
    );
  });
}
