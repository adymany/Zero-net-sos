import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:nearby_connections/nearby_connections.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sos_mesh_app/models/sos_message.dart';
import 'package:sos_mesh_app/services/sync_service.dart';
import 'package:uuid/uuid.dart';

class NearbyService extends ChangeNotifier {
  final String userName = 'User-${Random().nextInt(10000)}';
  final Strategy strategy = Strategy.P2P_CLUSTER;
  final SyncService _syncService = SyncService();
  final String serviceId = "com.example.sos_mesh_app";

  // State
  List<String> logs = [];
  Map<String, ConnectionInfo> connectedDevices =
      {}; // endpointId -> ConnectionInfo
  List<SOSMessage> messages = [];

  // Getters
  int get connectedDevicesCount => connectedDevices.length;

  Future<void> init() async {
    await _loadMessages();

    // Listen to internet changes
    _syncService.onStatusChange.listen((status) {
      log("Internet status changed: $status");
      _flushMessages();
    });

    // Initial flush
    _flushMessages();
  }

  Future<void> _loadMessages() async {
    final prefs = await SharedPreferences.getInstance();
    final String? messagesJson = prefs.getString('sos_messages');
    if (messagesJson != null) {
      final List<dynamic> decoded = jsonDecode(messagesJson);
      messages = decoded.map((e) => SOSMessage.fromJson(e)).toList();
      notifyListeners();
    }
  }

  Future<void> _saveMessages() async {
    final prefs = await SharedPreferences.getInstance();
    final String encoded = jsonEncode(messages.map((m) => m.toJson()).toList());
    await prefs.setString('sos_messages', encoded);
  }

  Future<void> _flushMessages() async {
    if (await _syncService.hasInternet()) {
      int uploadCount = 0;
      for (var msg in messages) {
        if (!msg.isSynced) {
          bool success = await _syncService.tryUpload(msg);
          if (success) {
            msg.isSynced = true;
            uploadCount++;
          }
        }
      }
      if (uploadCount > 0) {
        log("Synced $uploadCount messages to cloud.");
        _saveMessages(); // Save sync status
        notifyListeners();
      }
    }
  }

  void log(String message) {
    logs.insert(
      0,
      "${DateTime.now().minute}:${DateTime.now().second} - $message",
    );
    notifyListeners();
  }

  // Start the Mesh (Both Advertise and Discover)
  Future<void> start() async {
    // Permissions check usually happens in UI, but safe to ask here if needed.
    // Assuming UI handles it.
    await startAdvertising();
    await startDiscovery();
  }

  Future<void> stop() async {
    await Nearby().stopAdvertising();
    await Nearby().stopDiscovery();
    await Nearby().stopAllEndpoints();
    connectedDevices.clear();
    log("Stopped all nearby services.");
  }

  Future<void> startAdvertising() async {
    try {
      bool a = await Nearby().startAdvertising(
        userName,
        strategy,
        serviceId: serviceId,
        onConnectionInitiated: onConnectionInitiated,
        onConnectionResult: (id, status) {
          log("Adv Connection Result: $id, $status");
          if (status != Status.CONNECTED) {
            connectedDevices.remove(id);
            notifyListeners();
          }
        },
        onDisconnected: (id) {
          log("Disconnected: $id");
          connectedDevices.remove(id);
          notifyListeners();
        },
      );
      log("Advertising started: $a");
    } catch (e) {
      log("Error advertising: $e");
    }
  }

  Future<void> startDiscovery() async {
    try {
      bool a = await Nearby().startDiscovery(
        userName,
        strategy,
        serviceId: serviceId,
        onEndpointFound: (id, name, serviceId) {
          log("Endpoint found: $id ($name)");
          if (!connectedDevices.containsKey(id)) {
            Nearby().requestConnection(
              userName,
              id,
              onConnectionInitiated: onConnectionInitiated,
              onConnectionResult: (id, status) {
                log("Disc Connection Result: $id, $status");
                if (status != Status.CONNECTED) {
                  connectedDevices.remove(id);
                  notifyListeners();
                }
              },
              onDisconnected: (id) {
                connectedDevices.remove(id);
                notifyListeners();
              },
            );
          }
        },
        onEndpointLost: (id) {
          log("Endpoint lost: $id");
        },
      );
      log("Discovery started: $a");
    } catch (e) {
      log("Error discovering: $e");
    }
  }

  void onConnectionInitiated(String id, ConnectionInfo info) {
    log("Connection initiated: $id (${info.endpointName})");
    // Auto accept
    Nearby().acceptConnection(
      id,
      onPayLoadRecieved: (endId, payload) {
        onPayloadReceived(endId, payload);
      },
      onPayloadTransferUpdate: (endId, payloadTransferUpdate) {
        // Handle progress if needed
      },
    );
    connectedDevices[id] = info;
    notifyListeners();
  }

  void onPayloadReceived(String endId, Payload payload) {
    if (payload.type == PayloadType.BYTES && payload.bytes != null) {
      String str = utf8.decode(payload.bytes!);
      log("Received Msg from $endId");

      try {
        final Map<String, dynamic> data = jsonDecode(str);
        final msg = SOSMessage.fromJson(data);
        addMessage(msg);
        // Forward to others (Flood fill / Gossip)
        broadcastMessage(msg, excludeEndpointId: endId);
      } catch (e) {
        log("Error parsing message: $e");
      }
    }
  }

  void addMessage(SOSMessage msg) {
    // Deduplicate
    if (!messages.any((m) => m.id == msg.id)) {
      messages.insert(0, msg);
      _saveMessages();
      notifyListeners();

      // Try to upload immediately
      _syncService.tryUpload(msg).then((success) {
        if (success) {
          msg.isSynced = true;
          _saveMessages();
          notifyListeners();
        }
      });
    }
  }

  Future<void> sendSOS(String content) async {
    final msg = SOSMessage(
      id: const Uuid().v4(),
      senderId: userName,
      content: content,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
    addMessage(msg);
    broadcastMessage(msg);
  }

  void broadcastMessage(SOSMessage msg, {String? excludeEndpointId}) {
    final payloadStr = jsonEncode(msg.toJson());
    final bytes = utf8.encode(payloadStr);

    for (final id in connectedDevices.keys) {
      if (id != excludeEndpointId) {
        Nearby().sendBytesPayload(id, Uint8List.fromList(bytes));
      }
    }
  }
}
