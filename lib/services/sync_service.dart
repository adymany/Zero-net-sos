import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:internet_connection_checker/internet_connection_checker.dart';
import 'package:sos_mesh_app/models/sos_message.dart';

class SyncService {
  final InternetConnectionChecker _connectionChecker =
      InternetConnectionChecker.instance;

  // CLOUD ENDPOINT: Visualizing messages at https://webhook.site/#!/010355ec-3603-40d9-99b7-9ba8c694bac3
  static const String _cloudUrl =
      "https://webhook.site/010355ec-3603-40d9-99b7-9ba8c694bac3";

  Future<bool> hasInternet() async {
    return await _connectionChecker.hasConnection;
  }

  Stream<InternetConnectionStatus> get onStatusChange =>
      _connectionChecker.onStatusChange;

  Future<bool> tryUpload(SOSMessage msg) async {
    if (await hasInternet()) {
      try {
        final response = await http.post(
          Uri.parse(_cloudUrl),
          headers: {"Content-Type": "application/json"},
          body: jsonEncode(msg.toJson()),
        );

        if (response.statusCode >= 200 && response.statusCode < 300) {
          print("☁️ Uploaded to Cloud: ${msg.content} (ID: ${msg.id})");
          msg.isSynced = true;
          return true;
        } else {
          print("☁️ Upload Failed: ${response.statusCode}");
        }
      } catch (e) {
        print("☁️ Upload Error: $e");
      }
    }
    return false;
  }
}
