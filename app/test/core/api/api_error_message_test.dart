import 'package:boarding_house/core/api/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

DioException _typed(DioExceptionType type) => DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: type,
    );

void main() {
  group('apiErrorMessage', () {
    test('prefers the API message when the response carries one', () {
      final e = DioException(
        requestOptions: RequestOptions(path: '/x'),
        response: Response(
          requestOptions: RequestOptions(path: '/x'),
          statusCode: 400,
          data: {'message': 'Amount is too large'},
        ),
      );
      expect(apiErrorMessage(e), 'Amount is too large');
    });

    test('maps every timeout flavor to the connection hint', () {
      const hint = 'Cannot reach the server. Check your connection and try '
          'again.';
      expect(apiErrorMessage(_typed(DioExceptionType.connectionTimeout)), hint);
      expect(apiErrorMessage(_typed(DioExceptionType.receiveTimeout)), hint);
      expect(apiErrorMessage(_typed(DioExceptionType.sendTimeout)), hint);
      expect(apiErrorMessage(_typed(DioExceptionType.connectionError)), hint);
    });

    test('falls back to a generic message otherwise', () {
      expect(
        apiErrorMessage(_typed(DioExceptionType.badResponse)),
        'Something went wrong. Please try again.',
      );
      expect(
        apiErrorMessage(StateError('x')),
        'Something went wrong. Please try again.',
      );
    });
  });
}
