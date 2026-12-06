import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healthify/core/api_client.dart';
import 'package:healthify/models/emergency_card.dart';
import 'package:healthify/repositories/emergency_repo.dart';

import '../helpers/fakes.dart';

/// ApiClient yang jawabannya diatur tes (tanpa jaringan).
ApiClient _api(
  void Function(RequestOptions o, RequestInterceptorHandler h) handler,
) {
  final dio = Dio(BaseOptions(baseUrl: 'http://test/api'));
  dio.interceptors.add(InterceptorsWrapper(onRequest: handler));
  return ApiClient(dio: dio);
}

Response<Object?> _ok(RequestOptions o, Object? data) => Response<Object?>(
  requestOptions: o,
  statusCode: 200,
  data: {'success': true, 'data': data, 'message': 'OK'},
);

const _cardJson = {
  'blood_type': 'O+',
  'allergies': 'Penisilin',
  'conditions': 'Hipertensi',
  'routine_meds': 'Amlodipine 5 mg',
  'contacts': [
    {'name': 'Dinda', 'phone': '081234567890', 'relation': 'Anak'},
  ],
  'updated_at': '2026-12-03T03:00:00+00:00',
};

void main() {
  test('berhasil dimuat → salinan disimpan di SharedPreferences', () async {
    final prefs = await createTestPrefs();
    final repo = EmergencyRepository(
      _api((o, h) => h.resolve(_ok(o, _cardJson))),
      prefs,
    );

    final result = await repo.fetch();

    expect(result.fromCache, isFalse);
    expect(result.card?.bloodType, 'O+');
    expect(prefs.emergencyCardCache?.contacts.single.name, 'Dinda');
  });

  test('offline → kartu dibuka dari cache', () async {
    final prefs = await createTestPrefs();
    await prefs.saveEmergencyCardCache(EmergencyCard.fromJson(_cardJson));
    final repo = EmergencyRepository(
      _api(
        (o, h) => h.reject(
          DioException(
            requestOptions: o,
            type: DioExceptionType.connectionError,
          ),
        ),
      ),
      prefs,
    );

    final result = await repo.fetch();

    expect(result.fromCache, isTrue);
    expect(result.card?.allergies, 'Penisilin');
  });

  test('offline tanpa cache → error diteruskan', () async {
    final prefs = await createTestPrefs();
    final repo = EmergencyRepository(
      _api(
        (o, h) => h.reject(
          DioException(
            requestOptions: o,
            type: DioExceptionType.connectionError,
          ),
        ),
      ),
      prefs,
    );

    await expectLater(repo.fetch(), throwsA(isA<ApiException>()));
  });

  test('kartu belum dibuat → null & cache dibersihkan', () async {
    final prefs = await createTestPrefs();
    await prefs.saveEmergencyCardCache(EmergencyCard.fromJson(_cardJson));
    final repo = EmergencyRepository(
      _api((o, h) => h.resolve(_ok(o, null))),
      prefs,
    );

    final result = await repo.fetch();

    expect(result.card, isNull);
    expect(prefs.emergencyCardCache, isNull);
  });

  test('simpan memperbarui cache; hapus mengosongkan cache', () async {
    final prefs = await createTestPrefs();
    final repo = EmergencyRepository(
      _api((o, h) {
        if (o.method == 'DELETE') return h.resolve(_ok(o, null));
        h.resolve(_ok(o, {..._cardJson, 'blood_type': 'A-'}));
      }),
      prefs,
    );

    await repo.save(EmergencyCard.fromJson(_cardJson));
    expect(prefs.emergencyCardCache?.bloodType, 'A-');

    await repo.delete();
    expect(prefs.emergencyCardCache, isNull);
  });
}
