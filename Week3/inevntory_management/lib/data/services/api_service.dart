import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:inevntory_management/core/errors/app_exceptions.dart';
import 'package:inevntory_management/data/services/response_handler.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();

  factory ApiService() => _instance;

  ApiService._internal();
  String baseUrl = 'https://6b07e4b058419b87a438c5a0.mockapi.io/api/Item';

  Future<List<dynamic>> getItems() async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '$baseUrl/items',
            ),
          )
          .timeout(const Duration(seconds: 15));
      ResponseHandler.handleResponse(response.statusCode);
      return jsonDecode(response.body) as List<dynamic>;

    } on AppExceptions {
      rethrow;
    } on SocketException catch (e, st) {
      throw NetworkException(
        message: 'Check your internet connection',
        orignalError: e,
        stackTrace: st,
      );
    } on TimeoutException catch (e, st) {
      throw TimeOutException(
        message: 'Request timeout',
        orignalError: e,
        stackTrace: st,
      );
    } on FormatException catch (e, st) {
      throw ParsingException(
        message: 'Invalid server response',
        orignalError: e,
        stackTrace: st,
      );
    } catch (e) {
      throw UnknownException(message: 'Something went wrong');
    }
  }
}
