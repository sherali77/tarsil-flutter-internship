import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:inevntory_management/core/errors/app_exceptions.dart';

class HttpClient {
  static final HttpClient _instance = HttpClient._internal();
  factory HttpClient() => _instance;
  HttpClient._internal();
  final http.Client _client = http.Client();

  void handleResponse(http.Response response) {
    switch (response.statusCode) {
      case 200:
      case 201:
      case 204:
        return;
      case 400:
        throw ValidationException(message: "Bad request");
      case 403:
        throw ForbiddenException(message: "Not accessible");
      case 404:
        throw NotFoundException(message: "Page Not found");
      case 408:
        throw TimeOutException(message: "Request time out");
      case 409:
        throw ConflictExceptions(message: "Alredy exists");
      default:
        throw ServerException(message: "Check your connection");
    }
  }

  Future<http.Response> get(String url) async {
    try {
      final response = await _client
          .get(Uri.parse(url))
          .timeout(Duration(seconds: 15));
      handleResponse(response);
      return response;
    } on AppExceptions {
      rethrow;
    } on SocketException {
      throw NetworkException(message: "Please check your internet connection");
    } on http.ClientException {
      throw NetworkException(message: "Please check your internet connection");
    } on TimeoutException {
      throw TimeOutException(message: "Request timeout");
    }
  }

  Future<http.Response> post(String url, Map<String, dynamic> body) async {
    try {
      final response = await _client
          .post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(Duration(seconds: 15));
      handleResponse(response);
      return response;
    } on AppExceptions {
      rethrow;
    } on SocketException {
      throw NetworkException(message: "Please check your internet connection");
    } on http.ClientException {
      throw NetworkException(message: "Please check your internet connection");
    } on TimeoutException {
      throw TimeOutException(message: "Request timeout");
    }
  }

  Future<http.Response> patch(String url, Map<String, dynamic> body) async {
    try {
      final response = await _client
          .patch(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(body),
          )
          .timeout(Duration(seconds: 15));
      handleResponse(response);
      return response;
    } on AppExceptions {
      rethrow;
    } on SocketException {
      throw NetworkException(message: "Please check your internet connection");
    } on http.ClientException {
      throw NetworkException(message: "Please check your internet connection");
    } on TimeoutException {
      throw TimeOutException(message: "Request timeout");
    }
  }

  Future<http.Response> delete(String url) async {
    try {
      final response = await _client
          .delete(Uri.parse(url))
          .timeout(Duration(seconds: 15));
      handleResponse(response);
      return response;
    } on AppExceptions {
      rethrow;
    } on SocketException {
      throw NetworkException(message: "Please check your internet connection");
    } on http.ClientException {
      throw NetworkException(message: "Please check your internet connection");
    } on TimeoutException {
      throw TimeOutException(message: "Request timeout");
    }
  }
}
